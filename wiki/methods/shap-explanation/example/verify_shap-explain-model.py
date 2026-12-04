#!/usr/bin/env python3
"""Verification driver for shap-explanation / shap-explain-model."""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.linear_model import LinearRegression, LogisticRegression
from sklearn.tree import DecisionTreeRegressor
from xgboost import XGBClassifier


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--code", required=True)
    ap.add_argument("--example", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    sys.path.insert(0, args.code)
    from explain_model import explain_model

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    # 1) Exact analytical linear model verification: independent features -> SHAP_ij = coef_j * (x_ij - mean_bg_j)
    rng = np.random.default_rng(42)
    cols = ["feat_A", "feat_B", "feat_C", "feat_D"]
    X_bg = pd.DataFrame(rng.normal(size=(80, 4)), columns=cols)
    X_exp = pd.DataFrame(rng.normal(size=(25, 4)), columns=cols)
    coefs = np.array([3.0, -1.5, 0.5, 0.0])
    y_bg = X_bg.to_numpy() @ coefs + 2.0

    lin_model = LinearRegression().fit(X_bg, y_bg)
    res_lin = explain_model(
        lin_model, X_bg, X_exp,
        explainer_kind="linear",
        task="regression",
        top_n=4,
        min_mean_abs_shap=0.0,
        explainer_parameters={"feature_perturbation": "interventional"},
    )
    expected_vals = (X_exp.to_numpy() - X_bg.to_numpy().mean(axis=0)) * lin_model.coef_
    assert np.allclose(res_lin["values"], expected_vals, atol=1e-6), "LinearExplainer SHAP deviated from closed-form solution"
    assert abs(res_lin["summary"]["percent"].sum() - 100.0) < 1e-6
    assert len(res_lin["samples"]) == len(X_exp) * len(res_lin["summary"])
    assert res_lin["summary"]["feature"].iloc[0] == "feat_A"
    pu = res_lin["params_used"]
    assert pu["explainer_kind"] == "linear" and pu["n_features_retained"] == 4
    assert pu["effective_output_index"] == 0 and pu["shap_output_mode"] == "single_output_regression"
    assert pu["shap_version"] and pu["numpy_version"] and pu["pandas_version"]
    assert pu["estimator"] == "shap_linear_explainer (regression)"
    assert res_lin["diagnostics"]["shap_version"] == pu["shap_version"]

    # 2) Binary LogisticRegression + LinearExplainer class-index semantics & out-of-bounds rejection
    y_bin = (y_bg > np.median(y_bg)).astype(int)
    clf = LogisticRegression(random_state=42).fit(X_bg, y_bin)
    res_c1 = explain_model(
        clf, X_bg, X_exp,
        explainer_kind="linear", task="classification", output_index=1,
        explainer_parameters={"feature_perturbation": "interventional"},
    )
    res_c0 = explain_model(
        clf, X_bg, X_exp,
        explainer_kind="linear", task="classification", output_index=0,
        explainer_parameters={"feature_perturbation": "interventional"},
    )
    assert np.allclose(res_c0["values"], -res_c1["values"], atol=1e-12), "Binary class 0 log-odds SHAP must negate class 1"
    assert res_c1["params_used"]["effective_output_index"] == 1
    assert res_c1["params_used"]["shap_output_mode"] == "binary_single_output_positive_class"
    assert res_c1["params_used"]["output_scale"] == "log_odds_or_margin"
    assert res_c0["params_used"]["effective_output_index"] == 0
    assert res_c0["params_used"]["shap_output_mode"] == "binary_single_output_negated_for_class_0"
    assert res_c0["diagnostics"]["effective_output_index"] == 0

    oob_raised = False
    try:
        explain_model(clf, X_bg, X_exp, explainer_kind="linear", task="classification", output_index=99)
    except ValueError:
        oob_raised = True
    assert oob_raised, "output_index=99 on binary classifier MUST raise ValueError"

    # 3) Deterministic TreeExplainer smoke check + XGBClassifier probability output_scale regression
    tree_model = DecisionTreeRegressor(max_depth=3, random_state=42).fit(X_bg, y_bg)
    res_tree = explain_model(tree_model, X_bg, X_exp, explainer_kind="tree", task="regression", top_n=3)
    assert res_tree["values"].shape == X_exp.shape
    assert len(res_tree["summary"]) == 3
    assert res_tree["params_used"]["estimator"] == "shap_tree_explainer (regression)"

    xgb_clf = XGBClassifier(
        n_estimators=12, max_depth=2, learning_rate=0.2,
        random_state=42, n_jobs=1, eval_metric="logloss",
    ).fit(X_bg, y_bin)
    res_xgb_prob = explain_model(
        xgb_clf, X_bg, X_exp,
        explainer_kind="tree",
        task="classification",
        output_index=1,
        explainer_parameters={"data": X_bg.copy(), "model_output": "probability"},
    )
    assert res_xgb_prob["diagnostics"]["output_scale"] == "probability"
    assert res_xgb_prob["params_used"]["output_scale"] == "probability"
    assert res_xgb_prob["params_used"]["effective_output_index"] == 1
    prob_reconstructed = res_xgb_prob["base_values"] + res_xgb_prob["values"].sum(axis=1)
    prob_true = xgb_clf.predict_proba(X_exp)[:, 1]
    assert np.max(np.abs(prob_reconstructed - prob_true)) < 1e-6, (
        f"XGB probability SHAP additivity error: {np.max(np.abs(prob_reconstructed - prob_true))}"
    )

    # 4) Negative guards: mismatched feature order, NaN feature, unknown explainer_kind, top_n < 1
    X_bad_order = X_exp[list(reversed(cols))]
    X_nan = X_exp.copy()
    X_nan.iloc[0, 0] = np.nan
    for fn in [
        lambda: explain_model(lin_model, X_bg, X_bad_order, explainer_kind="linear"),
        lambda: explain_model(lin_model, X_bg, X_nan, explainer_kind="linear"),
        lambda: explain_model(lin_model, X_bg, X_exp, explainer_kind="unknown_kind"),
        lambda: explain_model(lin_model, X_bg, X_exp, explainer_kind="linear", top_n=0),
    ]:
        try:
            fn()
            raise AssertionError("Expected ValueError for invalid SHAP input")
        except ValueError:
            pass

    res_lin["summary"].to_csv(out_dir / "shap_summary.csv", index=False)
    res_lin["samples"].to_csv(out_dir / "shap_samples.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")
    (out_dir / "checks.json").write_text(json.dumps({
        "scope": "Analytical linear regression (exact closed-form SHAP parity < 1e-6) + binary LogisticRegression LinearExplainer class-index antisymmetry & OOB rejection + deterministic DecisionTree TreeExplainer; verified diagnostics and complete params_used.",
        "checks": [
            f"n_bg={len(X_bg)}, n_samples={len(X_exp)}, n_features={len(cols)}",
            "closed_form_linear_shap_exact_parity=true",
            "binary_logreg_class0_negates_class1_and_oob99_rejected=true",
            "tree_explainer_verified=true",
            "feature_order_nan_explainer_topn_rejected=true",
            "params_used_with_versions_complete=true",
        ],
    }, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
