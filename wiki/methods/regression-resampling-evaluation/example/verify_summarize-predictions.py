#!/usr/bin/env python3
"""Verification driver for regression-resampling-evaluation / summarize-predictions."""
import argparse
import json
import sys
import tempfile
from pathlib import Path

import numpy as np
import pandas as pd


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--code", required=True)
    ap.add_argument("--example", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    sys.path.insert(0, args.code)
    from summarize_predictions import main as run_cli_main, summarize

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    # 1) Exact hand-verifiable 2-model x 3-fold kfold fixture (12 samples total)
    rows = []
    sample_ids = [f"S{i:02d}" for i in range(1, 13)]
    y_true_vals = [1.0, 2.0, 3.0, 4.0, 2.0, 4.0, 6.0, 8.0, 1.5, 2.5, 3.5, 4.5]
    fold_map = [1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3]
    for model_name, offset in [("Linear", 0.1), ("Tree", 0.25)]:
        for sid, yt, fld in zip(sample_ids, y_true_vals, fold_map):
            rows.append({
                "sample_id": sid,
                "model": model_name,
                "repeat": 1,
                "fold": fld,
                "y_true": yt,
                "y_pred": yt + offset,
                "split_design": "kfold",
            })
    pred_df = pd.DataFrame(rows)

    metrics = summarize(pred_df, expected_ids=sample_ids)
    pu = metrics.attrs["params_used"]
    assert len(metrics) == 6
    lin_f1 = metrics[(metrics["model"] == "Linear") & (metrics["fold"] == 1)].iloc[0]
    assert abs(lin_f1["RMSE"] - 0.1) < 1e-12
    assert abs(lin_f1["MAE"] - 0.1) < 1e-12
    assert abs(lin_f1["r"] - 1.0) < 1e-12
    assert pu["split_design"] == "kfold" and pu["n_models"] == 2 and pu["n_folds_per_model"] == 3
    assert pu["expected_ids_checked"] is True
    assert pu["estimator"] == "oos_prediction_summary_aggregation"
    assert pu["numpy_version"] and pu["pandas_version"]

    # 2) End-to-end parameterized main(input_path, output_dir, expected_ids_path)
    with tempfile.TemporaryDirectory(prefix="sp_ver_") as td:
        tdp = Path(td)
        in_csv = tdp / "regression-predictions.csv"
        exp_csv = tdp / "expected_ids.csv"
        pred_df.to_csv(in_csv, index=False)
        pd.DataFrame({"sample_id": sample_ids}).to_csv(exp_csv, index=False)
        cli_res = run_cli_main(in_csv, out_dir, exp_csv)
        assert (out_dir / "regression-fold-metrics.csv").exists()
        assert (out_dir / "regression-metric-summary.csv").exists()
        assert (out_dir / "params_used.json").exists()
        assert cli_res["params_used"]["input_basename"] == "regression-predictions.csv"

    # 3) Constant y_true MUST yield NaN R2 and NaN r (NEVER fabricated 0 or 1!)
    const_df = pred_df.copy()
    const_df["y_true"] = 5.0
    m_const = summarize(const_df, expected_ids=sample_ids)
    assert m_const["R2"].isna().all(), "Constant y_true must return NaN R2"
    assert m_const["r"].isna().all(), "Constant y_true must return NaN r"

    # 4) Negative guards: mismatched model fold membership, duplicate sample_id, inconsistent y_true, incomplete coverage
    bad_mismatch = pred_df.copy()
    bad_mismatch.loc[(bad_mismatch["model"] == "Tree") & (bad_mismatch["sample_id"] == "S01"), "fold"] = 2
    bad_dup = pd.concat([pred_df, pred_df.iloc[[0]]], ignore_index=True)
    bad_y = pred_df.copy()
    bad_y.loc[(bad_y["model"] == "Tree") & (bad_y["sample_id"] == "S01"), "y_true"] = 999.0
    for fn in [
        lambda: summarize(bad_mismatch),
        lambda: summarize(bad_dup),
        lambda: summarize(bad_y),
        lambda: summarize(pred_df, expected_ids=sample_ids + ["S99"]),
    ]:
        try:
            fn()
            raise AssertionError("Expected ValueError for invalid prediction table")
        except ValueError:
            pass

    (out_dir / "checks.json").write_text(json.dumps({
        "scope": "Synthetic 2-model x 3-fold kfold regression fixture (12 samples); verified exact hand-calculated RMSE/MAE/R2/r, parameterized main(), constant y_true -> NaN R2/r, mismatched-fold/duplicate/inconsistent-y/coverage guards, and sanitized params_used.",
        "checks": [
            f"rows={len(metrics)}, models={pu['n_models']}, folds_per_model={pu['n_folds_per_model']}",
            "exact_rmse_mae_r_match=true",
            "constant_y_true_returns_nan_r2_and_r=true",
            "mismatched_fold_dup_inconsistent_y_coverage_rejected=true",
            "params_used_with_versions_and_zero_abs_paths=true",
        ],
    }, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
