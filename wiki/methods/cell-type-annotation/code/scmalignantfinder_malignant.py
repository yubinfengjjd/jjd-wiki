"""Native scMalignantFinder machine-learning malignant epithelial classifier.

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 1G).
Loads scMalignantFinder.classifier directly so optional spatial/squidpy dependencies are not required.
Three-layer governance compliant (CRITICAL anti-leakage fix):
- Defaults to REFUSING same-dataset train/predict self-leakage: callers MUST supply an independent
  training reference via `train_h5ad_path` OR `(ref_counts_df, ref_meta_df)` unless explicitly opting in
  to `allow_self_train_smoke=True` (which flags `self_train_smoke_leakage_warning=True` in `params_used`).
- Enforces symmetric dual-entry `cell_id`/index alignment and pre-coercion finite/non-negative count guards.
"""
from __future__ import annotations

import importlib.metadata
import importlib.util
import sys
import tempfile
from pathlib import Path

import anndata as ad
import numpy as np
import pandas as pd


def _pkg_version(name: str, mod=None) -> str:
    try:
        return importlib.metadata.version(name)
    except importlib.metadata.PackageNotFoundError:
        if mod is not None:
            v = getattr(mod, "__version__", None)
            if isinstance(v, str) and v and v != "N/A":
                return v
        return "unknown"


def _load_smf_classifier():
    for p in sys.path:
        cand = Path(p) / "scMalignantFinder" / "classifier.py"
        if cand.exists():
            spec = importlib.util.spec_from_file_location("smf_classifier_direct", str(cand))
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            return mod
    raise ImportError("Missing required Python package: scMalignantFinder")


def _align_meta_to_counts(counts_df: pd.DataFrame, meta_df: pd.DataFrame, cell_id_col: str | None, tag: str) -> tuple[pd.DataFrame, str]:
    if not isinstance(counts_df, pd.DataFrame) or counts_df.shape[0] < 2 or counts_df.shape[1] < 2:
        raise ValueError(f"{tag} counts_df must be a DataFrame with >= 2 genes and >= 2 cells")
    if not isinstance(meta_df, pd.DataFrame) or len(meta_df) == 0:
        raise ValueError(f"{tag} meta_df must be a non-empty DataFrame")

    cell_ids = counts_df.columns.tolist()
    if any(pd.isna(c) or not str(c).strip() for c in cell_ids):
        raise ValueError(f"{tag} counts_df has missing or blank cell column names")
    cell_ids_str = [str(c) for c in cell_ids]
    if len(set(cell_ids_str)) != len(cell_ids_str):
        raise ValueError(f"{tag} counts_df has duplicate cell column names")

    gene_ids = counts_df.index.tolist()
    if any(pd.isna(g) or not str(g).strip() for g in gene_ids):
        raise ValueError(f"{tag} counts_df has missing or blank gene row names")
    if len(set(str(g) for g in gene_ids)) != len(gene_ids):
        raise ValueError(f"{tag} counts_df has duplicate gene row names")

    # Validate numeric, finite, non-negative counts before float32 coercion
    try:
        arr = counts_df.to_numpy(dtype=float)
    except (ValueError, TypeError) as exc:
        raise ValueError(f"{tag} counts_df must contain numeric counts") from exc
    if not np.isfinite(arr).all():
        raise ValueError(f"{tag} counts_df contains non-finite values (NaN/Inf)")
    if (arr < 0).any():
        raise ValueError(f"{tag} counts_df contains negative count values")

    has_explicit_idx = not isinstance(meta_df.index, pd.RangeIndex)
    if cell_id_col is not None:
        if cell_id_col not in meta_df.columns:
            raise ValueError(f"{tag} declared cell_id_col {cell_id_col!r} absent from meta_df")
        raw_ids = meta_df[cell_id_col]
        key_source = f"column:{cell_id_col}"
    elif "cell_id" in meta_df.columns:
        raw_ids = meta_df["cell_id"]
        key_source = "column:cell_id"
    elif has_explicit_idx:
        raw_ids = pd.Series(meta_df.index, index=meta_df.index)
        key_source = "index"
    else:
        raw_ids = None
        key_source = "positional"

    # Symmetric dual-entry guard when BOTH explicit index and ID column exist
    if raw_ids is not None and has_explicit_idx and key_source != "index":
        idx_s = pd.Series(meta_df.index)
        if idx_s.isna().any() or idx_s.astype(str).str.strip().eq("").any() or idx_s.astype(str).duplicated().any():
            raise ValueError(f"{tag} meta_df explicit index contains missing or duplicate cell IDs ({key_source})")
        idx_vals = idx_s.astype(str).tolist()
        miss_idx = [c for c in cell_ids_str if c not in set(idx_vals)]
        if miss_idx:
            raise ValueError(f"{tag} meta_df explicit index is missing {len(miss_idx)} cell IDs (first: {miss_idx[0]!r})")
        if raw_ids.isna().any():
            raise ValueError(f"{tag} meta_df contains missing cell IDs ({key_source})")
        if idx_vals != raw_ids.astype(str).tolist():
            raise ValueError(f"{tag} meta_df explicit index disagrees with {key_source}; refusing ambiguous alignment")

    if raw_ids is not None:
        if raw_ids.isna().any() or raw_ids.astype(str).str.strip().eq("").any():
            raise ValueError(f"{tag} meta_df contains missing or blank cell IDs ({key_source})")
        id_vals = raw_ids.astype(str).tolist()
        if len(set(id_vals)) != len(id_vals):
            raise ValueError(f"{tag} meta_df contains duplicate cell IDs ({key_source})")
        id_set = set(id_vals)
        miss = [c for c in cell_ids_str if c not in id_set]
        if miss:
            raise ValueError(f"{tag} meta_df is missing {len(miss)} cell IDs present in counts_df ({key_source}; first: {miss[0]!r})")
        pos_map = {cid: i for i, cid in enumerate(id_vals)}
        order = [pos_map[c] for c in cell_ids_str]
        aligned = meta_df.iloc[order].copy()
        aligned.index = pd.Index(cell_ids_str, name="cell_id")
    else:
        if len(meta_df) != counts_df.shape[1]:
            raise ValueError(f"{tag} meta_df row count ({len(meta_df)}) must equal counts_df columns ({counts_df.shape[1]})")
        aligned = meta_df.copy()
        aligned.index = pd.Index(cell_ids_str, name="cell_id")

    return aligned, key_source


def run_scmalignantfinder(
    counts_df: pd.DataFrame,
    meta_df: pd.DataFrame,
    *,
    ref_counts_df: pd.DataFrame | None = None,
    ref_meta_df: pd.DataFrame | None = None,
    train_h5ad_path: str | Path | None = None,
    feature_path: str | Path | None = None,
    label_col: str = "malignancy_status",
    cell_id_col: str | None = None,
    model_method: str = "LogisticRegression",
    norm_type: bool = True,
    n_thread: int = 1,
    seed: int = 42,
    allow_self_train_smoke: bool = False,
) -> dict:
    """Run native scMalignantFinder with strict anti-self-leakage training reference enforcement."""
    if not isinstance(norm_type, bool):
        raise ValueError("norm_type must be boolean")
    if isinstance(n_thread, bool) or not isinstance(n_thread, (int, np.integer)) or int(n_thread) < 1:
        raise ValueError("n_thread must be an integer >= 1")
    if isinstance(seed, bool) or not isinstance(seed, (int, np.integer)):
        raise ValueError("seed must be an integer")
    if not isinstance(allow_self_train_smoke, bool):
        raise ValueError("allow_self_train_smoke must be boolean")
    if (ref_counts_df is None) != (ref_meta_df is None):
        raise ValueError("ref_counts_df and ref_meta_df must be provided together")
    if train_h5ad_path is not None and ref_counts_df is not None:
        raise ValueError("Provide either train_h5ad_path OR (ref_counts_df, ref_meta_df), not both")

    smf_mod = _load_smf_classifier()
    np.random.seed(int(seed))

    test_meta, test_align = _align_meta_to_counts(counts_df, meta_df, cell_id_col, tag="test")
    test_genes = [str(g) for g in counts_df.index]
    test_cells = test_meta.index.tolist()

    self_train_warning = False
    ref_align = None
    n_train_cells = None
    train_ref_basename = None

    with tempfile.TemporaryDirectory(prefix="smf_") as tmpd:
        td = Path(tmpd)
        if train_h5ad_path is not None:
            t_path = Path(train_h5ad_path)
            if not t_path.exists():
                raise ValueError(f"train_h5ad_path does not exist: {t_path.name}")
            train_source = "external_train_h5ad"
            train_ref_basename = t_path.name
            train_h5_use = str(t_path)
            if feature_path is not None:
                f_path = Path(feature_path)
                if not f_path.exists():
                    raise ValueError(f"feature_path does not exist: {f_path.name}")
                feat_use = str(f_path)
                n_features_used = len([ln for ln in f_path.read_text(encoding="utf-8").splitlines() if ln.strip()])
            else:
                feat_txt = td / "features.txt"
                feat_txt.write_text("\n".join(test_genes), encoding="utf-8")
                feat_use = str(feat_txt)
                n_features_used = len(test_genes)
            test_ad = ad.AnnData(
                X=counts_df.to_numpy(dtype=np.float32).T,
                obs=test_meta.copy(),
                var=pd.DataFrame(index=pd.Index(test_genes)),
            )
        elif ref_counts_df is not None and ref_meta_df is not None:
            ref_meta, ref_align = _align_meta_to_counts(ref_counts_df, ref_meta_df, cell_id_col, tag="ref")
            if label_col not in ref_meta.columns:
                raise ValueError(f"ref_meta_df is missing required label_col {label_col!r}")
            raw_lbl = ref_meta[label_col]
            if raw_lbl.isna().any() or raw_lbl.astype(str).str.strip().eq("").any():
                raise ValueError(f"ref_meta_df[{label_col!r}] contains missing or blank labels")
            lbl_str = raw_lbl.astype(str)
            if lbl_str.nunique() < 2:
                raise ValueError(f"ref_meta_df[{label_col!r}] must contain at least 2 classes (found {lbl_str.nunique()})")
            overlap_cells = sorted(set(ref_meta.index.tolist()) & set(test_cells))
            if overlap_cells and not allow_self_train_smoke:
                raise ValueError(
                    f"Data leakage detected: {len(overlap_cells)} overlapping cell_id(s) between reference and test sets (first: {overlap_cells[0]!r})"
                )
            ref_genes = [str(g) for g in ref_counts_df.index]
            shared_genes = [g for g in test_genes if g in set(ref_genes)]
            if len(shared_genes) < 5:
                raise ValueError(f"Too few shared genes between reference and test matrices ({len(shared_genes)} < 5)")
            ref_sub = ref_counts_df.loc[shared_genes]
            test_sub = counts_df.loc[shared_genes]
            ref_ad = ad.AnnData(
                X=ref_sub.to_numpy(dtype=np.float32).T,
                obs=ref_meta.copy(),
                var=pd.DataFrame(index=pd.Index(shared_genes)),
            )
            ref_ad.obs["Raw_annotation"] = lbl_str.values
            train_h5 = td / "train.h5ad"
            feat_txt = td / "features.txt"
            ref_ad.write_h5ad(train_h5)
            feat_txt.write_text("\n".join(shared_genes), encoding="utf-8")
            train_h5_use = str(train_h5)
            feat_use = str(feat_txt)
            train_source = "independent_reference_matrix"
            n_train_cells = int(ref_ad.n_obs)
            n_features_used = int(len(shared_genes))
            test_ad = ad.AnnData(
                X=test_sub.to_numpy(dtype=np.float32).T,
                obs=test_meta.copy(),
                var=pd.DataFrame(index=pd.Index(shared_genes)),
            )
        else:
            if not allow_self_train_smoke:
                raise ValueError(
                    "Refusing same-dataset train/predict self-leakage: supply an independent training reference via "
                    "train_h5ad_path or (ref_counts_df, ref_meta_df), or set allow_self_train_smoke=True explicitly for smoke testing only"
                )
            if label_col not in test_meta.columns:
                raise ValueError(f"meta_df is missing required label_col {label_col!r} for allow_self_train_smoke=True")
            raw_lbl = test_meta[label_col]
            if raw_lbl.isna().any() or raw_lbl.astype(str).str.strip().eq("").any():
                raise ValueError(f"meta_df[{label_col!r}] contains missing or blank labels")
            if raw_lbl.astype(str).nunique() < 2:
                raise ValueError(f"meta_df[{label_col!r}] must contain at least 2 classes")
            self_train_warning = True
            train_source = "self_train_smoke_only"
            test_ad = ad.AnnData(
                X=counts_df.to_numpy(dtype=np.float32).T,
                obs=test_meta.copy(),
                var=pd.DataFrame(index=pd.Index(test_genes)),
            )
            train_ad = test_ad.copy()
            train_ad.obs["Raw_annotation"] = raw_lbl.astype(str).values
            train_h5 = td / "train.h5ad"
            feat_txt = td / "features.txt"
            train_ad.write_h5ad(train_h5)
            feat_txt.write_text("\n".join(test_genes), encoding="utf-8")
            train_h5_use = str(train_h5)
            feat_use = str(feat_txt)
            n_train_cells = int(train_ad.n_obs)
            n_features_used = int(len(test_genes))

        model = smf_mod.scMalignantFinder(
            test_input=test_ad,
            train_h5ad_path=train_h5_use,
            feature_path=feat_use,
            model_method=model_method,
            norm_type=norm_type,
            n_thread=int(n_thread),
        )
        model.load()
        res_ad = model.predict()

    preds = pd.DataFrame({
        "cell_id": res_ad.obs_names.astype(str),
        "malignancy_probability": res_ad.obs["malignancy_probability"].to_numpy(dtype=float),
        "scMalignantFinder_prediction": res_ad.obs["scMalignantFinder_prediction"].astype(str).to_numpy(),
    })

    params_used = {
        "train_source": train_source,
        "train_ref_basename": train_ref_basename,
        "allow_self_train_smoke": allow_self_train_smoke,
        "self_train_smoke_leakage_warning": self_train_warning,
        "label_col": label_col,
        "model_method": model_method,
        "norm_type": norm_type,
        "n_thread": int(n_thread),
        "seed": int(seed),
        "test_cell_id_alignment": test_align,
        "ref_cell_id_alignment": ref_align,
        "n_train_cells": n_train_cells,
        "n_test_cells": int(len(preds)),
        "n_features_used": int(n_features_used),
        "anndata_version": _pkg_version("anndata", ad),
        "pandas_version": pd.__version__,
        "numpy_version": np.__version__,
        "estimator": f"scMalignantFinder ({model_method}; train_source={train_source})",
    }
    return {"predictions": preds, "params_used": params_used}
