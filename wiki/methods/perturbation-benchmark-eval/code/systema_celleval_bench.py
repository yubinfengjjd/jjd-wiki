"""Systema + cell-eval-aligned + scPerturBench perturbation benchmark with mandatory simple baselines.

Evaluates single-cell / pseudobulk perturbation prediction models under BOTH:
  1. Classical control-centered reference frame (`ctrl_mean`: delta = x_p - mu_ctrl)
  2. Systema (Nature Biotechnology 2025) systematic-bias-corrected reference frame
     (`systema_pert_mean`: delta_sys = x_p - mu_pert_centroid, removing non-specific shared shift)

Mandatory simple baselines (`ctrl_mean`, leave-one-out `pert_mean` / `dataset_mean`, `linear_additive`)
are ALWAYS computed on the exact same observed split so no complex model can claim success
without demonstrably beating trivial predictors.

Six benchmark metric families (`cell-eval`-aligned PDS/DE-F1 reimplementation + `scPerturBench` metrics):
  - Mean shift correlation: `pearson_delta_ctrl`, `pearson_delta_systema`,
    `pearson_delta_ctrl_top20_de`, `pearson_delta_systema_top20_de`
  - Error magnitude: `mse_all`, `mse_top20_de`
  - Direction concordance: `direction_acc_top20`
  - Distribution fidelity: `edistance` (Energy distance), `mmd_rbf` (multi-bandwidth RBF MMD)
  - Perturbation discrimination: `pds_discrimination` (cell-eval-aligned PDS rank score)
  - Differential expression recovery: `de_f1_overlap` (top-K DE F1 against ground-truth DE genes)
"""
from __future__ import annotations

import importlib.metadata
import json
import os
import sys
from pathlib import Path
from typing import Any, Mapping, Sequence

import numpy as np
import pandas as pd
from scipy.spatial.distance import cdist
from scipy.stats import pearsonr, ttest_ind


BOUNDARY_NOTE = (
    "Benchmark scores depend on split_regime, normalization scale, and reference_frame. "
    "High pearson_delta_ctrl alone can be inflated by shared non-specific perturbation shifts; "
    "claims of model superiority require positive gains under Systema (systema_pert_mean) "
    "and over mandatory ctrl_mean, pert_mean, and linear_additive baselines."
)

SCORE_COLUMNS = (
    "model_name",
    "model_category",
    "dataset_id",
    "split_regime",
    "perturbation",
    "metric_name",
    "reference_frame",
    "metric_value",
    "baseline_delta",
    "higher_is_better",
    "n_genes_eval",
)

METRIC_SPECS: dict[str, tuple[str, bool]] = {
    "pearson_delta_ctrl": ("ctrl_mean", True),
    "pearson_delta_ctrl_top20_de": ("ctrl_mean", True),
    "pearson_delta_systema": ("systema_pert_mean", True),
    "pearson_delta_systema_top20_de": ("systema_pert_mean", True),
    "mse_all": ("raw_expression", False),
    "mse_top20_de": ("raw_expression", False),
    "direction_acc_top20": ("ctrl_mean", True),
    "edistance": ("distribution", False),
    "mmd_rbf": ("distribution", False),
    "pds_discrimination": ("systema_pert_mean", True),
    "de_f1_overlap": ("ctrl_mean", True),
}


def _pkg_version(pkg: str) -> str | None:
    try:
        return importlib.metadata.version(pkg)
    except importlib.metadata.PackageNotFoundError:
        return None


def _write_json(payload: dict[str, Any], path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def _read_table(obj: pd.DataFrame | str | Path, label: str) -> pd.DataFrame:
    if isinstance(obj, pd.DataFrame):
        df = obj.copy()
    elif isinstance(obj, (str, Path)):
        p = Path(obj)
        if not p.is_file():
            raise FileNotFoundError(f"{label} file not found: {p.name}")
        sep = "\t" if p.suffix.lower() in {".tsv", ".txt"} else ","
        df = pd.read_csv(p, sep=sep)
    else:
        raise TypeError(f"{label} must be a pandas DataFrame or CSV/TSV path")
    if df.empty:
        raise ValueError(f"{label} is empty")
    return df


def _validate_cell_matrix(
    df: pd.DataFrame,
    *,
    pert_col: str,
    cell_id_col: str | None,
    label: str,
) -> tuple[pd.DataFrame, list[str]]:
    if pert_col not in df.columns:
        raise ValueError(f"{label} missing required perturbation column '{pert_col}'")
    if df.columns.has_duplicates:
        raise ValueError(f"{label} contains duplicate column names")
    out = df.copy()
    if cell_id_col is not None and cell_id_col in out.columns:
        cids = out[cell_id_col].astype(str)
        if cids.duplicated().any():
            raise ValueError(f"{label} contains duplicate cell identifiers in '{cell_id_col}'")
    meta_cols = {pert_col}
    if cell_id_col is not None and cell_id_col in out.columns:
        meta_cols.add(cell_id_col)
    gene_cols = [c for c in out.columns if c not in meta_cols]
    if not gene_cols:
        raise ValueError(f"{label} has no numeric gene expression columns")
    try:
        num = out[gene_cols].apply(pd.to_numeric, errors="raise")
    except Exception as exc:
        raise ValueError(f"{label} gene columns must be strictly numeric") from exc
    if not np.isfinite(num.to_numpy(dtype=np.float64)).all():
        raise ValueError(f"{label} contains NaN or Inf expression values")
    out[gene_cols] = num.astype(np.float64)
    out[pert_col] = out[pert_col].astype(str)
    return out, sorted(gene_cols)


def _safe_pearson(a: np.ndarray, b: np.ndarray) -> float:
    a = np.asarray(a, dtype=np.float64)
    b = np.asarray(b, dtype=np.float64)
    if (
        a.size < 2
        or np.allclose(a, a[0], atol=1e-12, rtol=1e-12)
        or np.allclose(b, b[0], atol=1e-12, rtol=1e-12)
    ):
        return 0.0
    r, _ = pearsonr(a, b)
    if not np.isfinite(r):
        return 0.0
    return float(np.clip(r, -1.0, 1.0))


def _energy_distance(x: np.ndarray, y: np.ndarray) -> float:
    """Exact empirical energy distance E(X, Y) >= 0 (Székely & Rizzo / scPerturBench)."""
    x = np.asarray(x, dtype=np.float64)
    y = np.asarray(y, dtype=np.float64)
    d_xy = cdist(x, y, metric="euclidean").mean()
    d_xx = cdist(x, x, metric="euclidean").mean()
    d_yy = cdist(y, y, metric="euclidean").mean()
    val = 2.0 * d_xy - d_xx - d_yy
    return float(max(0.0, val))


def _mmd_rbf(x: np.ndarray, y: np.ndarray, gammas: Sequence[float]) -> float:
    """Multi-bandwidth RBF Maximum Mean Discrepancy (non-negative V-statistic)."""
    x = np.asarray(x, dtype=np.float64)
    y = np.asarray(y, dtype=np.float64)
    d_xx = cdist(x, x, metric="sqeuclidean")
    d_yy = cdist(y, y, metric="sqeuclidean")
    d_xy = cdist(x, y, metric="sqeuclidean")
    n_feat = max(1, x.shape[1])
    total = 0.0
    for g in gammas:
        scale = float(g) / float(n_feat)
        k_xx = np.exp(-scale * d_xx).mean()
        k_yy = np.exp(-scale * d_yy).mean()
        k_xy = np.exp(-scale * d_xy).mean()
        total += max(0.0, float(k_xx + k_yy - 2.0 * k_xy))
    return float(total / max(1, len(gammas)))


def _top_de_indices(obs_p: np.ndarray, obs_ctrl: np.ndarray, k: int) -> np.ndarray:
    """Lock ground-truth top-K DE gene indices strictly from observed cells (no prediction leakage)."""
    n_genes = obs_p.shape[1]
    k_eff = min(int(k), n_genes)
    if obs_p.shape[0] >= 2 and obs_ctrl.shape[0] >= 2:
        tstat, pval = ttest_ind(obs_p, obs_ctrl, axis=0, equal_var=False)
        abs_diff = np.abs(obs_p.mean(axis=0) - obs_ctrl.mean(axis=0))
        pval_clean = np.where(np.isfinite(pval), pval, 1.0)
        abs_t = np.where(np.isfinite(tstat), np.abs(tstat), 0.0)
        # Deterministic tie-breaking by (pval asc, -|t| asc, -|diff| asc, gene index asc)
        order = np.lexsort((np.arange(n_genes), -abs_diff, -abs_t, pval_clean))
    else:
        abs_diff = np.abs(obs_p.mean(axis=0) - obs_ctrl.mean(axis=0))
        order = np.lexsort((np.arange(n_genes), -abs_diff))
    return order[:k_eff]


def _pds_scores(
    pred_deltas: dict[str, np.ndarray],
    obs_deltas: dict[str, np.ndarray],
    perts: list[str],
) -> dict[str, float]:
    """Perturbation Discrimination Score (cell-eval PDS) in Systema-centered space."""
    n = len(perts)
    if n < 2:
        return {p: 1.0 for p in perts}
    obs_mat = np.vstack([obs_deltas[p] for p in perts])
    out: dict[str, float] = {}
    for idx, p in enumerate(perts):
        dists = np.sum(np.abs(obs_mat - pred_deltas[p][None, :]), axis=1)
        true_d = dists[idx]
        # Rank = number of OTHER perturbations strictly closer + 0.5 * ties (deterministic mid-rank)
        other_mask = np.ones(n, dtype=bool)
        other_mask[idx] = False
        other_d = dists[other_mask]
        better = float(np.sum(other_d < true_d - 1e-12))
        ties = float(np.sum(np.abs(other_d - true_d) <= 1e-12))
        rank = better + 0.5 * ties
        out[p] = float(np.clip(1.0 - rank / float(n - 1), 0.0, 1.0))
    return out


def _build_linear_additive_baseline(
    obs_means: dict[str, np.ndarray],
    ctrl_mean: np.ndarray,
    perts: list[str],
    ridge_alpha: float = 1.0,
) -> dict[str, np.ndarray]:
    """Deterministic closed-form leave-one-perturbation-out ridge/additive baseline.

    For double perturbations formatted as `A+B` whose single perturbations `A` and `B`
    exist in observed profiles, predicts exact additive `ctrl + (mu_A - ctrl) + (mu_B - ctrl)`.
    Otherwise shrinks leave-one-out perturbation mean toward `ctrl_mean` via closed-form L2 ridge.
    """
    preds: dict[str, np.ndarray] = {}
    all_set = set(perts)
    for p in perts:
        parts = [tok.strip() for tok in p.split("+") if tok.strip() and tok.strip().lower() != "ctrl"]
        if len(parts) == 2:
            a, b = parts
            a_key = a if a in all_set else (f"{a}+ctrl" if f"{a}+ctrl" in all_set else None)
            b_key = b if b in all_set else (f"{b}+ctrl" if f"{b}+ctrl" in all_set else None)
            if a_key is not None and b_key is not None and a_key != p and b_key != p:
                preds[p] = ctrl_mean + (obs_means[a_key] - ctrl_mean) + (obs_means[b_key] - ctrl_mean)
                continue
        others = [obs_means[q] for q in perts if q != p]
        if not others:
            preds[p] = ctrl_mean.copy()
        else:
            loo_mean = np.mean(np.vstack(others), axis=0)
            shrink = float(len(others)) / (float(len(others)) + float(ridge_alpha))
            preds[p] = ctrl_mean + shrink * (loo_mean - ctrl_mean)
    return preds


def run_perturbation_benchmark_eval(
    observed: pd.DataFrame | str | Path,
    model_predictions: Mapping[str, pd.DataFrame | str | Path],
    out_dir: str | Path,
    *,
    pert_col: str = "perturbation",
    ctrl_label: str = "ctrl",
    cell_id_col: str | None = "cell_id",
    dataset_id: str = "perturb_eval_dataset",
    split_regime: str = "seen_cell_unseen_pert",
    model_categories: Mapping[str, str] | None = None,
    top_k_de: int = 20,
    include_baselines: bool = True,
    mmd_gammas: Sequence[float] = (0.01, 0.1, 1.0, 10.0),
    ridge_alpha: float = 1.0,
    seed: int = 42,
) -> dict[str, Any]:
    """Run Systema + cell-eval + scPerturBench evaluation with mandatory simple baselines."""
    if not isinstance(model_predictions, Mapping) or not model_predictions:
        raise ValueError("model_predictions must be a non-empty mapping of {model_name: df_or_path}")
    if int(top_k_de) < 1:
        raise ValueError("top_k_de must be >= 1")
    if float(ridge_alpha) < 0.0:
        raise ValueError("ridge_alpha must be >= 0")
    if int(seed) < 0:
        raise ValueError("seed must be >= 0")

    obs_raw = _read_table(observed, "observed")
    obs_df, obs_genes = _validate_cell_matrix(obs_raw, pert_col=pert_col, cell_id_col=cell_id_col, label="observed")

    obs_pert_set = set(obs_df[pert_col].unique())
    if ctrl_label not in obs_pert_set:
        raise ValueError(f"observed missing control label '{ctrl_label}' in column '{pert_col}'")

    eval_perts = sorted(p for p in obs_pert_set if p != ctrl_label)
    if not eval_perts:
        raise ValueError("observed contains only control cells and zero perturbations")

    # Validate every model prediction table and intersect genes strictly (reject zero overlap)
    parsed_models: dict[str, pd.DataFrame] = {}
    shared_genes = set(obs_genes)
    for m_name, m_obj in sorted(model_predictions.items()):
        if not isinstance(m_name, str) or not m_name.strip():
            raise ValueError("model_name keys must be non-empty strings")
        if m_name in {"ctrl_mean", "pert_mean", "linear_additive"}:
            raise ValueError(f"model_name '{m_name}' collides with reserved mandatory baseline name")
        m_df, m_genes = _validate_cell_matrix(
            _read_table(m_obj, f"model[{m_name}]"),
            pert_col=pert_col,
            cell_id_col=cell_id_col,
            label=f"model[{m_name}]",
        )
        m_perts = set(m_df[pert_col].unique())
        missing_perts = sorted(set(eval_perts) - m_perts)
        if missing_perts:
            raise ValueError(f"model '{m_name}' missing required observed perturbations: {missing_perts[:5]}")
        shared_genes &= set(m_genes)
        parsed_models[m_name] = m_df

    common_genes = sorted(shared_genes)
    if not common_genes:
        raise ValueError("Zero overlapping genes between observed and model predictions")

    n_genes_all = len(common_genes)
    k_eff = min(int(top_k_de), n_genes_all)

    # Observed groups (canonical gene order guarantees column-shuffle invariance)
    obs_ctrl_mat = obs_df.loc[obs_df[pert_col] == ctrl_label, common_genes].to_numpy(dtype=np.float64)
    ctrl_mean = obs_ctrl_mat.mean(axis=0)

    obs_mats: dict[str, np.ndarray] = {}
    obs_means: dict[str, np.ndarray] = {}
    obs_delta_ctrl: dict[str, np.ndarray] = {}
    top_de_map: dict[str, np.ndarray] = {}
    for p in eval_perts:
        mat_p = obs_df.loc[obs_df[pert_col] == p, common_genes].to_numpy(dtype=np.float64)
        obs_mats[p] = mat_p
        obs_means[p] = mat_p.mean(axis=0)
        obs_delta_ctrl[p] = obs_means[p] - ctrl_mean
        top_de_map[p] = _top_de_indices(mat_p, obs_ctrl_mat, k_eff)

    # Systema (Nat Biotechnol 2025) perturbation centroid removes shared non-specific perturbation shift:
    # delta_sys(p) = mu_p - mu_pert_centroid (global mean across all evaluated perturbations).
    # For MSE/E-distance baselines, pert_mean uses leave-one-perturbation-out to prevent peeking at p.
    pert_centroid = np.mean(np.vstack([obs_means[q] for q in eval_perts]), axis=0)
    loo_pert_ref: dict[str, np.ndarray] = {}
    obs_delta_sys: dict[str, np.ndarray] = {}
    for p in eval_perts:
        others = [obs_means[q] for q in eval_perts if q != p]
        loo_pert_ref[p] = np.mean(np.vstack(others), axis=0) if others else ctrl_mean.copy()
        obs_delta_sys[p] = obs_means[p] - pert_centroid

    # Assemble candidate models + mandatory baselines
    all_model_mats: dict[str, dict[str, np.ndarray]] = {}
    all_categories: dict[str, str] = {}
    cat_in = dict(model_categories or {})

    if include_baselines:
        all_categories["ctrl_mean"] = "baseline_null"
        all_categories["pert_mean"] = "baseline_null"
        all_categories["linear_additive"] = "baseline_linear"
        lin_preds = _build_linear_additive_baseline(obs_means, ctrl_mean, eval_perts, ridge_alpha=float(ridge_alpha))
        all_model_mats["ctrl_mean"] = {p: np.repeat(ctrl_mean[None, :], obs_mats[p].shape[0], axis=0) for p in eval_perts}
        all_model_mats["pert_mean"] = {p: np.repeat(loo_pert_ref[p][None, :], obs_mats[p].shape[0], axis=0) for p in eval_perts}
        all_model_mats["linear_additive"] = {p: np.repeat(lin_preds[p][None, :], obs_mats[p].shape[0], axis=0) for p in eval_perts}

    for m_name, m_df in parsed_models.items():
        all_categories[m_name] = str(cat_in.get(m_name, "gnn_perturbation"))
        all_model_mats[m_name] = {
            p: m_df.loc[m_df[pert_col] == p, common_genes].to_numpy(dtype=np.float64)
            for p in eval_perts
        }

    # Evaluate every model across all perturbations and compute macro means
    raw_metrics: dict[tuple[str, str, str], float] = {}
    n_genes_used: dict[str, int] = {}
    for m_name in sorted(all_model_mats.keys()):
        p_means = {p: all_model_mats[m_name][p].mean(axis=0) for p in eval_perts}
        p_delta_ctrl = {p: p_means[p] - ctrl_mean for p in eval_perts}
        p_delta_sys = {p: p_means[p] - pert_centroid for p in eval_perts}
        pds_map = _pds_scores(p_delta_sys, obs_delta_sys, eval_perts)

        for p in eval_perts:
            de_idx = top_de_map[p]
            obs_dc = obs_delta_ctrl[p]
            pred_dc = p_delta_ctrl[p]
            obs_ds = obs_delta_sys[p]
            pred_ds = p_delta_sys[p]

            # Predicted top-K DE genes by |pred_delta_ctrl|; zero-change null predictors call zero DE genes
            if np.max(np.abs(pred_dc)) <= 1e-12:
                de_f1 = 0.0
            else:
                pred_top_idx = np.lexsort((np.arange(n_genes_all), -np.abs(pred_dc)))[:k_eff]
                inter = len(set(de_idx.tolist()) & set(pred_top_idx.tolist()))
                de_f1 = float(2.0 * inter / max(1, len(de_idx) + len(pred_top_idx)))

            pred_sign = np.where(np.abs(pred_dc[de_idx]) <= 1e-12, 0.0, np.sign(pred_dc[de_idx]))
            obs_sign = np.where(np.abs(obs_dc[de_idx]) <= 1e-12, 0.0, np.sign(obs_dc[de_idx]))
            sign_match = float(np.mean(pred_sign == obs_sign))

            per_p_vals = {
                "pearson_delta_ctrl": (_safe_pearson(pred_dc, obs_dc), n_genes_all),
                "pearson_delta_ctrl_top20_de": (_safe_pearson(pred_dc[de_idx], obs_dc[de_idx]), k_eff),
                "pearson_delta_systema": (_safe_pearson(pred_ds, obs_ds), n_genes_all),
                "pearson_delta_systema_top20_de": (_safe_pearson(pred_ds[de_idx], obs_ds[de_idx]), k_eff),
                "mse_all": (float(np.mean((p_means[p] - obs_means[p]) ** 2)), n_genes_all),
                "mse_top20_de": (float(np.mean((p_means[p][de_idx] - obs_means[p][de_idx]) ** 2)), k_eff),
                "direction_acc_top20": (sign_match, k_eff),
                "edistance": (_energy_distance(all_model_mats[m_name][p], obs_mats[p]), n_genes_all),
                "mmd_rbf": (_mmd_rbf(all_model_mats[m_name][p], obs_mats[p], mmd_gammas), n_genes_all),
                "pds_discrimination": (pds_map[p], n_genes_all),
                "de_f1_overlap": (de_f1, k_eff),
            }
            for metric_name, (val, ng) in per_p_vals.items():
                raw_metrics[(m_name, p, metric_name)] = val
                n_genes_used[metric_name] = ng

        # Macro average across perturbations
        for metric_name in METRIC_SPECS:
            vals = [raw_metrics[(m_name, p, metric_name)] for p in eval_perts]
            raw_metrics[(m_name, "ALL_MACRO_MEAN", metric_name)] = float(np.mean(vals))

    # Compute baseline_delta against strongest simple baseline per (perturbation, metric_name)
    baseline_names = [b for b in ("ctrl_mean", "pert_mean", "linear_additive") if b in all_model_mats]
    rows: list[dict[str, Any]] = []
    pert_list_with_macro = eval_perts + ["ALL_MACRO_MEAN"]
    for m_name in sorted(all_model_mats.keys()):
        cat = all_categories[m_name]
        for p in pert_list_with_macro:
            for metric_name in sorted(METRIC_SPECS.keys()):
                ref_frame, higher = METRIC_SPECS[metric_name]
                val = raw_metrics[(m_name, p, metric_name)]
                if baseline_names:
                    b_vals = [raw_metrics[(b, p, metric_name)] for b in baseline_names]
                    best_b = max(b_vals) if higher else min(b_vals)
                    b_delta = (val - best_b) if higher else (best_b - val)
                else:
                    b_delta = float("nan")
                rows.append(
                    {
                        "model_name": m_name,
                        "model_category": cat,
                        "dataset_id": str(dataset_id),
                        "split_regime": str(split_regime),
                        "perturbation": p,
                        "metric_name": metric_name,
                        "reference_frame": ref_frame,
                        "metric_value": float(val),
                        "baseline_delta": float(b_delta),
                        "higher_is_better": "true" if higher else "false",
                        "n_genes_eval": int(n_genes_used[metric_name]),
                    }
                )

    scores_df = pd.DataFrame(rows, columns=SCORE_COLUMNS)
    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    scores_tsv = out_path / "perturbation_benchmark_scores.tsv"
    scores_csv = out_path / "perturbation_benchmark_scores.csv"
    scores_df.to_csv(scores_tsv, sep="\t", index=False, float_format="%.12g", lineterminator="\n")
    scores_df.to_csv(scores_csv, sep=",", index=False, float_format="%.12g", lineterminator="\n")

    macro_summary = (
        scores_df.loc[scores_df["perturbation"] == "ALL_MACRO_MEAN"]
        .pivot(index="model_name", columns="metric_name", values="metric_value")
        .reset_index()
    )

    params: dict[str, Any] = {
        "estimator": "Systema perturbation-centroid systematic-bias-corrected reference frame + cell-eval-aligned PDS/DE-F1 reimplementation + scPerturBench E-distance/RBF-MMD + mandatory ctrl_mean, leave-one-out pert_mean, and linear_additive baselines",
        "estimator_scope": "Post-hoc quantitative benchmarking of perturbation expression prediction models against mandatory simple baselines; does not validate biological causality outside the evaluated split_regime",
        "dataset_id": str(dataset_id),
        "split_regime": str(split_regime),
        "ctrl_label": str(ctrl_label),
        "top_k_de_requested": int(top_k_de),
        "top_k_de_effective": int(k_eff),
        "include_baselines": bool(include_baselines),
        "mmd_gammas": [float(g) for g in mmd_gammas],
        "ridge_alpha": float(ridge_alpha),
        "seed": int(seed),
        "n_genes_observed_input": int(len(obs_genes)),
        "n_genes_effective": int(n_genes_all),
        "n_cells_observed_input": int(len(obs_df)),
        "n_ctrl_cells_effective": int(obs_ctrl_mat.shape[0]),
        "n_perturbations_input": int(len(eval_perts)),
        "n_perturbations_effective": int(len(eval_perts)),
        "n_models_evaluated": int(len(all_model_mats)),
        "evaluated_models": sorted(all_model_mats.keys()),
        "python_version": sys.version.splitlines()[0],
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "scipy_version": _pkg_version("scipy") or "unknown",
        "cell_eval_version": _pkg_version("cell-eval") or "not_installed",
        "boundary_note": BOUNDARY_NOTE,
    }
    params_path = out_path / "params_used.json"
    _write_json(params, params_path)

    return {
        "scores": scores_df,
        "macro_summary": macro_summary,
        "scores_tsv": scores_tsv,
        "scores_csv": scores_csv,
        "params_used_path": params_path,
        "params": params,
    }


__all__ = [
    "run_perturbation_benchmark_eval",
    "SCORE_COLUMNS",
    "METRIC_SPECS",
    "BOUNDARY_NOTE",
]
