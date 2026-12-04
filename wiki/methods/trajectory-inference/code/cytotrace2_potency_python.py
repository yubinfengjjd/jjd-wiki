"""Native Python CytoTRACE2 full-gene single-cell developmental potency scoring (cytotrace2_py).

Boss-approved cross-language variant (`trajectory-inference / cytotrace2-potency-python`)
complementing R `cytotrace2-potency`:
- Retains full submitted gene matrix without truncation and audits exact model-feature overlap
  BEFORE inference (refuses zero-hit gene matrices with explicit ValueError; reports both
  `n_genes_submitted` and `n_genes_matched_model`).
- Isolates upstream `cytotrace2_py` working directory inside a temporary sandbox (`try/finally` cwd restore)
  so Windows `mkdir -p` never leaves an orphan `-p` directory in caller's working directory.
- Explicit species validation ('human' | 'mouse'), symmetric dual-entry cell_id alignment for optional
  annotations, deterministic single-thread PyTorch CPU execution, and sanitized params_used receipt.
"""
from __future__ import annotations

import importlib.metadata
import math
import os
import random
import tempfile
import warnings
from pathlib import Path

import numpy as np
import pandas as pd
import torch


def _pkg_version(name: str, mod=None) -> str:
    try:
        return importlib.metadata.version(name)
    except importlib.metadata.PackageNotFoundError:
        if mod is not None:
            v = getattr(mod, "__version__", None)
            if isinstance(v, str) and v and v != "N/A":
                return v
        return "unknown"


def _align_annotation(
    cell_ids_str: list[str],
    annotation_df: pd.DataFrame,
    annotation_col: str | None,
    cell_id_col: str | None,
) -> tuple[pd.DataFrame, str]:
    if not isinstance(annotation_df, pd.DataFrame) or len(annotation_df) == 0:
        raise ValueError("annotation_df must be a non-empty DataFrame")
    if annotation_col is None or annotation_col not in annotation_df.columns:
        raise ValueError(f"annotation_col {annotation_col!r} must exist in annotation_df")

    has_explicit_idx = not isinstance(annotation_df.index, pd.RangeIndex)
    if cell_id_col is not None:
        if cell_id_col not in annotation_df.columns:
            raise ValueError(f"Declared cell_id_col {cell_id_col!r} absent from annotation_df")
        raw_ids = annotation_df[cell_id_col]
        key_source = f"column:{cell_id_col}"
    elif "cell_id" in annotation_df.columns:
        raw_ids = annotation_df["cell_id"]
        key_source = "column:cell_id"
    elif has_explicit_idx:
        raw_ids = pd.Series(annotation_df.index, index=annotation_df.index)
        key_source = "index"
    else:
        raise ValueError("annotation_df must provide cell_id_col, a 'cell_id' column, or explicit cell index")

    if has_explicit_idx and key_source != "index":
        idx_s = pd.Series(annotation_df.index)
        if idx_s.isna().any() or idx_s.astype(str).duplicated().any() or raw_ids.isna().any():
            raise ValueError(f"annotation_df explicit index contains missing/duplicate IDs ({key_source})")
        if idx_s.astype(str).tolist() != raw_ids.astype(str).tolist():
            raise ValueError(f"annotation_df explicit index disagrees with {key_source}; refusing ambiguous alignment")

    if raw_ids.isna().any() or raw_ids.astype(str).str.strip().eq("").any():
        raise ValueError(f"annotation_df contains missing or blank cell IDs ({key_source})")
    id_vals = raw_ids.astype(str).tolist()
    if len(set(id_vals)) != len(id_vals):
        raise ValueError(f"annotation_df contains duplicate cell IDs ({key_source})")
    id_set = set(id_vals)
    miss = [c for c in cell_ids_str if c not in id_set]
    if miss:
        raise ValueError(f"annotation_df is missing {len(miss)} cell IDs present in counts_df ({key_source}; first: {miss[0]!r})")
    pos_map = {cid: i for i, cid in enumerate(id_vals)}
    aligned = annotation_df.iloc[[pos_map[c] for c in cell_ids_str]].copy()
    ann_vals = aligned[annotation_col]
    if ann_vals.isna().any() or ann_vals.astype(str).str.strip().eq("").any():
        raise ValueError(f"annotation_df[{annotation_col!r}] contains missing or blank annotations")
    out_ann = pd.DataFrame({"cell_id": cell_ids_str, "phenotype": ann_vals.astype(str).to_numpy()})
    return out_ann, key_source


def _count_model_gene_matches(gene_names: list[str], species_norm: str, ct2_gu) -> tuple[int, int]:
    """Compute exact overlap between submitted genes and cytotrace2_py's species-specific model features."""
    mt_dict, mt_dict_alias, mt_mouse_alias_dict, features = ct2_gu.build_mapping_dict()
    feat_set = set(str(f) for f in features)
    g_idx = pd.Index(gene_names, dtype=object)
    if species_norm == "human":
        mapped = g_idx.map(mt_dict).astype(object)
        miss_mask = mapped.isna()
        if miss_mask.any():
            mapped_vals = mapped.to_numpy().copy()
            mapped_vals[miss_mask] = g_idx[miss_mask].map(mt_dict_alias)
        else:
            mapped_vals = mapped.to_numpy()
        matched_feats = {str(v) for v in mapped_vals if not pd.isna(v) and str(v) in feat_set}
    else:
        mapped_vals = g_idx.to_numpy().copy()
        present = set(str(g) for g in mapped_vals)
        matched_feats = set()
        for g in mapped_vals:
            gs = str(g)
            if gs in feat_set:
                matched_feats.add(gs)
            elif gs in mt_mouse_alias_dict:
                aliased = str(mt_mouse_alias_dict[gs])
                if aliased not in present and aliased in feat_set:
                    matched_feats.add(aliased)
    return len(matched_feats), len(feat_set)


def run_cytotrace2_potency_python(
    counts_df: pd.DataFrame,
    *,
    species: str = "human",
    batch_size: int = 20000,
    smooth_batch_size: int = 1000,
    disable_parallelization: bool = True,
    max_cores: int = 1,
    seed: int = 14,
    annotation_df: pd.DataFrame | None = None,
    annotation_col: str | None = None,
    cell_id_col: str | None = None,
) -> dict:
    """Run native Python cytotrace2_py full-gene potency scoring with pre-inference gene-match guard and cwd isolation."""
    if not isinstance(counts_df, pd.DataFrame) or counts_df.shape[0] < 10 or counts_df.shape[1] < 4:
        raise ValueError("counts_df must be a DataFrame with >= 10 genes and >= 4 cells")
    if not isinstance(species, str) or species.strip().lower() not in {"human", "mouse"}:
        raise ValueError(f"species must be 'human' or 'mouse'; got {species!r}")
    species_norm = species.strip().lower()
    if isinstance(batch_size, bool) or not isinstance(batch_size, (int, np.integer)) or int(batch_size) < 1:
        raise ValueError("batch_size must be a positive integer")
    if isinstance(smooth_batch_size, bool) or not isinstance(smooth_batch_size, (int, np.integer)) or int(smooth_batch_size) < 1:
        raise ValueError("smooth_batch_size must be a positive integer")
    if not isinstance(disable_parallelization, bool):
        raise ValueError("disable_parallelization must be boolean")
    if isinstance(max_cores, bool) or not isinstance(max_cores, (int, np.integer)) or int(max_cores) < 1:
        raise ValueError("max_cores must be a positive integer")
    if isinstance(seed, bool) or not isinstance(seed, (int, np.integer)):
        raise ValueError("seed must be an integer")

    cell_ids = counts_df.columns.tolist()
    if any(pd.isna(c) or not str(c).strip() for c in cell_ids):
        raise ValueError("counts_df contains missing or blank cell column names")
    cell_ids_str = [str(c) for c in cell_ids]
    if len(set(cell_ids_str)) != len(cell_ids_str):
        raise ValueError("counts_df contains duplicate cell column names")

    gene_ids = counts_df.index.tolist()
    if any(pd.isna(g) or not str(g).strip() for g in gene_ids):
        raise ValueError("counts_df contains missing or blank gene row names")
    gene_ids_str = [str(g) for g in gene_ids]
    if len(set(gene_ids_str)) != len(gene_ids_str):
        raise ValueError("counts_df contains duplicate gene row names")

    try:
        arr = counts_df.to_numpy(dtype=np.float64)
    except (ValueError, TypeError) as exc:
        raise ValueError("counts_df must contain numeric expression counts") from exc
    if not np.isfinite(arr).all():
        raise ValueError("counts_df contains non-finite values (NaN/Inf)")
    if (arr < 0).any():
        raise ValueError("counts_df contains negative count values")

    ann_out = None
    ann_align = None
    if annotation_df is not None:
        ann_out, ann_align = _align_annotation(cell_ids_str, annotation_df, annotation_col, cell_id_col)

    from scipy import stats as scipy_stats
    from cytotrace2_py import cytotrace2_py as ct2_mod
    from cytotrace2_py.common import gen_utils as ct2_gu

    # Pre-inference species-specific model feature audit: hard-refuse 0-hit gene matrices!
    n_genes_submitted = int(len(gene_ids_str))
    n_genes_matched_model, n_model_features_total = _count_model_gene_matches(gene_ids_str, species_norm, ct2_gu)
    if n_genes_matched_model == 0:
        raise ValueError(
            f"Zero submitted genes ({n_genes_submitted}) matched cytotrace2_py {species_norm} model features "
            f"(model feature space={n_model_features_total}); verify gene symbol format and species before scoring"
        )
    model_gene_match_rate = round(float(n_genes_matched_model) / float(n_genes_submitted), 6)

    def _safe_preprocess(expression, sp, cores_to_use=1):
        """Compatibility shim for upstream cytotrace2_py gen_utils.preprocess under pandas 2.x (pd.isna instead of `is not np.nan`)."""
        gene_names = expression.columns
        mt_dict, mt_dict_alias, mt_mouse_alias_dict, features = ct2_gu.build_mapping_dict()
        if sp == "human":
            mapped_genes = gene_names.map(mt_dict).astype(object)
            unmapped_genes = {
                value: index for index, value in enumerate(gene_names) if value in gene_names[mapped_genes.isna()]
            }
            mapped_genes.values[mapped_genes.isna()] = gene_names[mapped_genes.isna()].map(mt_dict_alias)
            expression.columns = mapped_genes.values
            duplicate_genes = expression.columns[expression.columns.duplicated()].values
            duplicate_genes = [i for i in duplicate_genes if not pd.isna(i)]
            idx = [unmapped_genes[str(i).upper()] for i in duplicate_genes if str(i).upper() in unmapped_genes]
            expression = expression.iloc[:, [j for j, _ in enumerate(expression.columns) if j not in idx]]
        else:
            mapped_genes = gene_names.to_numpy()
            unmapped_genes = set(mapped_genes) - set(features)
            unmapped_genes_in_alias = unmapped_genes.intersection(set(mt_mouse_alias_dict.keys()))
            valid_unmapped_genes = [g for g in unmapped_genes_in_alias if mt_mouse_alias_dict[g] not in mapped_genes]
            is_valid = np.isin(mapped_genes, list(valid_unmapped_genes))
            for idx_i in np.where(is_valid)[0]:
                alias = mapped_genes[idx_i]
                mapped_genes[idx_i] = mt_mouse_alias_dict.get(alias, alias)
            expression.columns = mapped_genes

        expression = expression[expression.columns[~expression.columns.isna()]]
        expression = expression.loc[:, ~expression.columns.duplicated()].copy()
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            expression = pd.DataFrame(index=features).join(expression.T).T
        expression = expression.fillna(0)
        cell_names = expression.index
        gene_names_out = expression.columns
        adata_X = expression.to_numpy(dtype=np.float64)
        row_sums = np.maximum(adata_X.sum(axis=1), 1e-12)
        log2_data = np.log2(1000000.0 * adata_X.T / row_sums + 1.0).T
        rank_data = scipy_stats.rankdata(expression.values * -1.0, axis=1, method="average")
        return cell_names, gene_names_out, rank_data, log2_data

    def _safe_smoothing_by_diffusion(
        predicted_df, log2_data, top_col_inds, smooth_batch_size=1000, smooth_cores_to_use=1,
        seed=14, maxiter=1e4, rescale=True, rescale_deg=1, rescale_ratio=None,
    ):
        """Run exact upstream diffusion smoothing in-process when single-core/non-parallel (Windows-safe & deterministic)."""
        if not disable_parallelization and int(smooth_cores_to_use) > 1:
            return orig_gu_smooth(
                predicted_df, log2_data, top_col_inds, smooth_batch_size, smooth_cores_to_use,
                seed, maxiter, rescale, rescale_deg, rescale_ratio,
            )
        np.random.seed(int(seed))
        chunk_number = 1 if smooth_batch_size > len(log2_data) else math.ceil(len(log2_data) / smooth_batch_size)
        original_names = predicted_df.index
        subsamples_indices = np.arange(len(log2_data))
        np.random.shuffle(subsamples_indices)
        subsamples = np.array_split(subsamples_indices, chunk_number)
        smoothed_scores = [
            ct2_gu.smooth_subset(log2_data[sub, :], predicted_df.iloc[sub, :], top_col_inds, maxiter)
            for sub in subsamples
        ]
        return pd.concat(smoothed_scores)[original_names]

    torch.set_num_threads(1)
    random.seed(int(seed))
    np.random.seed(int(seed))
    torch.manual_seed(int(seed))
    try:
        torch.use_deterministic_algorithms(True, warn_only=True)
    except Exception:
        pass

    # Retain 100% of submitted genes (zero gene truncation) in canonical sorted gene order
    gene_order = sorted(range(len(gene_ids_str)), key=lambda i: gene_ids_str[i])
    expr_export = pd.DataFrame(
        arr[gene_order, :],
        index=pd.Index([gene_ids_str[i] for i in gene_order], name="GENE"),
        columns=cell_ids_str,
    )

    orig_mod_prep = ct2_mod.preprocess
    orig_gu_prep = ct2_gu.preprocess
    orig_mod_smooth = ct2_mod.smoothing_by_diffusion
    orig_gu_smooth = ct2_gu.smoothing_by_diffusion
    ct2_mod.preprocess = _safe_preprocess
    ct2_gu.preprocess = _safe_preprocess
    ct2_mod.smoothing_by_diffusion = _safe_smoothing_by_diffusion
    ct2_gu.smoothing_by_diffusion = _safe_smoothing_by_diffusion
    orig_cwd = os.getcwd()
    try:
        with tempfile.TemporaryDirectory(prefix="ct2py_") as tmpd:
            td = Path(tmpd)
            cwd_sandbox = td / "cwd_sandbox"
            cwd_sandbox.mkdir(parents=True, exist_ok=True)
            expr_tsv = td / "counts_full_genes.txt"
            out_dir = td / "ct2_out"
            expr_export.to_csv(expr_tsv, sep="\t")
            ann_arg = ""
            if ann_out is not None:
                ann_tsv = td / "annotation.txt"
                ann_out.to_csv(ann_tsv, sep="\t", index=False)
                ann_arg = str(ann_tsv)

            # Isolate working directory so upstream Windows `mkdir -p` side-effects never touch caller's CWD!
            os.chdir(cwd_sandbox)
            try:
                res_df = ct2_mod.cytotrace2(
                    input_path=str(expr_tsv),
                    annotation_path=ann_arg,
                    species=species_norm,
                    batch_size=int(batch_size),
                    smooth_batch_size=int(smooth_batch_size),
                    disable_parallelization=bool(disable_parallelization),
                    max_cores=int(max_cores),
                    seed=int(seed),
                    output_dir=str(out_dir),
                    disable_plotting=True,
                    disable_verbose=True,
                )
            finally:
                os.chdir(orig_cwd)
    finally:
        if os.getcwd() != orig_cwd:
            os.chdir(orig_cwd)
        ct2_mod.preprocess = orig_mod_prep
        ct2_gu.preprocess = orig_gu_prep
        ct2_mod.smoothing_by_diffusion = orig_mod_smooth
        ct2_gu.smoothing_by_diffusion = orig_gu_smooth

    if not isinstance(res_df, pd.DataFrame) or len(res_df) == 0:
        raise RuntimeError("cytotrace2_py returned an empty result DataFrame")

    res_df = res_df.copy()
    res_df.index = res_df.index.astype(str)
    miss_out = [c for c in cell_ids_str if c not in res_df.index]
    if miss_out:
        raise RuntimeError(f"cytotrace2_py output is missing {len(miss_out)} cell(s) (first: {miss_out[0]!r})")
    res_df = res_df.loc[cell_ids_str].copy()
    res_df.insert(0, "cell_id", cell_ids_str)
    res_df = res_df.reset_index(drop=True)

    score_col = "CytoTRACE2_Score" if "CytoTRACE2_Score" in res_df.columns else res_df.columns[1]
    n_na_scores = int(pd.to_numeric(res_df[score_col], errors="coerce").isna().sum())

    params_used = {
        "species": species_norm,
        "batch_size": int(batch_size),
        "smooth_batch_size": int(smooth_batch_size),
        "disable_parallelization": bool(disable_parallelization),
        "max_cores": int(max_cores),
        "seed": int(seed),
        "full_genes_retained": True,
        "n_genes": n_genes_submitted,
        "n_genes_submitted": n_genes_submitted,
        "n_genes_matched_model": int(n_genes_matched_model),
        "model_gene_match_rate": model_gene_match_rate,
        "n_cells": int(len(cell_ids_str)),
        "n_na_scores": n_na_scores,
        "annotation_used": ann_out is not None,
        "annotation_alignment": ann_align,
        "cwd_sandbox_isolated": True,
        "pandas_nan_preprocess_shim_applied": True,
        "inprocess_diffusion_smoothing_shim_applied": bool(disable_parallelization or int(max_cores) <= 1),
        "cytotrace2_py_version": _pkg_version("cytotrace2_py"),
        "torch_version": torch.__version__,
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": f"cytotrace2_python_full_gene_potency (species={species_norm})",
    }
    return {"scores": res_df, "params_used": params_used}
