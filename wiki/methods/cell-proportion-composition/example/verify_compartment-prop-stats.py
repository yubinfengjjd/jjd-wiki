"""Verification driver for cell-proportion-composition / compartment-prop-stats."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd
from scipy import stats


def _reference_bh(pvals: np.ndarray) -> np.ndarray:
    out = np.full(len(pvals), np.nan, dtype=float)
    valid = np.isfinite(pvals)
    if not valid.any():
        return out
    pv = pvals[valid]
    m = len(pv)
    order = np.argsort(pv)
    adj = pv[order] * m / np.arange(1, m + 1, dtype=float)
    adj = np.minimum.accumulate(adj[::-1])[::-1]
    adj = np.clip(adj, 0.0, 1.0)
    res = np.empty(m, dtype=float)
    res[order] = adj
    out[valid] = res
    return out


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    code_dir = Path(args.code)
    example_dir = Path(args.example)
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    sys.path.insert(0, str(code_dir))
    from compartment_prop_stats import run_compartment_prop_stats

    # 1. Descriptive normalization + single-ROI untestable gating + integer cell_type robustness on 4-ROI compartment slice
    cells = pd.read_csv(example_dir / "nirmal_compartment_cells.csv")
    res = run_compartment_prop_stats(
        cells,
        sample_col="roi_id",
        group_col="Stage",
        celltype_col="phenotype_abbrev",
        compartment_col="compartment",
    )

    prop_df = res["proportions"]
    tests_df = res["group_tests"]
    pu = res["params_used"]

    unit_sums = prop_df.groupby(["roi_id", "Stage", "compartment"])["proportion"].sum().to_numpy()
    assert np.allclose(unit_sums, 1.0, atol=1e-6), "Proportions per ROI x compartment must sum to 1"
    assert len(tests_df) > 0
    assert (tests_df["test_status"] == "untestable_insufficient_replicates").all()
    assert tests_df["p_value"].isna().all() and tests_df["padj"].isna().all()
    assert pu["min_replicates"] == 3
    assert pu["n_rows_dropped_missing"] == 0
    assert pu["scipy_version"] and pu["estimator"]

    # Integer cell_type label robustness check
    int_cells = cells.copy()
    label_map = {lbl: idx + 1 for idx, lbl in enumerate(sorted(int_cells["phenotype_abbrev"].astype(str).unique()))}
    int_cells["phenotype_int"] = int_cells["phenotype_abbrev"].astype(str).map(label_map).astype(int)
    res_int = run_compartment_prop_stats(
        int_cells,
        sample_col="roi_id",
        group_col="Stage",
        celltype_col="phenotype_int",
        compartment_col="compartment",
    )
    int_prop = res_int["proportions"]
    assert int(int_prop["count"].sum()) == len(cells)
    inv_map = {str(v): k for k, v in label_map.items()}
    int_prop_cmp = int_prop.assign(cell_type=int_prop["cell_type"].map(inv_map)).sort_values(
        ["roi_id", "Stage", "compartment", "cell_type"]
    ).reset_index(drop=True)
    str_prop_cmp = prop_df.sort_values(["roi_id", "Stage", "compartment", "cell_type"]).reset_index(drop=True)
    assert np.array_equal(int_prop_cmp["count"].to_numpy(), str_prop_cmp["count"].to_numpy())
    assert np.allclose(int_prop_cmp["proportion"].to_numpy(), str_prop_cmp["proportion"].to_numpy(), atol=1e-12)

    # 2. Multi-ROI independent replicate verification:
    # (a) Production default min_replicates=3 gates Normal (n=2) as untestable while testing IM(6) vs MIS(8)
    strat_cells = pd.read_csv(example_dir / "nirmal_stratified_cells.csv")
    res_strat3 = run_compartment_prop_stats(
        strat_cells,
        sample_col="roi_id",
        group_col="Stage",
        celltype_col="phenotype_abbrev",
        compartment_col=None,
    )
    t3 = res_strat3["group_tests"]
    norm_rows_3 = t3[(t3["group_a"] == "Normal") | (t3["group_b"] == "Normal")]
    assert (norm_rows_3["test_status"] == "untestable_insufficient_replicates").all()
    assert (t3["test_status"] == "tested_mann_whitney_u").any()

    # (b) Explicit min_replicates=2 enables Normal (n=2) vs IM/MIS while still gating Precursor (n=1)
    res_strat = run_compartment_prop_stats(
        strat_cells,
        sample_col="roi_id",
        group_col="Stage",
        celltype_col="phenotype_abbrev",
        compartment_col=None,
        min_replicates=2,
    )
    strat_prop = res_strat["proportions"]
    strat_tests = res_strat["group_tests"]

    strat_unit_sums = strat_prop.groupby(["roi_id", "Stage"])["proportion"].sum().to_numpy()
    assert np.allclose(strat_unit_sums, 1.0, atol=1e-6)
    tested_mask = strat_tests["test_status"] == "tested_mann_whitney_u"
    insufficient_mask = strat_tests["test_status"] == "untestable_insufficient_replicates"
    assert tested_mask.any() and insufficient_mask.any()
    assert ((strat_tests.loc[tested_mask, "n_roi_a"] >= 2) & (strat_tests.loc[tested_mask, "n_roi_b"] >= 2)).all()
    assert ((strat_tests.loc[insufficient_mask, "n_roi_a"] < 2) | (strat_tests.loc[insufficient_mask, "n_roi_b"] < 2)).all()
    assert strat_tests.loc[insufficient_mask, "p_value"].isna().all()
    assert strat_tests.loc[insufficient_mask, "padj"].isna().all()

    for row in strat_tests.loc[tested_mask].itertuples(index=False):
        sub_ct = strat_prop[strat_prop["cell_type"] == row.cell_type]
        va = sub_ct.loc[sub_ct["Stage"] == row.group_a, "proportion"].to_numpy(dtype=float)
        vb = sub_ct.loc[sub_ct["Stage"] == row.group_b, "proportion"].to_numpy(dtype=float)
        ref_mw = stats.mannwhitneyu(va, vb, alternative="two-sided")
        assert abs(float(row.u_statistic) - round(float(ref_mw.statistic), 4)) <= 1e-4
        assert abs(float(row.p_value) - float(ref_mw.pvalue)) <= 1e-12

    ref_padj = _reference_bh(strat_tests["p_value"].to_numpy(dtype=float))
    valid_padj = np.isfinite(ref_padj)
    assert np.allclose(strat_tests.loc[valid_padj, "padj"].to_numpy(dtype=float), ref_padj[valid_padj], atol=1e-12)
    assert strat_tests["padj"].dropna().between(0.0, 1.0).all()

    # 3. Negative guards: pre-astype(str) NA/blank group interception + explicit missing_policy='drop' count receipt
    bad_na = cells.copy()
    bad_na.loc[bad_na.index[0], "Stage"] = np.nan
    try:
        run_compartment_prop_stats(bad_na, sample_col="roi_id", group_col="Stage", celltype_col="phenotype_abbrev", compartment_col="compartment")
        raise AssertionError("Expected ValueError for NaN group label")
    except ValueError as exc:
        assert "Stage" in str(exc)

    bad_blank = cells.copy()
    bad_blank.loc[bad_blank.index[0], "phenotype_abbrev"] = "   "
    try:
        run_compartment_prop_stats(bad_blank, sample_col="roi_id", group_col="Stage", celltype_col="phenotype_abbrev", compartment_col="compartment")
        raise AssertionError("Expected ValueError for blank cell_type label")
    except ValueError as exc:
        assert "phenotype_abbrev" in str(exc)

    res_drop = run_compartment_prop_stats(
        bad_na, sample_col="roi_id", group_col="Stage", celltype_col="phenotype_abbrev",
        compartment_col="compartment", missing_policy="drop"
    )
    assert res_drop["params_used"]["n_rows_dropped_missing"] == 1
    assert res_drop["params_used"]["n_rows_retained"] == len(cells) - 1

    # 4. BLOCKER regression: overlapping sample_id across compared arms MUST NOT run pseudo-independent Mann-Whitney U
    ov_rows = []
    for sid in ("S1", "S2", "S3"):
        ov_rows.extend([{"sample_id": sid, "group": "A", "cell_type": "T"}] * 8)
        ov_rows.extend([{"sample_id": sid, "group": "A", "cell_type": "B"}] * 2)
        ov_rows.extend([{"sample_id": sid, "group": "B", "cell_type": "T"}] * 2)
        ov_rows.extend([{"sample_id": sid, "group": "B", "cell_type": "B"}] * 8)
    ov_df = pd.DataFrame(ov_rows)
    try:
        run_compartment_prop_stats(ov_df)
        raise AssertionError("Expected ValueError rejecting overlapping sample_id across groups A and B")
    except ValueError as exc:
        assert "overlapping" in str(exc).lower()

    res_ov_mark = run_compartment_prop_stats(ov_df, overlap_policy="mark_untestable")
    gt_ov = res_ov_mark["group_tests"]
    assert (gt_ov["test_status"] == "untestable_overlapping_samples").all()
    assert gt_ov["p_value"].isna().all() and gt_ov["padj"].isna().all()
    assert (gt_ov["n_overlapping_samples"] == 3).all()
    assert res_ov_mark["params_used"]["n_pairs_overlapping_samples"] == len(gt_ov)

    prop_df.to_csv(out_dir / "compartment_proportions.csv", index=False)
    tests_df.to_csv(out_dir / "compartment_single_roi_tests.csv", index=False)
    strat_tests.to_csv(out_dir / "stratified_multi_roi_tests.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(res_strat3["params_used"], indent=2) + "\n", encoding="utf-8")

    payload = {
        "scope": (
            "Two real Nirmal 2022 CyCIF slices: verified generic column defaults, min_replicates=3 production gate "
            "and explicit min_replicates=2 override, pre-astype(str) NA/blank interception and explicit drop accounting, "
            "integer cell_type robustness, Mann-Whitney U + BH FDR exact parity, and complete params_used receipt."
        ),
        "checks": [
            f"compartment_slice_cells={len(cells)}, units={len(unit_sums)}, untestable_pairs={len(tests_df)}",
            "unit_proportion_sums_equal_1=true",
            "integer_celltype_label_counts_consistent=true",
            "min_replicates_3_default_and_2_override_verified=true",
            "pre_astype_na_blank_rejected_and_drop_policy_counted=true",
            f"stratified_slice_cells={len(strat_cells)}, multi_roi_tested_pairs={int(tested_mask.sum())}, untestable_pairs={int(insufficient_mask.sum())}",
            "mann_whitney_u_and_bh_padj_exact_match=true",
            "params_used_with_versions_complete=true",
        ],
    }
    (out_dir / "checks.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
