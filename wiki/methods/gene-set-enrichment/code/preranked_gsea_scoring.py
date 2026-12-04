"""Preranked Gene Set Enrichment Analysis (GSEA): Running ES, NES, and empirical permutation p-values.

Implements Subramanian et al. (PNAS 2005) weighted preranked GSEA for bulk/mrSEQ ranked gene lists
as used in Nirmal et al., Cancer Discovery 2022 (06_mrseq_deseq2_pca_gsea.R).
Three-layer governance compliant: production defaults (n_perm=1000, min_size=15, max_leading_edge=None
with zero silent 30-gene truncation), NaN NES when same-sign permutation null is empty (never ES/1.0),
explicit n_duplicates_dropped & skipped_gene_sets audit, and complete params_used receipt.
"""
from __future__ import annotations

import math

import numpy as np
import pandas as pd


def _bh_adjust(pvals: np.ndarray) -> np.ndarray:
    n = len(pvals)
    if n == 0:
        return np.array([], dtype=float)
    out = np.full(n, np.nan, dtype=float)
    valid = np.isfinite(pvals)
    if not valid.any():
        return out
    pv = pvals[valid]
    m = len(pv)
    order = np.argsort(pv)
    ranked = pv[order]
    adj = ranked * m / np.arange(1, m + 1, dtype=float)
    adj = np.minimum.accumulate(adj[::-1])[::-1]
    adj = np.clip(adj, 0.0, 1.0)
    res = np.empty(m, dtype=float)
    res[order] = adj
    out[valid] = res
    return out


def _running_es(stats_arr: np.ndarray, hit_mask: np.ndarray, weight: float) -> tuple[np.ndarray, float, int]:
    n_total = len(stats_arr)
    n_hit = int(hit_mask.sum())
    n_miss = n_total - n_hit
    if n_hit == 0 or n_miss == 0:
        return np.zeros(n_total, dtype=float), 0.0, 0

    weights = np.where(hit_mask, np.abs(stats_arr) ** weight, 0.0)
    nr = float(weights.sum())
    if nr <= 0:
        weights = hit_mask.astype(float)
        nr = float(n_hit)

    p_hit = np.cumsum(weights) / nr
    p_miss = np.cumsum((~hit_mask).astype(float)) / float(n_miss)
    running = p_hit - p_miss

    max_idx = int(np.argmax(running))
    min_idx = int(np.argmin(running))
    if abs(running[max_idx]) >= abs(running[min_idx]):
        return running, float(running[max_idx]), max_idx
    return running, float(running[min_idx]), min_idx


def _normalize_es_from_null(es: float, null_es: np.ndarray) -> tuple[float, float]:
    """Compute NES and empirical p-value from same-sign null; returns (NaN, NaN) if same-sign null is empty."""
    if es >= 0:
        same_null = null_es[null_es >= 0]
        if len(same_null) == 0:
            return float("nan"), float("nan")
        mean_same = float(same_null.mean())
        if not math.isfinite(mean_same) or mean_same <= 1e-12:
            return float("nan"), float("nan")
        nes = es / mean_same
        pval = float((np.sum(same_null >= es) + 1) / (len(same_null) + 1))
        return nes, pval
    same_null = null_es[null_es < 0]
    if len(same_null) == 0:
        return float("nan"), float("nan")
    mean_same = float(np.abs(same_null).mean())
    if not math.isfinite(mean_same) or mean_same <= 1e-12:
        return float("nan"), float("nan")
    nes = es / mean_same
    pval = float((np.sum(same_null <= es) + 1) / (len(same_null) + 1))
    return nes, pval


def run_preranked_gsea(
    ranked_df: pd.DataFrame,
    gene_sets: dict[str, list[str]],
    *,
    gene_col: str = "gene_symbol",
    stat_col: str = "stat",
    weight: float = 1.0,
    n_perm: int = 1000,
    min_size: int = 15,
    max_size: int = 500,
    max_leading_edge: int | None = None,
    duplicate_policy: str = "error",
    missing_policy: str = "error",
    seed: int = 42,
) -> dict:
    """Compute Preranked GSEA Running ES, NES, empirical permutation p-value, and leading-edge genes."""
    if not isinstance(ranked_df, pd.DataFrame) or len(ranked_df) < 2:
        raise ValueError("ranked_df must be a DataFrame with at least 2 rows")
    if not isinstance(gene_sets, dict) or len(gene_sets) == 0:
        raise ValueError("gene_sets must be a non-empty dict mapping pathway names to gene lists")
    for col in (gene_col, stat_col):
        if col not in ranked_df.columns:
            raise ValueError(f"Missing required column: {col}")
    if isinstance(weight, bool) or not isinstance(weight, (int, float)) or not math.isfinite(float(weight)) or float(weight) < 0:
        raise ValueError("weight must be a non-negative finite float")
    if isinstance(n_perm, bool) or not isinstance(n_perm, (int, np.integer)) or int(n_perm) < 10:
        raise ValueError("n_perm must be an integer >= 10")
    if isinstance(min_size, bool) or not isinstance(min_size, (int, np.integer)) or int(min_size) < 1:
        raise ValueError("min_size must be an integer >= 1")
    if isinstance(max_size, bool) or not isinstance(max_size, (int, np.integer)) or int(max_size) < int(min_size):
        raise ValueError("max_size must be an integer >= min_size")
    if max_leading_edge is not None:
        if isinstance(max_leading_edge, bool) or not isinstance(max_leading_edge, (int, np.integer)) or int(max_leading_edge) < 1:
            raise ValueError("max_leading_edge must be None or a positive integer")
        max_leading_edge = int(max_leading_edge)
    if duplicate_policy not in ("error", "keep_first", "keep_max_abs"):
        raise ValueError("duplicate_policy must be 'error', 'keep_first', or 'keep_max_abs'")
    if missing_policy not in ("error", "drop"):
        raise ValueError("missing_policy must be 'error' or 'drop'")

    n_rows_input = int(len(ranked_df))
    sub = ranked_df[[gene_col, stat_col]].copy()
    gene_na_or_blank = sub[gene_col].isna() | sub[gene_col].astype(str).str.strip().eq("")
    stat_num = pd.to_numeric(sub[stat_col], errors="coerce")
    stat_nonfinite = ~np.isfinite(stat_num.to_numpy(dtype=float))
    invalid_mask = gene_na_or_blank.to_numpy() | stat_nonfinite
    n_invalid_dropped = int(invalid_mask.sum())
    if n_invalid_dropped > 0 and missing_policy == "error":
        raise ValueError(
            f"ranked_df contains {n_invalid_dropped} row(s) with missing/blank {gene_col!r} or non-finite {stat_col!r} "
            "(clean input explicitly or pass missing_policy='drop')"
        )

    valid_df = pd.DataFrame({
        gene_col: sub.loc[~invalid_mask, gene_col].astype(str).str.strip().values,
        stat_col: stat_num.loc[~invalid_mask].to_numpy(dtype=float),
    })
    n_before_dedup = int(len(valid_df))
    dup_mask = valid_df.duplicated(subset=[gene_col], keep=False)
    if dup_mask.any():
        dup_examples = valid_df.loc[dup_mask, gene_col].unique().tolist()
        if duplicate_policy == "error":
            raise ValueError(
                f"ranked_df contains {len(dup_examples)} duplicated {gene_col!r} key(s) (first: {dup_examples[0]!r}); "
                "deduplicate explicitly or pass duplicate_policy='keep_max_abs'/'keep_first'"
            )
        if duplicate_policy == "keep_max_abs":
            valid_df = (
                valid_df.assign(_abs_stat=np.abs(valid_df[stat_col]))
                .sort_values("_abs_stat", ascending=False, kind="mergesort")
                .drop_duplicates(subset=[gene_col], keep="first")
                .drop(columns=["_abs_stat"])
            )
        else:
            valid_df = valid_df.drop_duplicates(subset=[gene_col], keep="first")

    clean = valid_df.sort_values(stat_col, ascending=False, kind="mergesort").reset_index(drop=True)
    n_duplicates_dropped = n_before_dedup - int(len(clean))
    if len(clean) < 2:
        raise ValueError("Fewer than 2 valid ranked genes remain after cleaning")

    genes = clean[gene_col].to_numpy()
    stats_arr = clean[stat_col].to_numpy(dtype=float)
    abs_w = np.abs(stats_arr) ** float(weight)
    n_total = len(genes)

    rng = np.random.default_rng(int(seed))
    summary_rows = []
    curve_parts = []
    skipped_gene_sets: list[dict[str, object]] = []

    for gs_name, gs_genes in gene_sets.items():
        gs_set = {str(g) for g in gs_genes if g is not None and str(g).strip()}
        hit_mask = np.isin(genes, list(gs_set))
        n_hit = int(hit_mask.sum())
        if n_hit < int(min_size):
            skipped_gene_sets.append({"pathway": str(gs_name), "n_overlap": n_hit, "reason": f"below_min_size({int(min_size)})"})
            continue
        if n_hit > int(max_size):
            skipped_gene_sets.append({"pathway": str(gs_name), "n_overlap": n_hit, "reason": f"above_max_size({int(max_size)})"})
            continue
        if n_hit >= n_total:
            skipped_gene_sets.append({"pathway": str(gs_name), "n_overlap": n_hit, "reason": "covers_all_ranked_genes"})
            continue

        running, es, peak_idx = _running_es(stats_arr, hit_mask, float(weight))

        null_es = np.empty(int(n_perm), dtype=float)
        n_miss = n_total - n_hit
        miss_step = 1.0 / float(n_miss)
        for b in range(int(n_perm)):
            perm_hits = rng.choice(n_total, size=n_hit, replace=False)
            pmask = np.zeros(n_total, dtype=bool)
            pmask[perm_hits] = True
            w_perm = np.where(pmask, abs_w, 0.0)
            nr = float(w_perm.sum())
            if nr <= 0:
                w_perm = pmask.astype(float)
                nr = float(n_hit)
            step = (w_perm / nr) - np.where(pmask, 0.0, miss_step)
            rc = np.cumsum(step)
            hi = float(rc.max())
            lo = float(rc.min())
            null_es[b] = hi if abs(hi) >= abs(lo) else lo

        nes, pval = _normalize_es_from_null(es, null_es)
        if es >= 0:
            lead_mask = hit_mask.copy()
            lead_mask[peak_idx + 1 :] = False
        else:
            lead_mask = hit_mask.copy()
            lead_mask[:peak_idx] = False

        leading_genes = genes[lead_mask].tolist()
        leading_out = leading_genes if max_leading_edge is None else leading_genes[:max_leading_edge]
        summary_rows.append({
            "pathway": str(gs_name),
            "set_size": n_hit,
            "ES": round(es, 5),
            "NES": round(nes, 5) if math.isfinite(nes) else float("nan"),
            "pvalue": round(pval, 6) if math.isfinite(pval) else float("nan"),
            "peak_rank": int(peak_idx + 1),
            "n_leading_edge": len(leading_genes),
            "leading_edge": "/".join(leading_out),
        })

        curve_parts.append(pd.DataFrame({
            "pathway": str(gs_name),
            "x": np.arange(1, n_total + 1),
            "gene_symbol": genes,
            "runningScore": np.round(running, 6),
            "position": hit_mask.astype(int),
        }))

    summary_df = pd.DataFrame(summary_rows)
    if len(summary_df) > 0:
        adj = _bh_adjust(summary_df["pvalue"].to_numpy(dtype=float))
        summary_df["p_adjust"] = np.where(np.isfinite(adj), np.round(adj, 6), np.nan)
        summary_df = summary_df.sort_values(["pvalue", "NES"], ascending=[True, False], na_position="last").reset_index(drop=True)

    curves_df = pd.concat(curve_parts, ignore_index=True) if curve_parts else pd.DataFrame()

    params_used = {
        "gene_col": gene_col,
        "stat_col": stat_col,
        "weight": float(weight),
        "n_perm": int(n_perm),
        "min_size": int(min_size),
        "max_size": int(max_size),
        "max_leading_edge": max_leading_edge,
        "duplicate_policy": duplicate_policy,
        "missing_policy": missing_policy,
        "seed": int(seed),
        "n_rows_input": n_rows_input,
        "n_invalid_dropped": n_invalid_dropped,
        "n_duplicates_dropped": n_duplicates_dropped,
        "n_genes_ranked": int(n_total),
        "n_gene_sets_input": int(len(gene_sets)),
        "n_gene_sets_evaluated": int(len(summary_df)),
        "skipped_gene_sets": skipped_gene_sets,
        "pandas_version": pd.__version__,
        "numpy_version": np.__version__,
        "estimator": f"Subramanian 2005 weighted preranked GSEA (weight={float(weight)}, n_perm={int(n_perm)})",
    }

    return {
        "summary": summary_df,
        "running_curves": curves_df,
        "params_used": params_used,
    }
