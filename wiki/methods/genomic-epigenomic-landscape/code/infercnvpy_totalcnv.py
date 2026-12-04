"""Native infercnvpy single-cell chromosomal CNV inference + TotalCNV burden scoring.

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 1I): uses diploid immune/plasma reference
to compute rolling genomic window CNV profiles and per-cell TotalCNV instability burden.
Three-layer governance compliant (closes CRITICAL fake-coordinate & silent chromosome-drop defects):
- REQUIRES real `gene_pos_df` (`gene`, `chromosome`, `start`, `end`) in production;
  omitting `gene_pos_df` raises ValueError unless caller explicitly opts in with
  `allow_synthetic_positions_for_test=True` (`position_source='synthetic_smoke_opt_in'`).
- Canonicalizes standard Ensembl/UCSC chromosome names (`1..22, X, Y, M, MT` -> `chr1..chr22, chrX, chrY, chrM`),
  records `chromosome_names_normalized`, rejects unrecognized/non-canonical chromosomes and zero-window inputs
  with explicit ValueError, and reports actual `infercnvpy` retained counts (`n_genes_used_by_infercnvpy`,
  `n_chromosomes_used`, `n_cnv_windows`, `genome_build`).
- Zero paper-hardcoded reference categories: caller MUST pass explicit `reference_cat`.
- Production defaults `window_size=100, step=10` (tests override explicitly).
"""
from __future__ import annotations

import importlib.metadata
import re

import anndata as ad
import infercnvpy as cnv
import numpy as np
import pandas as pd
import scanpy as sc
from scipy import sparse

_CANONICAL_CHROMS = {f"chr{i}" for i in range(1, 23)} | {"chrX", "chrY", "chrM"}
_BARE_CHR_RE = re.compile(r"^(?:chr)?([1-9]|1[0-9]|2[0-2]|[XYM]|MT)$", re.IGNORECASE)


def _pkg_version(name: str, mod=None) -> str:
    try:
        return importlib.metadata.version(name)
    except importlib.metadata.PackageNotFoundError:
        if mod is not None:
            v = getattr(mod, "__version__", None)
            if isinstance(v, str) and v and v != "N/A":
                return v
        return "unknown"


def _normalize_chromosome_name(raw_chr) -> tuple[str, bool]:
    """Canonicalize standard human/mouse UCSC & Ensembl chromosome names to chr1..chr22/chrX/chrY/chrM.

    Returns (canonical_name, was_normalized). Raises ValueError for unrecognized/unplaced contigs
    so infercnvpy never silently drops chromosomes or fails with an obscure unpack error.
    """
    if pd.isna(raw_chr):
        raise ValueError("gene_pos_df['chromosome'] contains missing values")
    # Handle integer chromosome entries (e.g. 1, 2, ..., 22)
    if isinstance(raw_chr, (int, np.integer)) and not isinstance(raw_chr, bool):
        s = str(int(raw_chr))
    elif isinstance(raw_chr, (float, np.floating)) and np.isfinite(raw_chr) and float(raw_chr).is_integer():
        s = str(int(raw_chr))
    else:
        s = str(raw_chr).strip()
    if not s:
        raise ValueError("gene_pos_df['chromosome'] contains blank values")
    m = _BARE_CHR_RE.match(s)
    if not m:
        raise ValueError(
            f"Unrecognized or non-canonical chromosome name {raw_chr!r} in gene_pos_df; "
            f"expected canonical human/mouse chromosomes (1..22, X, Y, M/MT or chr1..chr22, chrX, chrY, chrM)"
        )
    body = m.group(1).upper()
    if body == "MT":
        body = "M"
    canon = f"chr{body}"
    return canon, (canon != s)


def _align_meta(counts_df: pd.DataFrame, meta_df: pd.DataFrame, cell_id_col: str | None) -> tuple[pd.DataFrame, str]:
    if not isinstance(counts_df, pd.DataFrame) or counts_df.shape[0] < 10 or counts_df.shape[1] < 4:
        raise ValueError("counts_df must be a DataFrame with >= 10 genes and >= 4 cells")
    if not isinstance(meta_df, pd.DataFrame) or len(meta_df) == 0:
        raise ValueError("meta_df must be a non-empty DataFrame")

    cell_ids = counts_df.columns.tolist()
    if any(pd.isna(c) or not str(c).strip() for c in cell_ids):
        raise ValueError("counts_df contains missing or blank cell column names")
    cell_ids_str = [str(c) for c in cell_ids]
    if len(set(cell_ids_str)) != len(cell_ids_str):
        raise ValueError("counts_df contains duplicate cell column names")

    gene_ids = counts_df.index.tolist()
    if any(pd.isna(g) or not str(g).strip() for g in gene_ids):
        raise ValueError("counts_df contains missing or blank gene row names")
    if len(set(str(g) for g in gene_ids)) != len(gene_ids):
        raise ValueError("counts_df contains duplicate gene row names")

    try:
        arr = counts_df.to_numpy(dtype=np.float64)
    except (ValueError, TypeError) as exc:
        raise ValueError("counts_df must contain numeric counts") from exc
    if not np.isfinite(arr).all():
        raise ValueError("counts_df contains non-finite values (NaN/Inf)")
    if (arr < 0).any():
        raise ValueError("counts_df contains negative count values")

    has_explicit_idx = not isinstance(meta_df.index, pd.RangeIndex)
    if cell_id_col is not None:
        if cell_id_col not in meta_df.columns:
            raise ValueError(f"Declared cell_id_col {cell_id_col!r} absent from meta_df")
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

    if raw_ids is not None and has_explicit_idx and key_source != "index":
        idx_s = pd.Series(meta_df.index)
        if idx_s.isna().any() or idx_s.astype(str).str.strip().eq("").any() or idx_s.astype(str).duplicated().any():
            raise ValueError(f"meta_df explicit index contains missing or duplicate cell IDs ({key_source})")
        if raw_ids.isna().any() or idx_s.astype(str).tolist() != raw_ids.astype(str).tolist():
            raise ValueError(f"meta_df explicit index disagrees with {key_source}; refusing ambiguous alignment")

    if raw_ids is not None:
        if raw_ids.isna().any() or raw_ids.astype(str).str.strip().eq("").any():
            raise ValueError(f"meta_df contains missing or blank cell IDs ({key_source})")
        id_vals = raw_ids.astype(str).tolist()
        if len(set(id_vals)) != len(id_vals):
            raise ValueError(f"meta_df contains duplicate cell IDs ({key_source})")
        id_set = set(id_vals)
        miss = [c for c in cell_ids_str if c not in id_set]
        if miss:
            raise ValueError(f"meta_df is missing {len(miss)} cell IDs present in counts_df ({key_source}; first: {miss[0]!r})")
        pos_map = {cid: i for i, cid in enumerate(id_vals)}
        aligned = meta_df.iloc[[pos_map[c] for c in cell_ids_str]].copy()
        aligned.index = pd.Index(cell_ids_str, name="cell_id")
    else:
        if len(meta_df) != counts_df.shape[1]:
            raise ValueError(f"meta_df row count ({len(meta_df)}) must equal counts_df columns ({counts_df.shape[1]})")
        aligned = meta_df.copy()
        aligned.index = pd.Index(cell_ids_str, name="cell_id")

    return aligned, key_source


def run_infercnvpy_totalcnv(
    counts_df: pd.DataFrame,
    meta_df: pd.DataFrame,
    *,
    celltype_col: str = "cell_type",
    reference_cat: list[str] | tuple[str, ...] | None = None,
    window_size: int = 100,
    step: int = 10,
    gene_pos_df: pd.DataFrame | None = None,
    allow_synthetic_positions_for_test: bool = False,
    cell_id_col: str | None = None,
    genome_build: str | None = None,
    exclude_chromosomes: tuple[str, ...] = ("chrX", "chrY"),
) -> dict:
    if reference_cat is None or len(list(reference_cat)) == 0:
        raise ValueError("reference_cat must be explicitly provided as a non-empty list of diploid reference cell types")
    ref_cats = [str(x).strip() for x in reference_cat]
    if any(not x for x in ref_cats):
        raise ValueError("reference_cat contains blank category names")
    if isinstance(window_size, bool) or not isinstance(window_size, (int, np.integer)) or int(window_size) < 5:
        raise ValueError("window_size must be an integer >= 5")
    if isinstance(step, bool) or not isinstance(step, (int, np.integer)) or int(step) < 1:
        raise ValueError("step must be a positive integer")
    if not isinstance(allow_synthetic_positions_for_test, bool):
        raise ValueError("allow_synthetic_positions_for_test must be boolean")

    excl_norm = tuple(_normalize_chromosome_name(c)[0] for c in (exclude_chromosomes or ()))

    aligned_meta, key_source = _align_meta(counts_df, meta_df, cell_id_col)
    if celltype_col not in aligned_meta.columns:
        raise ValueError(f"celltype_col {celltype_col!r} absent from meta_df")
    ct_series = aligned_meta[celltype_col]
    if ct_series.isna().any() or ct_series.astype(str).str.strip().eq("").any():
        raise ValueError(f"meta_df[{celltype_col!r}] contains missing or blank cell types")
    ct_str = ct_series.astype(str)
    aligned_meta[celltype_col] = ct_str

    present_cats = set(ct_str.unique().tolist())
    missing_refs = [c for c in ref_cats if c not in present_cats]
    if missing_refs:
        raise ValueError(f"Declared reference_cat not present in {celltype_col!r}: {missing_refs}")
    ref_mask_pre = ct_str.isin(ref_cats).to_numpy()
    n_ref_cells = int(ref_mask_pre.sum())
    if n_ref_cells < 2:
        raise ValueError(f"Need at least 2 diploid reference cells in reference_cat={ref_cats}; found {n_ref_cells}")

    gene_map = {str(g): g for g in counts_df.index}
    n_genes_input = int(len(gene_map))
    chrom_names_normalized = 0
    resolved_genome_build = genome_build.strip() if isinstance(genome_build, str) and genome_build.strip() else None

    if gene_pos_df is not None:
        if not isinstance(gene_pos_df, pd.DataFrame) or len(gene_pos_df) == 0:
            raise ValueError("gene_pos_df must be a non-empty DataFrame with columns (gene, chromosome, start, end)")
        gp = gene_pos_df.copy()
        if "gene" not in gp.columns:
            if not isinstance(gp.index, pd.RangeIndex):
                gp["gene"] = gp.index.astype(str)
            else:
                raise ValueError("gene_pos_df is missing required column 'gene'")
        req_gp = {"gene", "chromosome", "start", "end"}
        miss_gp = sorted(req_gp - set(gp.columns))
        if miss_gp:
            raise ValueError(f"gene_pos_df is missing required columns: {miss_gp}")
        if gp["gene"].isna().any() or gp["gene"].astype(str).str.strip().eq("").any():
            raise ValueError("gene_pos_df['gene'] contains missing or blank identifiers")
        gp["gene"] = gp["gene"].astype(str).str.strip()
        if gp["gene"].duplicated().any():
            raise ValueError("gene_pos_df['gene'] contains duplicate gene entries")

        # Validate & normalize chromosome names across ALL rows in gene_pos_df (zero silent drops!)
        norm_results = [_normalize_chromosome_name(v) for v in gp["chromosome"].tolist()]
        gp["chromosome"] = [r[0] for r in norm_results]
        gp["_chr_norm_flag"] = [r[1] for r in norm_results]

        try:
            gp["start"] = gp["start"].to_numpy(dtype=np.float64)
            gp["end"] = gp["end"].to_numpy(dtype=np.float64)
        except (ValueError, TypeError) as exc:
            raise ValueError("gene_pos_df['start'] and ['end'] must be numeric genomic coordinates") from exc
        if not np.isfinite(gp["start"]).all() or not np.isfinite(gp["end"]).all():
            raise ValueError("gene_pos_df contains non-finite start/end coordinates")
        if (gp["start"] < 0).any() or (gp["end"] < gp["start"]).any():
            raise ValueError("gene_pos_df requires 0 <= start <= end for all genes")

        if resolved_genome_build is None and "genome_build" in gp.columns:
            gb_vals = sorted(set(gp["genome_build"].dropna().astype(str).str.strip().tolist()) - {""})
            if len(gb_vals) == 1:
                resolved_genome_build = gb_vals[0]

        gp_matched = gp[gp["gene"].isin(gene_map)].copy()
        gp_matched = gp_matched.sort_values(["chromosome", "start", "end", "gene"], kind="mergesort").reset_index(drop=True)
        n_genes_mapped = int(len(gp_matched))
        chrom_names_normalized = int(gp_matched["_chr_norm_flag"].sum())
        if n_genes_mapped < max(10, int(window_size)):
            raise ValueError(
                f"Too few genes mapped to real gene_pos_df ({n_genes_mapped} < max(10, window_size={int(window_size)}))"
            )

        # Guard against zero eligible chromosomes BEFORE calling infercnvpy (infercnvpy excludes chrM + exclude_chromosomes)
        excluded_all = set(excl_norm) | {"chrM"}
        eligible_mask = ~gp_matched["chromosome"].isin(excluded_all)
        if int(eligible_mask.sum()) == 0:
            raise ValueError(
                f"No mapped genes remain on eligible chromosomes after excluding {sorted(excluded_all)}; "
                f"cannot compute chromosomal CNV windows"
            )

        mapped_genes = gp_matched["gene"].tolist()
        counts_sub = counts_df.loc[[gene_map[g] for g in mapped_genes]]
        var_df = pd.DataFrame(
            {
                "chromosome": gp_matched["chromosome"].to_numpy(),
                "start": gp_matched["start"].astype(np.int64).to_numpy(),
                "end": gp_matched["end"].astype(np.int64).to_numpy(),
            },
            index=pd.Index(mapped_genes),
        )
        position_source = "real_gene_pos_df"
        synthetic_warning = False
        if resolved_genome_build is None:
            resolved_genome_build = "unspecified"
    else:
        if not allow_synthetic_positions_for_test:
            raise ValueError(
                "Real gene_pos_df (columns: gene, chromosome, start, end) is required for infercnvpy chromosomal CNV inference; "
                "refusing fabricated synthetic chromosome coordinates in production (pass allow_synthetic_positions_for_test=True ONLY for unit smoke tests)"
            )
        mapped_genes = sorted(gene_map)
        counts_sub = counts_df.loc[[gene_map[g] for g in mapped_genes]]
        n_g = len(mapped_genes)
        var_df = pd.DataFrame(
            {
                "chromosome": [f"chr{(i % 22) + 1}" for i in range(n_g)],
                "start": [(i // 22) * 100000 + 1 for i in range(n_g)],
                "end": [(i // 22) * 100000 + 50000 for i in range(n_g)],
            },
            index=pd.Index(mapped_genes),
        )
        n_genes_mapped = int(n_g)
        position_source = "synthetic_smoke_opt_in"
        synthetic_warning = True
        resolved_genome_build = "synthetic_smoke_opt_in"

    X = counts_sub.to_numpy(dtype=np.float32).T
    adata = ad.AnnData(X=X, obs=aligned_meta.copy(), var=var_df)
    sc.pp.normalize_total(adata, target_sum=1e4)
    sc.pp.log1p(adata)

    cnv.tl.infercnv(
        adata,
        reference_key=celltype_col,
        reference_cat=ref_cats,
        window_size=int(window_size),
        step=int(step),
        exclude_chromosomes=excl_norm,
        n_jobs=1,
    )
    cnv_mat = adata.obsm["X_cnv"]
    if sparse.issparse(cnv_mat):
        cnv_mat = cnv_mat.toarray()
    cnv_mat = np.asarray(cnv_mat, dtype=np.float64)
    if cnv_mat.ndim != 2 or cnv_mat.shape[1] == 0:
        raise ValueError("infercnvpy produced 0 valid CNV windows; check chromosome annotations and window_size")

    # Honestly audit actual chromosomes & genes used by infercnvpy from adata.uns['cnv']['chr_pos']
    chr_pos = adata.uns.get("cnv", {}).get("chr_pos", {})
    chroms_used = list(chr_pos.keys())
    n_chromosomes_used = int(len(chroms_used))
    n_genes_used_by_infercnvpy = int(adata.var["chromosome"].isin(chroms_used).sum())
    if n_chromosomes_used == 0 or n_genes_used_by_infercnvpy == 0:
        raise ValueError("infercnvpy retained 0 chromosomes/genes in adata.uns['cnv']['chr_pos']")

    ref_mask = adata.obs[celltype_col].isin(ref_cats).to_numpy()
    ref_mu = cnv_mat[ref_mask].mean(axis=0)
    ref_sd = cnv_mat[ref_mask].std(axis=0) + 1e-6
    z_dev = np.abs(cnv_mat - ref_mu) / ref_sd
    w = np.where(z_dev > 3.5, 2.0, np.where(z_dev > 2.0, 1.0, 0.0))

    scores_df = pd.DataFrame({
        "cell_id": adata.obs_names.astype(str),
        "cell_type": adata.obs[celltype_col].astype(str).to_numpy(),
        "TotalCNV": np.round(w.sum(axis=1), 2),
        "cnv_l2": np.round(np.sqrt((cnv_mat ** 2).mean(axis=1)), 4),
    })

    params_used = {
        "celltype_col": celltype_col,
        "reference_cat": ref_cats,
        "window_size": int(window_size),
        "step": int(step),
        "exclude_chromosomes": list(excl_norm),
        "cell_id_alignment": key_source,
        "position_source": position_source,
        "genome_build": resolved_genome_build,
        "synthetic_positions_warning": synthetic_warning,
        "chromosome_names_normalized": int(chrom_names_normalized),
        "n_cells": int(adata.n_obs),
        "n_ref_cells": int(n_ref_cells),
        "n_genes_input": int(n_genes_input),
        "n_genes_mapped": int(n_genes_mapped),
        "n_genes_unmapped": int(n_genes_input - n_genes_mapped),
        "n_genes_used_by_infercnvpy": n_genes_used_by_infercnvpy,
        "n_chromosomes_used": n_chromosomes_used,
        "n_cnv_windows": int(cnv_mat.shape[1]),
        "infercnvpy_version": _pkg_version("infercnvpy", cnv),
        "scanpy_version": _pkg_version("scanpy", sc),
        "anndata_version": _pkg_version("anndata", ad),
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": f"infercnvpy.tl.infercnv + diploid_ref_TotalCNV (position_source={position_source}; genome_build={resolved_genome_build})",
    }
    return {"scores": scores_df, "params_used": params_used}
