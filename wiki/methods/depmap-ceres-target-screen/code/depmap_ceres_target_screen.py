"""DepMap CERES and clinical-expression druggable-target screen.

Input matrices use genes as rows and samples as columns. The implementation is
path-agnostic and writes deterministic TSV/JSON outputs beneath ``out_dir``.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path
from typing import Any, Iterable


def _enable_windows_conda_dlls() -> None:
    """Make conda DLLs resolvable when this module runs in a Windows conda env."""
    if os.name != "nt":
        return
    dll_dir = Path(sys.executable).resolve().parent / "Library" / "bin"
    if dll_dir.is_dir():
        os.add_dll_directory(str(dll_dir))
        os.environ["PATH"] = str(dll_dir) + os.pathsep + os.environ.get("PATH", "")


_enable_windows_conda_dlls()

import numpy as np
import pandas as pd
import scipy
from scipy.stats import pearsonr


BOUNDARY_NOTE = (
    "DepMap CERES associations reflect in-vitro cell-line proliferation dependency; "
    "they do not by themselves establish in-vivo safety, a therapeutic window, or clinical efficacy."
)

TARGET_COLUMNS = (
    "gene",
    "tumor_pearson_r",
    "tumor_p",
    "tumor_fdr",
    "n_tumor_samples",
    "depmap_pearson_r",
    "depmap_p",
    "depmap_fdr",
    "n_cellline_samples",
    "passes_thresholds",
    "boundary_note",
)


def _write_json(payload: dict[str, Any], path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
    )


def _as_gene_by_sample_matrix(df: pd.DataFrame, label: str) -> pd.DataFrame:
    if not isinstance(df, pd.DataFrame):
        raise TypeError(f"{label} must be a pandas DataFrame with genes as rows and samples as columns")
    out = df.copy()
    if "gene" in out.columns:
        out = out.set_index("gene")
    if out.empty:
        raise ValueError(f"{label} is empty")
    if out.index.has_duplicates:
        raise ValueError(f"{label} row gene identifiers must be unique")
    if out.columns.has_duplicates:
        raise ValueError(f"{label} sample identifiers must be unique")
    if len(out.columns) == 0:
        raise ValueError(f"{label} has no sample columns")
    try:
        numeric = out.apply(pd.to_numeric, errors="raise")
    except Exception as exc:
        raise ValueError(f"{label} must contain only numeric expression/CERES values") from exc
    return numeric


def _as_score_series(score: pd.Series | dict[str, float], label: str) -> pd.Series:
    if isinstance(score, pd.Series):
        series = score.copy()
    elif isinstance(score, dict):
        series = pd.Series(score)
    else:
        raise TypeError(f"{label} must be a pandas Series or a dict keyed by sample ID")
    if series.empty:
        raise ValueError(f"{label} is empty")
    if series.index.has_duplicates:
        raise ValueError(f"{label} sample identifiers must be unique")
    try:
        return pd.to_numeric(series, errors="raise")
    except Exception as exc:
        raise ValueError(f"{label} must contain numeric phenotype scores") from exc


def _ordered_intersection(left: Iterable[str], right: Iterable[str]) -> list[str]:
    right_set = {str(x) for x in right}
    return [str(x) for x in left if str(x) in right_set]


def _overlap_samples(matrix: pd.DataFrame, score: pd.Series, matrix_label: str, score_label: str) -> tuple[list[str], np.ndarray]:
    sample_ids = _ordered_intersection([str(c) for c in matrix.columns], [str(i) for i in score.index])
    if not sample_ids:
        raise ValueError(f"{matrix_label} and {score_label} have no overlapping sample IDs")
    if len(sample_ids) < 5:
        raise ValueError(f"{matrix_label} and {score_label} have fewer than 5 overlapping samples")

    # Matrix columns and score index may not be strings in caller objects; map through string keys.
    col_map = {str(c): c for c in matrix.columns}
    idx_map = {str(i): i for i in score.index}
    original_cols = [col_map[s] for s in sample_ids]
    original_idx = [idx_map[s] for s in sample_ids]
    values = score.loc[original_idx].to_numpy(dtype=float)
    if not np.isfinite(values).all():
        raise ValueError(f"{score_label} contains NaN or infinite scores on overlapping samples")
    if float(np.var(values)) == 0.0:
        raise ValueError(f"{score_label} has zero variance on overlapping samples")
    return original_cols, values


def _bh_fdr(pvalues: list[float]) -> list[float]:
    arr = np.asarray(pvalues, dtype=float)
    q = np.full(arr.shape, np.nan, dtype=float)
    valid = np.isfinite(arr)
    valid_idx = np.flatnonzero(valid)
    m = len(valid_idx)
    if m == 0:
        return q.tolist()
    order = valid_idx[np.argsort(arr[valid_idx], kind="mergesort")]
    ranked = arr[order]
    adjusted = ranked * m / np.arange(1, m + 1, dtype=float)
    adjusted = np.minimum.accumulate(adjusted[::-1])[::-1]
    adjusted = np.clip(adjusted, 0.0, 1.0)
    q[order] = adjusted
    return q.tolist()


def _corr_or_nan(x: np.ndarray, y: np.ndarray) -> tuple[float, float]:
    if float(np.var(x)) == 0.0:
        return float("nan"), float("nan")
    result = pearsonr(x, y)
    return float(result.statistic), float(result.pvalue)


def _normalise_druggable_genes(druggable_genes: Iterable[str]) -> list[str]:
    if isinstance(druggable_genes, str):
        genes = [druggable_genes]
    else:
        try:
            genes = list(druggable_genes)
        except TypeError as exc:
            raise TypeError("druggable_genes must be an iterable of gene symbols") from exc
    seen: set[str] = set()
    out: list[str] = []
    for gene in genes:
        symbol = str(gene).strip()
        if symbol and symbol not in seen:
            seen.add(symbol)
            out.append(symbol)
    if not out:
        raise ValueError("druggable_genes is empty")
    return out


def _passes_screen_thresholds(
    tumor_r: float,
    depmap_r: float,
    tumor_p: float,
    depmap_p: float,
    tumor_fdr: float,
    depmap_fdr: float,
    expr_r_min: float,
    ceres_r_max: float,
    p_max: float,
    p_mode: str = "raw_p",
) -> bool:
    """Strict screen gates; exact threshold equality never passes."""
    if p_mode not in {"raw_p", "fdr"}:
        raise ValueError("p_mode must be 'raw_p' or 'fdr'")
    finite = all(np.isfinite(value) for value in (tumor_r, depmap_r, tumor_p, depmap_p, tumor_fdr, depmap_fdr))
    if not finite or not (float(tumor_r) > float(expr_r_min) and float(depmap_r) < float(ceres_r_max)):
        return False
    if p_mode == "raw_p":
        return bool(float(tumor_p) < float(p_max) and float(depmap_p) < float(p_max))
    return bool(float(tumor_fdr) < float(p_max) and float(depmap_fdr) < float(p_max))


def run_depmap_ceres_target_screen(
    tumor_expr_df: pd.DataFrame,
    tumor_score_series: pd.Series | dict[str, float],
    depmap_ceres_df: pd.DataFrame,
    depmap_score_series: pd.Series | dict[str, float],
    druggable_genes: Iterable[str],
    out_dir: str | Path,
    expr_r_min: float = 0.5,
    ceres_r_max: float = -0.5,
    p_max: float = 0.05,
    p_mode: str = "raw_p",
) -> dict[str, Any]:
    """Screen druggable genes by concordant tumor-expression and CERES correlations.

    Positive ``tumor_pearson_r`` means higher tumor expression tracks the phenotype
    score. Negative ``depmap_pearson_r`` means stronger CRISPR dependency (more
    negative CERES) tracks the phenotype score. Both sides use two-sided Pearson
    p-values and always reports Benjamini-Hochberg FDR. ``p_mode="raw_p"``
    applies strict raw-p gates while still computing/reporting FDR; ``p_mode="fdr"``
    applies strict BH-FDR gates. Correlation thresholds are strict inequalities
    (``expr_r > expr_r_min`` and ``ceres_r < ceres_r_max``) in both modes.
    """
    tumor = _as_gene_by_sample_matrix(tumor_expr_df, "tumor_expr_df")
    depmap = _as_gene_by_sample_matrix(depmap_ceres_df, "depmap_ceres_df")
    tumor_score = _as_score_series(tumor_score_series, "tumor_score_series")
    depmap_score = _as_score_series(depmap_score_series, "depmap_score_series")
    genes = _normalise_druggable_genes(druggable_genes)
    if p_mode not in {"raw_p", "fdr"}:
        raise ValueError("p_mode must be 'raw_p' or 'fdr'")

    for name, value in {
        "expr_r_min": expr_r_min,
        "ceres_r_max": ceres_r_max,
        "p_max": p_max,
    }.items():
        if not np.isfinite(float(value)):
            raise ValueError(f"{name} must be finite")
    if not 0.0 < float(p_max) <= 1.0:
        raise ValueError("p_max must be in the interval (0, 1]")

    tumor_cols, tumor_score_values = _overlap_samples(tumor, tumor_score, "tumor_expr_df", "tumor_score_series")
    depmap_cols, depmap_score_values = _overlap_samples(depmap, depmap_score, "depmap_ceres_df", "depmap_score_series")

    # Step 1: Compute per-gene Pearson r, two-sided p, and Benjamini-Hochberg FDR
    # independently across EACH side's FULL testable gene family BEFORE intersecting
    # with druggable_genes (prevents optimistic FDR deflation from subset-only BH).
    tumor_stats: dict[str, tuple[float, float]] = {}
    tumor_gene_order: list[str] = []
    for idx in tumor.index:
        g = str(idx)
        if g in tumor_stats:
            continue
        expr = tumor.loc[idx, tumor_cols].to_numpy(dtype=float)
        tumor_stats[g] = _corr_or_nan(expr, tumor_score_values)
        tumor_gene_order.append(g)
    tumor_p_all = [tumor_stats[g][1] for g in tumor_gene_order]
    tumor_fdr_all = _bh_fdr(tumor_p_all)
    tumor_fdr_map = dict(zip(tumor_gene_order, tumor_fdr_all))
    n_tumor_genes_tested = int(sum(np.isfinite(p) for p in tumor_p_all))

    depmap_stats: dict[str, tuple[float, float]] = {}
    depmap_gene_order: list[str] = []
    for idx in depmap.index:
        g = str(idx)
        if g in depmap_stats:
            continue
        ceres = depmap.loc[idx, depmap_cols].to_numpy(dtype=float)
        depmap_stats[g] = _corr_or_nan(ceres, depmap_score_values)
        depmap_gene_order.append(g)
    depmap_p_all = [depmap_stats[g][1] for g in depmap_gene_order]
    depmap_fdr_all = _bh_fdr(depmap_p_all)
    depmap_fdr_map = dict(zip(depmap_gene_order, depmap_fdr_all))
    n_depmap_genes_tested = int(sum(np.isfinite(p) for p in depmap_p_all))

    # Step 2: Intersect with druggable_genes and apply strict p_mode gates using the
    # full-family BH FDR values computed above.
    shared_gene_set = set(tumor_stats.keys()) & set(depmap_stats.keys())
    effective_genes = [gene for gene in genes if gene in shared_gene_set]

    raw_rows: list[dict[str, Any]] = []
    for gene in effective_genes:
        tumor_r, tumor_p = tumor_stats[gene]
        depmap_r, depmap_p = depmap_stats[gene]
        t_fdr = tumor_fdr_map[gene]
        d_fdr = depmap_fdr_map[gene]
        raw_rows.append(
            {
                "gene": gene,
                "tumor_pearson_r": tumor_r,
                "tumor_p": tumor_p,
                "tumor_fdr": t_fdr,
                "n_tumor_samples": int(len(tumor_cols)),
                "depmap_pearson_r": depmap_r,
                "depmap_p": depmap_p,
                "depmap_fdr": d_fdr,
                "n_cellline_samples": int(len(depmap_cols)),
                "passes_thresholds": _passes_screen_thresholds(
                    tumor_r, depmap_r, tumor_p, depmap_p,
                    t_fdr, d_fdr, float(expr_r_min), float(ceres_r_max), float(p_max), p_mode,
                ),
                "boundary_note": BOUNDARY_NOTE,
            }
        )

    hits = [row for row in raw_rows if row["passes_thresholds"]]
    hits.sort(
        key=lambda row: (
            -row["tumor_pearson_r"],
            row["depmap_pearson_r"],
            row["gene"],
        )
    )

    target = pd.DataFrame(hits, columns=TARGET_COLUMNS)
    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    target_path = out_path / "target_screen.tsv"
    target.to_csv(target_path, sep="\t", index=False, float_format="%.8g", lineterminator="\n")

    params = {
        "n_tumor_input": int(len(tumor.columns)),
        "n_tumor_effective": int(len(tumor_cols)),
        "n_celllines_input": int(len(depmap.columns)),
        "n_celllines_effective": int(len(depmap_cols)),
        "n_tumor_genes_input": int(len(tumor_gene_order)),
        "n_tumor_genes_tested": n_tumor_genes_tested,
        "n_depmap_genes_input": int(len(depmap_gene_order)),
        "n_depmap_genes_tested": n_depmap_genes_tested,
        "n_shared_genes": int(len(shared_gene_set)),
        "n_druggable_input": int(len(genes)),
        "n_druggable_effective": int(len(effective_genes)),
        "expr_r_min": float(expr_r_min),
        "ceres_r_max": float(ceres_r_max),
        "p_max": float(p_max),
        "p_mode": p_mode,
        "fdr_correction_scope": "independent_full_testable_gene_family_per_side_before_druggable_intersection",
        "scipy_version": scipy.__version__,
        "pandas_version": pd.__version__,
        "estimator": "per-gene Pearson correlation with two-sided p-values and per-side full-gene-family Benjamini-Hochberg FDR before druggable intersection",
        "estimator_scope": "in-vitro dependency-by-expression screen for target prioritization, not proof of clinical efficacy",
        "p_adjust": "Benjamini-Hochberg FDR computed over each side's full testable gene family before druggable intersection (p_mode selects raw_p or fdr gate)",
        "boundary_note": BOUNDARY_NOTE,
    }
    params_path = out_path / "params_used.json"
    _write_json(params, params_path)

    return {
        "target_screen": target,
        "target_screen_path": target_path,
        "params_used_path": params_path,
        "params": params,
        "all_gene_stats": pd.DataFrame(raw_rows),
    }


__all__ = ["run_depmap_ceres_target_screen", "BOUNDARY_NOTE", "_passes_screen_thresholds"]
