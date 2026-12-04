"""Spearman gene co-expression network construction, hub 1-hop neighborhood extraction, and module scoring.

Adapted from Nirmal et al., Cancer Discovery 2022 (07_s100b_network_tcga_survival.R).
Three-layer governance compliant:
- Zero paper-hardcoded hub gene: caller MUST supply explicit `hub_gene`.
- Strict pre-rank finite numeric guard (rejects non-numeric strings, NaN, Inf instead of silent coercion).
- Honest zero-variance drop accounting, deterministic canonical sorting, and full `params_used` receipt.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
import scipy
from scipy import stats


def run_spearman_coexpr_hub(
    expr_df: pd.DataFrame,
    *,
    gene_col: str = "gene_symbol",
    hub_gene: str | None = None,
    r_threshold: float = 0.6,
    use_abs: bool = True,
) -> dict:
    """Build Spearman co-expression network (|r| >= r_threshold), extract hub 1-hop neighborhood, and score module."""
    if not isinstance(expr_df, pd.DataFrame) or len(expr_df) < 2:
        raise ValueError("expr_df must be a DataFrame with >= 2 genes")
    if gene_col not in expr_df.columns:
        raise ValueError(f"Missing gene_col: {gene_col}")
    if not isinstance(hub_gene, str) or not hub_gene.strip():
        raise ValueError("hub_gene must be explicitly provided as a non-empty gene symbol string")
    hub_gene = hub_gene.strip()
    if isinstance(r_threshold, bool) or not isinstance(r_threshold, (int, float, np.number)) or not np.isfinite(r_threshold):
        raise ValueError("r_threshold must be a finite numeric value")
    if use_abs and (r_threshold < 0 or r_threshold > 1):
        raise ValueError("r_threshold must be in [0, 1] when use_abs=True")
    if not use_abs and (r_threshold < -1 or r_threshold > 1):
        raise ValueError("r_threshold must be in [-1, 1] when use_abs=False")
    if not isinstance(use_abs, bool):
        raise ValueError("use_abs must be boolean")

    raw_genes = expr_df[gene_col]
    if raw_genes.isna().any() or raw_genes.astype(str).str.strip().eq("").any():
        raise ValueError(f"Column {gene_col!r} contains missing or blank gene identifiers")
    gene_list = raw_genes.astype(str).str.strip().tolist()
    if len(set(gene_list)) != len(gene_list):
        raise ValueError(f"Column {gene_col!r} contains duplicate gene identifiers")

    sample_cols = [c for c in expr_df.columns if c != gene_col]
    if len(sample_cols) < 3:
        raise ValueError(f"At least 3 sample columns are required for Spearman co-expression (found {len(sample_cols)})")

    # Pre-rank strict finite numeric guard (never silently coerce bad strings or NaN into ranks)
    val_df = expr_df[sample_cols].copy()
    try:
        vals_raw = val_df.to_numpy(dtype=float)
    except (ValueError, TypeError) as exc:
        raise ValueError("Expression columns must contain strictly numeric values") from exc
    if not np.isfinite(vals_raw).all():
        raise ValueError("Expression matrix contains non-finite values (NaN/Inf); refusing rank contamination")

    mat_df = pd.DataFrame(vals_raw, index=pd.Index(gene_list, name=gene_col), columns=[str(c) for c in sample_cols])
    n_genes_input = int(len(mat_df))

    # Drop zero-variance rows with explicit accounting
    stds = mat_df.std(axis=1, ddof=1)
    keep_mask = stds > 1e-12
    zero_var_genes = sorted(mat_df.index[~keep_mask].astype(str).tolist())
    n_zero_var_dropped = int(len(zero_var_genes))
    mat_df = mat_df.loc[keep_mask].copy()
    n_genes_retained = int(len(mat_df))
    if n_genes_retained < 2:
        raise ValueError(f"Fewer than 2 variable genes remained after dropping {n_zero_var_dropped} zero-variance rows")
    if hub_gene not in mat_df.index:
        raise ValueError(f"hub_gene '{hub_gene}' not found in expressed variable gene matrix")

    genes = mat_df.index.astype(str).tolist()
    samples = mat_df.columns.astype(str).tolist()
    vals = mat_df.to_numpy(dtype=float)

    # Exact Spearman rank correlation matrix via row-wise average ranks + Pearson on ranks
    ranks = np.apply_along_axis(stats.rankdata, 1, vals)
    ranks_centered = ranks - ranks.mean(axis=1, keepdims=True)
    norms = np.linalg.norm(ranks_centered, axis=1, keepdims=True)
    norms = np.where(norms > 0, norms, 1.0)
    z_ranks = ranks_centered / norms
    corr_mat = np.clip(z_ranks @ z_ranks.T, -1.0, 1.0)
    np.fill_diagonal(corr_mat, 0.0)

    # Extract undirected edges meeting threshold with canonical tie-breaking
    metric = np.abs(corr_mat) if use_abs else corr_mat
    i_idx, j_idx = np.where(np.triu(metric >= float(r_threshold), k=1))
    edges_df = pd.DataFrame({
        "from": [genes[i] for i in i_idx],
        "to": [genes[j] for j in j_idx],
        "spearman_r": np.round(corr_mat[i_idx, j_idx], 5),
        "abs_r": np.round(np.abs(corr_mat[i_idx, j_idx]), 5),
    })
    if len(edges_df) > 0:
        edges_df = edges_df.sort_values(
            ["abs_r", "from", "to"], ascending=[False, True, True], kind="mergesort"
        ).reset_index(drop=True)

    # Node degree and hub 1-hop neighborhood
    degree_arr = (metric >= float(r_threshold)).sum(axis=1).astype(int)
    hub_pos = genes.index(hub_gene)
    hub_corrs = corr_mat[hub_pos]
    hub_mask = (np.abs(hub_corrs) >= float(r_threshold)) if use_abs else (hub_corrs >= float(r_threshold))
    hub_mask[hub_pos] = True
    hub_degree = int(degree_arr[hub_pos])

    nodes_df = pd.DataFrame({
        "gene_symbol": genes,
        "degree": degree_arr,
        "spearman_r_hub": np.round(hub_corrs, 5),
        "in_hub_1hop": hub_mask,
    }).sort_values(
        ["in_hub_1hop", "spearman_r_hub", "degree", "gene_symbol"],
        ascending=[False, False, False, True],
        kind="mergesort",
    ).reset_index(drop=True)

    hub_neighbors_df = nodes_df[nodes_df["in_hub_1hop"]].copy().reset_index(drop=True)
    module_genes = hub_neighbors_df["gene_symbol"].tolist()

    # Per-sample module mean expression & mean Z-score
    mod_vals = mat_df.loc[module_genes].to_numpy(dtype=float)
    mod_mean = mod_vals.mean(axis=0)
    row_mu = mod_vals.mean(axis=1, keepdims=True)
    row_sd = mod_vals.std(axis=1, ddof=1, keepdims=True)
    row_sd = np.where(row_sd > 0, row_sd, 1.0)
    mod_z = ((mod_vals - row_mu) / row_sd).mean(axis=0)

    module_scores_df = pd.DataFrame({
        "sample_id": samples,
        "module_size": len(module_genes),
        "module_mean_expr": np.round(mod_mean, 5),
        "module_mean_zscore": np.round(mod_z, 5),
        "hub_expr": np.round(mat_df.loc[hub_gene].to_numpy(dtype=float), 5),
    }).sort_values(["module_mean_expr", "sample_id"], ascending=[True, True], kind="mergesort").reset_index(drop=True)
    module_scores_df["rank_order"] = np.arange(1, len(module_scores_df) + 1)

    params_used = {
        "gene_col": gene_col,
        "hub_gene": hub_gene,
        "r_threshold": float(r_threshold),
        "use_abs": bool(use_abs),
        "n_genes_input": n_genes_input,
        "n_genes_retained": n_genes_retained,
        "n_zero_var_dropped": n_zero_var_dropped,
        "n_samples": int(len(samples)),
        "n_edges": int(len(edges_df)),
        "hub_degree": hub_degree,
        "module_size": int(len(module_genes)),
        "scipy_version": scipy.__version__,
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": "spearman_rank_coexpression_1hop_hub",
    }

    return {
        "edges": edges_df,
        "nodes": nodes_df,
        "hub_neighbors": hub_neighbors_df,
        "module_scores": module_scores_df,
        "params_used": params_used,
    }
