"""Explain an already fitted model; never split data, fit, tune, or save files.

Pure SHAP attribution wrapper supporting tree, linear, and model_agnostic explainers.
Caller owns background, sample selection, and positive-class meaning.
Input DataFrames must have identical ordered unique finite numeric feature columns.
Three-layer governance compliant: deterministic tie-breaking, strict input guards,
backward-compatible `diagnostics`, and standardized `params_used` receipt.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
import shap


def explain_model(
    model,
    background: pd.DataFrame,
    samples: pd.DataFrame,
    *,
    explainer_kind: str,
    task: str = "regression",
    output_index: int = 1,
    top_n: int = 15,
    min_mean_abs_shap: float = 0.0,
    explainer_parameters: dict | None = None,
    call_parameters: dict | None = None,
) -> dict:
    """Return values, summary/samples tables, diagnostics, and params_used without training."""
    if not isinstance(background, pd.DataFrame) or not isinstance(samples, pd.DataFrame):
        raise TypeError("background and samples must be pandas DataFrames")
    if not background.columns.equals(samples.columns) or not samples.columns.is_unique:
        raise ValueError("background/samples require identical unique feature order")
    if background.empty or samples.empty:
        raise ValueError("background and samples must be nonempty")
    if task not in ("regression", "classification"):
        raise ValueError("task must be regression or classification")
    if isinstance(top_n, bool) or not isinstance(top_n, (int, np.integer)) or int(top_n) < 1:
        raise ValueError("top_n must be a positive integer")
    if isinstance(min_mean_abs_shap, bool) or not isinstance(min_mean_abs_shap, (int, float, np.number)) or not np.isfinite(min_mean_abs_shap) or float(min_mean_abs_shap) < 0:
        raise ValueError("min_mean_abs_shap must be a finite nonnegative number")
    if isinstance(output_index, bool) or not isinstance(output_index, (int, np.integer)) or int(output_index) < 0:
        raise ValueError("output_index must be a non-negative integer")

    try:
        raw = samples.to_numpy(dtype=float, copy=True)
        bg_raw = background.to_numpy(dtype=float, copy=True)
    except (ValueError, TypeError) as exc:
        raise ValueError("Features must be numeric values") from exc
    if not np.isfinite(raw).all() or not np.isfinite(bg_raw).all():
        raise ValueError("Features must be finite numeric values")

    options = dict(explainer_parameters or {})
    if explainer_kind == "tree":
        explainer = shap.TreeExplainer(model, **options)
    elif explainer_kind == "linear":
        explainer = shap.LinearExplainer(model, background.copy(), **options)
    elif explainer_kind == "model_agnostic":
        predict = (
            (lambda x: model.predict_proba(x)[:, int(output_index)])
            if task == "classification"
            else model.predict
        )
        explainer = shap.Explainer(predict, background.copy(), **options)
    else:
        raise ValueError("Unknown explainer_kind")

    explanation = explainer(samples.copy(), **dict(call_parameters or {}))
    values = np.asarray(explanation.values, dtype=float)
    if values.ndim == 3:
        values = values[:, :, int(output_index)]
    if values.shape != raw.shape:
        raise ValueError(f"Expected sample by feature SHAP array, got {values.shape}")

    importance = np.abs(values).mean(axis=0)
    total = float(importance.sum())
    percent = np.divide(100.0 * importance, total, out=np.zeros_like(importance), where=total != 0.0)
    summary = pd.DataFrame(dict(feature=samples.columns.astype(str), shap=importance, percent=percent))
    summary = summary.sort_values(["shap", "feature"], ascending=[False, True], kind="mergesort")
    summary = summary[summary["shap"] >= float(min_mean_abs_shap)].head(int(top_n)).reset_index(drop=True)

    selected = samples.columns.astype(str).get_indexer(summary["feature"])
    span = np.ptp(raw, axis=0)
    scaled = np.divide(raw - raw.min(axis=0), span, out=np.zeros_like(raw), where=span != 0.0)
    long_df = pd.DataFrame(dict(
        feature=np.tile(summary["feature"].to_numpy(), len(samples)),
        shap=values[:, selected].ravel(),
        feature_value=scaled[:, selected].ravel(),
    ))

    diagnostics = dict(
        explainer_kind=explainer_kind,
        task=task,
        output_index=int(output_index),
        n_background=int(len(background)),
        n_samples=int(len(samples)),
        n_features=int(len(samples.columns)),
        feature_order=samples.columns.astype(str).tolist(),
        percent_denominator="all features",
        feature_value_scale="per feature min/max in explanation samples; constant=0",
        shap_version=shap.__version__,
        model_training="caller supplied fitted model",
    )
    params_used = dict(
        explainer_kind=explainer_kind,
        task=task,
        output_index=int(output_index),
        top_n=int(top_n),
        min_mean_abs_shap=float(min_mean_abs_shap),
        n_background=int(len(background)),
        n_samples=int(len(samples)),
        n_features=int(len(samples.columns)),
        n_features_retained=int(len(summary)),
        percent_denominator="all_features_before_filtering",
        shap_version=shap.__version__,
        numpy_version=np.__version__,
        pandas_version=pd.__version__,
        estimator=f"shap_{explainer_kind}_explainer ({task})",
    )
    return dict(values=values, summary=summary, samples=long_df, diagnostics=diagnostics, params_used=params_used)
