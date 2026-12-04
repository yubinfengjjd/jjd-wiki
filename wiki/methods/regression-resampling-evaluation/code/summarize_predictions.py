"""Summarize held-out regression predictions; does not train or select a model.

Requires numpy/pandas only. Undefined R2/r remain NaN (never coerced to 0 or 1).
Three-layer governance compliant:
- Parameterized `summarize(frame, expected_ids=None)` & `main(input_path, output_dir, expected_ids_path)`
  with zero hardcoded paths required at call time.
- Exact constant-y_true guard (np.all(true == true[0]) / np.ptp(true) == 0) prevents floating-point
  rounding residuals on constant decimals such as [0.1, 0.1, 0.1] from producing bogus R2.
- Enforces expected_ids coverage across ALL split designs (including time_series & repeated_holdout),
  and rejects mismatched model fold membership, duplicate sample_id per fold, inconsistent y_true,
  and non-finite predictions.
- Attaches & writes sanitized `params_used` receipt (numpy/pandas versions, split_design, n_models,
  n_folds, expected_ids_checked, estimator; zero local absolute paths).
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
import pandas as pd

# Legacy module defaults for copy-paste scripts
INPUT = Path("analysis/regression-predictions.csv")
OUTPUT = Path("analysis")
EXPECTED_IDS = None

DESIGNS = {"kfold", "repeated_kfold", "group_kfold", "time_series", "repeated_holdout"}
REQUIRED = ["sample_id", "model", "repeat", "fold", "y_true", "y_pred", "split_design"]


def metric_row(frame: pd.DataFrame) -> dict:
    true = frame["y_true"].to_numpy(float)
    pred = frame["y_pred"].to_numpy(float)
    residual = pred - true
    # Exact constant-value check prevents floating-point residual sst > 0 on e.g. [0.1, 0.1, 0.1]
    is_const_true = (len(true) < 2) or bool(np.all(true == true[0])) or (float(np.ptp(true)) == 0.0)
    is_const_pred = (len(pred) < 2) or bool(np.all(pred == pred[0])) or (float(np.ptp(pred)) == 0.0)
    if is_const_true:
        r2 = np.nan
        corr = np.nan
    else:
        sst = float(np.square(true - true.mean()).sum())
        r2 = 1.0 - float(np.square(residual).sum()) / sst if sst > 0.0 else np.nan
        corr = float(np.corrcoef(true, pred)[0, 1]) if not is_const_pred else np.nan
    return dict(
        n_test=int(len(true)),
        RMSE=float(np.sqrt(np.square(residual).mean())),
        MAE=float(np.abs(residual).mean()),
        R2=float(r2),
        r=float(corr),
    )


def summarize(frame: pd.DataFrame, expected_ids=None) -> pd.DataFrame:
    if not isinstance(frame, pd.DataFrame):
        raise ValueError("frame must be a pandas DataFrame")
    missing = set(REQUIRED) - set(frame.columns)
    if missing:
        raise ValueError(f"Missing columns: {sorted(missing)}")
    if frame.empty or frame[REQUIRED].isna().any().any():
        raise ValueError("Empty table or missing required values")
    frame = frame.copy()
    for col in ["sample_id", "model", "split_design"]:
        frame[col] = frame[col].astype(str)
        if frame[col].str.strip().eq("").any():
            raise ValueError(f"Empty identifier: {col}")
    for col in ["repeat", "fold"]:
        x = pd.to_numeric(frame[col], errors="raise").to_numpy(float)
        if not np.isfinite(x).all() or (x < 1).any() or (x != np.floor(x)).any():
            raise ValueError(f"{col} must contain positive integers")
        frame[col] = x.astype(int)
    for col in ["y_true", "y_pred"]:
        frame[col] = pd.to_numeric(frame[col], errors="raise")
        if not np.isfinite(frame[col].to_numpy(float)).all():
            raise ValueError(f"Nonfinite {col}")

    designs = sorted(set(frame["split_design"]))
    if len(designs) != 1 or not set(designs) <= DESIGNS:
        raise ValueError("Use exactly one supported split_design per table")
    design = designs[0]

    keys = ["model", "repeat", "fold", "sample_id"]
    if frame.duplicated(keys).any():
        raise ValueError("Duplicate sample within a model/repeat/fold")
    if design != "repeated_holdout" and frame.duplicated(["model", "repeat", "sample_id"]).any():
        raise ValueError("Each sample may be held out once per repeat in this design")
    if frame.groupby("sample_id")["y_true"].nunique().gt(1).any():
        raise ValueError("Same sample_id has inconsistent y_true")

    models = sorted(frame["model"].unique().tolist())
    # Paired comparison: exactly the same test membership for every model.
    reference = None
    expected_set = None
    if expected_ids is not None:
        expected_list = [str(x).strip() for x in expected_ids]
        if not expected_list or any(not x for x in expected_list) or len(set(expected_list)) != len(expected_list):
            raise ValueError("expected_ids must be a non-empty sequence of unique non-blank sample_id values")
        expected_set = set(expected_list)

    expected_ids_checked = False
    for model in models:
        sub = frame.loc[frame["model"] == model]
        membership = set(map(tuple, sub[["repeat", "fold", "sample_id"]].to_numpy()))
        if reference is None:
            reference = membership
        elif membership != reference:
            raise ValueError("Models do not share the same held-out folds/samples")
        if expected_set is not None:
            expected_ids_checked = True
            if design in {"kfold", "repeated_kfold", "group_kfold"}:
                for _, rep in sub.groupby("repeat"):
                    if set(rep["sample_id"]) != expected_set:
                        raise ValueError("Incomplete or unexpected sample coverage")
            else:
                # For time_series and repeated_holdout, verify the evaluated held-out sample IDs
                # exactly match the declared expected_ids set (catching both missing and wrong IDs).
                if set(sub["sample_id"]) != expected_set:
                    raise ValueError(
                        f"Incomplete or unexpected sample coverage for split_design='{design}'"
                    )

    rows = []
    for (model, repeat, fold), sub in frame.groupby(["model", "repeat", "fold"], sort=True):
        rows.append(dict(model=model, repeat=int(repeat), fold=int(fold), **metric_row(sub), split_design=design))

    out = pd.DataFrame(rows)[["model", "repeat", "fold", "n_test", "RMSE", "MAE", "R2", "r", "split_design"]]
    out = out.sort_values(["model", "repeat", "fold"], kind="mergesort").reset_index(drop=True)
    out.attrs["params_used"] = {
        "split_design": design,
        "n_models": int(len(models)),
        "models": models,
        "n_repeats": int(out["repeat"].nunique()),
        "n_folds_per_model": int(len(out) // max(1, len(models))),
        "n_unique_samples": int(frame["sample_id"].nunique()),
        "expected_ids_checked": bool(expected_ids_checked),
        "n_undefined_r2_folds": int(out["R2"].isna().sum()),
        "n_undefined_r_folds": int(out["r"].isna().sum()),
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": "oos_prediction_summary_aggregation",
    }
    return out


def main(
    input_path: str | Path | None = None,
    output_dir: str | Path | None = None,
    expected_ids_path: str | Path | None = None,
) -> dict:
    in_p = Path(INPUT if input_path is None else input_path)
    out_p = Path(OUTPUT if output_dir is None else output_dir)
    exp_p = EXPECTED_IDS if expected_ids_path is None else Path(expected_ids_path)

    predictions = pd.read_csv(in_p, dtype={"sample_id": str, "model": str})
    expected = None if exp_p is None else pd.read_csv(exp_p, dtype={"sample_id": str})["sample_id"]
    metrics = summarize(predictions, expected)
    out_p.mkdir(parents=True, exist_ok=True)
    metrics.to_csv(out_p / "regression-fold-metrics.csv", index=False)
    summary = metrics.groupby("model", sort=True)[["RMSE", "MAE", "R2", "r"]].agg(["mean", "std"])
    summary.to_csv(out_p / "regression-metric-summary.csv")
    pu = dict(metrics.attrs.get("params_used", {}))
    pu["input_basename"] = in_p.name
    pu["expected_ids_basename"] = None if exp_p is None else Path(exp_p).name
    (out_p / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")
    return {"metrics": metrics, "summary": summary, "params_used": pu}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", default=None)
    ap.add_argument("--output", default=None)
    ap.add_argument("--expected-ids", default=None)
    cli_args = ap.parse_args()
    res = main(cli_args.input, cli_args.output, cli_args.expected_ids)
    print(res["summary"].to_string())
    print("Descriptive fold mean/SD only; correlated folds are not independent replicates.")
