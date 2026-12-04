"""Sample/compartment-level cell composition normalization and pairwise group testing.

Adapted from Nirmal et al., Cancer Discovery 2022 (PMC9167783).
Three-layer governance compliant: generic defaults ('sample_id', 'group', 'cell_type'),
exposed min_replicates=3 gate, strict sample-disjointness guard across compared groups
(overlap_policy='error'|'mark_untestable'), pre-astype(str) missing/blank label guard,
and complete params_used receipt with package versions.
"""
from __future__ import annotations

from itertools import combinations

import numpy as np
import pandas as pd
import scipy
from scipy import stats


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


def run_compartment_prop_stats(
    cells_df: pd.DataFrame,
    *,
    sample_col: str = "sample_id",
    group_col: str = "group",
    celltype_col: str = "cell_type",
    compartment_col: str | None = None,
    min_replicates: int = 3,
    missing_policy: str = "error",
    overlap_policy: str = "error",
) -> dict:
    """Compute per-sample/compartment normalized cell proportions and disjoint-sample Mann-Whitney U tests."""
    if not isinstance(cells_df, pd.DataFrame) or len(cells_df) == 0:
        raise ValueError("cells_df must be a non-empty DataFrame")
    if isinstance(min_replicates, bool) or not isinstance(min_replicates, (int, np.integer)) or int(min_replicates) < 2:
        raise ValueError("min_replicates must be an integer >= 2")
    min_replicates = int(min_replicates)
    if missing_policy not in ("error", "drop"):
        raise ValueError("missing_policy must be 'error' or 'drop'")
    if overlap_policy not in ("error", "mark_untestable"):
        raise ValueError("overlap_policy must be 'error' or 'mark_untestable'")

    required = [sample_col, group_col, celltype_col]
    if compartment_col is not None:
        required.append(compartment_col)
    missing = [c for c in required if c not in cells_df.columns]
    if missing:
        raise ValueError(f"Missing required columns: {sorted(set(missing))}")

    df = cells_df.copy()
    n_rows_input = int(len(df))

    # Pre-astype(str) guard against NA/None/blank labels
    bad_mask = pd.Series(False, index=df.index)
    missing_counts_by_col: dict[str, int] = {}
    for col in required:
        s = df[col]
        is_na = s.isna()
        is_blank = (~is_na) & s.astype(str).str.strip().eq("")
        col_bad = is_na | is_blank
        n_bad = int(col_bad.sum())
        missing_counts_by_col[col] = n_bad
        if n_bad > 0:
            if missing_policy == "error":
                raise ValueError(
                    f"Column {col!r} contains {n_bad} missing or blank value(s); clean labels explicitly or set missing_policy='drop'"
                )
            bad_mask |= col_bad

    n_rows_dropped_missing = int(bad_mask.sum())
    if n_rows_dropped_missing > 0:
        df = df.loc[~bad_mask].copy()
    if len(df) == 0:
        raise ValueError("No valid rows remain after dropping missing/blank grouping values")

    for col in required:
        df[col] = df[col].astype(str)

    group_keys = [sample_col, group_col] + ([compartment_col] if compartment_col is not None else [])
    all_celltypes = sorted(df[celltype_col].unique().tolist())

    counts = (
        df.groupby(group_keys + [celltype_col], observed=True)
        .size()
        .unstack(fill_value=0)
        .reindex(columns=all_celltypes, fill_value=0)
    )
    totals = counts.sum(axis=1)
    props = counts.div(totals.replace(0, np.nan), axis=0).fillna(0.0)

    long_counts = counts.stack().rename("count")
    long_props = props.stack().rename("proportion")
    prop_df = pd.concat([long_counts, long_props], axis=1).reset_index()
    prop_df.rename(columns={celltype_col: "cell_type"}, inplace=True)
    prop_df["total_cells"] = prop_df.groupby(group_keys, observed=True)["count"].transform("sum")

    sum_keys = [group_col] + ([compartment_col] if compartment_col is not None else []) + ["cell_type"]
    summary_df = (
        prop_df.groupby(sum_keys, observed=True)["proportion"]
        .agg(n_units="count", mean_proportion="mean", median_proportion="median", sd_proportion="std")
        .reset_index()
    )

    # Pairwise independent two-sample Mann-Whitney U tests: strictly require disjoint sample_id sets per arm
    test_rows = []
    n_pairs_overlapping_samples = 0
    split_cols = ([compartment_col] if compartment_col is not None else []) + ["cell_type"]
    for keys, sub in prop_df.groupby(split_cols, observed=True):
        if not isinstance(keys, tuple):
            keys = (keys,)
        groups_present = sorted(sub[group_col].unique().tolist())
        roi_series_by_group = {
            g: g_df.groupby(sample_col, sort=False)["proportion"].mean()
            for g, g_df in sub.groupby(group_col, observed=True)
        }
        for grp_a, grp_b in combinations(groups_present, 2):
            sa = roi_series_by_group[grp_a]
            sb = roi_series_by_group[grp_b]
            overlap_ids = sorted(set(sa.index.astype(str)) & set(sb.index.astype(str)))
            n_ov = int(len(overlap_ids))
            vals_a = sa.to_numpy(dtype=float)
            vals_b = sb.to_numpy(dtype=float)
            n_roi_a = int(len(vals_a))
            n_roi_b = int(len(vals_b))

            if n_ov > 0:
                if overlap_policy == "error":
                    raise ValueError(
                        f"Overlapping {sample_col!r} values across groups {grp_a!r} and {grp_b!r} "
                        f"({n_ov} shared sample(s), first: {overlap_ids[0]!r}); independent two-sample "
                        "Mann-Whitney U requires disjoint samples across arms (use a paired test or set overlap_policy='mark_untestable')"
                    )
                n_pairs_overlapping_samples += 1
                u_stat = np.nan
                p_val = np.nan
                status = "untestable_overlapping_samples"
            elif n_roi_a < min_replicates or n_roi_b < min_replicates:
                u_stat = np.nan
                p_val = np.nan
                status = "untestable_insufficient_replicates"
            elif np.ptp(np.concatenate([vals_a, vals_b])) == 0.0:
                u_stat = np.nan
                p_val = np.nan
                status = "untestable_zero_variance"
            else:
                mw = stats.mannwhitneyu(vals_a, vals_b, alternative="two-sided")
                u_stat = float(mw.statistic)
                p_val = float(mw.pvalue)
                status = "tested_mann_whitney_u" if np.isfinite(p_val) else "untestable_zero_variance"

            row = {col: val for col, val in zip(split_cols, keys)}
            row.update({
                "group_a": grp_a,
                "group_b": grp_b,
                "n_roi_a": n_roi_a,
                "n_roi_b": n_roi_b,
                "n_overlapping_samples": n_ov,
                "mean_prop_a": round(float(np.mean(vals_a)), 6),
                "mean_prop_b": round(float(np.mean(vals_b)), 6),
                "u_statistic": round(u_stat, 4) if np.isfinite(u_stat) else np.nan,
                "p_value": p_val if np.isfinite(p_val) else np.nan,
                "test_status": status,
            })
            test_rows.append(row)

    tests_df = pd.DataFrame(test_rows)
    if len(tests_df) > 0:
        tests_df["padj"] = _bh_adjust(tests_df["p_value"].to_numpy(dtype=float))
        tests_df = tests_df.sort_values(["padj", "p_value"], na_position="last").reset_index(drop=True)

    params_used = {
        "sample_col": sample_col,
        "group_col": group_col,
        "celltype_col": celltype_col,
        "compartment_col": compartment_col,
        "min_replicates": min_replicates,
        "missing_policy": missing_policy,
        "overlap_policy": overlap_policy,
        "n_rows_input": n_rows_input,
        "n_rows_retained": int(len(df)),
        "n_rows_dropped_missing": n_rows_dropped_missing,
        "missing_counts_by_col": missing_counts_by_col,
        "n_samples": int(df[sample_col].nunique()),
        "n_groups": int(df[group_col].nunique()),
        "n_celltypes": int(len(all_celltypes)),
        "n_test_pairs_total": int(len(tests_df)),
        "n_test_pairs_tested": int((tests_df["test_status"] == "tested_mann_whitney_u").sum()) if len(tests_df) > 0 else 0,
        "n_pairs_overlapping_samples": int(n_pairs_overlapping_samples),
        "bh_scope": "all_testable_pairs_across_compartments_and_celltypes",
        "scipy_version": scipy.__version__,
        "pandas_version": pd.__version__,
        "numpy_version": np.__version__,
        "estimator": f"per-sample/compartment proportion normalization + independent disjoint-sample Mann-Whitney U (min_replicates={min_replicates}) + BH-FDR",
    }

    return {
        "proportions": prop_df,
        "summary": summary_df,
        "group_tests": tests_df,
        "params_used": params_used,
    }
