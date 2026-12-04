"""Explain an already fitted model; never split data, fit, tune, or save files.

Pure SHAP attribution wrapper supporting tree, linear, and model_agnostic explainers.
Caller owns background, sample selection, and positive-class meaning.
Input DataFrames must have identical ordered unique finite numeric feature columns.
Three-layer governance compliant:
- Strict class/output_index bounds enforcement across multi-output (3D) and binary
  single-output (2D log-odds/margin) classifiers: rejects out-of-bounds indices (e.g., 99),
  negates binary log-odds attributions faithfully when class 0 is requested, and records
  requested_output_index / effective_output_index / shap_output_mode / output_scale honestly
  in both diagnostics and params_used.
- Deterministic tie-breaking, strict input guards, backward-compatible diagnostics, and
  standardized params_used receipt.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
import shap


def _infer_n_classes(model) -> int | None:
    classes = getattr(model, "classes_", None)
    if classes is not None:
        try:
            return int(len(classes))
        except TypeError:
            return None
    n_cls = getattr(model, "n_classes_", None)
    if isinstance(n_cls, (int, np.integer)):
        return int(n_cls)
    return None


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

    req_idx = int(output_index)
    n_classes = _infer_n_classes(model) if task == "classification" else None
    if task == "classification" and n_classes is not None and req_idx >= n_classes:
        raise ValueError(
            f"output_index={req_idx} is out of bounds for classifier with {n_classes} classes (valid: 0..{n_classes - 1})"
        )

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
        if task == "classification":
            probe_proba = np.asarray(model.predict_proba(background.iloc[:1].copy()))
            if probe_proba.ndim != 2 or req_idx >= probe_proba.shape[1]:
                raise ValueError(
                    f"output_index={req_idx} is out of bounds for predict_proba with shape {probe_proba.shape}"
                )
            predict = lambda x: model.predict_proba(x)[:, req_idx]
        else:
            predict = model.predict
        explainer = shap.Explainer(predict, background.copy(), **options)
    else:
        raise ValueError("Unknown explainer_kind")

    explanation = explainer(samples.copy(), **dict(call_parameters or {}))
    values = np.asarray(explanation.values, dtype=float)
    raw_base = np.asarray(explanation.base_values, dtype=float)

    raw_model_output = getattr(explainer, "model_output", None)
    if raw_model_output is None:
        raw_model_output = options.get("model_output")
    mo_norm = str(raw_model_output).strip().lower() if raw_model_output is not None else ""
    if mo_norm == "probability":
        inferred_scale = "probability"
    elif mo_norm in ("log_loss", "logloss"):
        inferred_scale = "log_loss"
    else:
        inferred_scale = "log_odds_or_margin"

    if values.ndim == 3:
        n_outputs = int(values.shape[2])
        if req_idx >= n_outputs:
            raise ValueError(
                f"output_index={req_idx} is out of bounds for 3D SHAP output with {n_outputs} outputs"
            )
        values = values[:, :, req_idx]
        if raw_base.ndim == 2 and raw_base.shape[1] == n_outputs:
            base_values = raw_base[:, req_idx]
        elif raw_base.ndim == 1 and raw_base.shape[0] == n_outputs:
            base_values = np.full(len(samples), float(raw_base[req_idx]), dtype=float)
        else:
            base_values = np.broadcast_to(raw_base, (len(samples),)).astype(float, copy=True)
        effective_output_index = req_idx
        shap_output_mode = "multi_output_indexed"
        output_scale = inferred_scale if raw_model_output is not None else "raw_or_probability_per_explainer"
    elif values.ndim == 2:
        if raw_base.ndim == 0:
            base_values = np.full(len(samples), float(raw_base), dtype=float)
        else:
            base_values = np.broadcast_to(raw_base, (len(samples),)).astype(float, copy=True)
        if task == "classification":
            if explainer_kind == "model_agnostic":
                effective_output_index = req_idx
                shap_output_mode = "predict_proba_indexed"
                output_scale = "probability"
            else:
                # Single-output 2D binary classification SHAP (e.g. LogisticRegression LinearExplainer
                # or binary TreeExplainer in raw/probability mode) explains positive class (class 1).
                if n_classes is not None and n_classes != 2:
                    raise ValueError(
                        f"Expected 3D SHAP output for {n_classes}-class classifier, got 2D array {values.shape}"
                    )
                if req_idx not in (0, 1):
                    raise ValueError(
                        f"output_index={req_idx} is out of bounds for binary single-output classifier (valid: 0 or 1)"
                    )
                output_scale = inferred_scale
                if req_idx == 1:
                    effective_output_index = 1
                    shap_output_mode = "binary_single_output_positive_class"
                else:
                    # Antisymmetry for binary margin (logit(P0)=-logit(P1)) and probability (P0=1-P1)
                    values = -values
                    if output_scale == "probability":
                        base_values = 1.0 - base_values
                    else:
                        base_values = -base_values
                    effective_output_index = 0
                    shap_output_mode = "binary_single_output_negated_for_class_0"
        else:
            effective_output_index = 0
            shap_output_mode = "single_output_regression"
            output_scale = "model_output"
    else:
        raise ValueError(f"Unexpected SHAP array rank {values.ndim} with shape {values.shape}")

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
        output_index=effective_output_index,
        requested_output_index=req_idx,
        effective_output_index=effective_output_index,
        shap_output_mode=shap_output_mode,
        output_scale=output_scale,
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
        output_index=effective_output_index,
        requested_output_index=req_idx,
        effective_output_index=effective_output_index,
        shap_output_mode=shap_output_mode,
        output_scale=output_scale,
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
    return dict(
        values=values,
        base_values=base_values,
        summary=summary,
        samples=long_df,
        diagnostics=diagnostics,
        params_used=params_used,
    )
