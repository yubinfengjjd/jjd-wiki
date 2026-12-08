"""Optimal transport flow matching perturbation prediction via native CellFlow (JAX CUDA + OTT-JAX).

Fits a training-only PCA representation (zero test-set leakage), trains native Theis Lab
`cellflow.model.CellFlow(solver="otfm")` on JAX CUDA, predicts perturbed cell distributions for
queried / unseen perturbation embeddings, and reconstructs gene-space profiles via inverse PCA.
Outputs standard `perturbation-response-profile-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import math
import sys
from pathlib import Path
from typing import Any, Mapping, Sequence

import anndata as ad
import jax
import numpy as np
import ott
import pandas as pd
import scipy.sparse as sp
from cellflow.model import CellFlow
from sklearn.decomposition import PCA


BOUNDARY_NOTE = (
    "CellFlow learns conditional continuous normalizing flows via Optimal Transport Flow Matching "
    "(OTFM / OTT-JAX) over single-cell PCA representations and maps control distributions to "
    "unseen perturbation distributions; PCA is strictly fit on training cells only to prevent "
    "data leakage. Predictions must be benchmarked under Systema (perturbation-benchmark-eval)."
)

OUTPUT_COLUMNS = (
    "perturbation",
    "perturbation_type",
    "gene",
    "pred_mean",
    "ctrl_mean",
    "delta_pred",
    "obs_mean",
    "delta_obs",
    "pred_std",
    "gi_synergy_score",
    "cell_type",
    "method_id",
)


def _pkg_version(name: str) -> str:
    try:
        return importlib.metadata.version(name)
    except importlib.metadata.PackageNotFoundError:
        return "unknown"


def _write_json(payload: dict[str, Any], path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def _load_cf_adata(
    adata_input: ad.AnnData | str | Path,
    *,
    condition_col: str,
    cell_type_col: str,
    default_cell_type: str,
) -> ad.AnnData:
    if isinstance(adata_input, ad.AnnData):
        adata = adata_input.copy()
    elif isinstance(adata_input, (str, Path)):
        p = Path(adata_input)
        if not p.is_file():
            raise FileNotFoundError(f"adata_input file not found: {p.name}")
        if p.suffix.lower() != ".h5ad":
            raise ValueError("CellFlow adata_input path must be a .h5ad file")
        adata = ad.read_h5ad(p)
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad path")

    if adata.n_obs < 12 or adata.n_vars < 4:
        raise ValueError("adata_input must have at least 12 cells and 4 genes")
    if adata.obs_names.has_duplicates:
        raise ValueError("adata_input contains duplicate cell identifiers")
    if adata.var_names.has_duplicates:
        raise ValueError("adata_input contains duplicate gene identifiers")
    if condition_col not in adata.obs.columns:
        raise ValueError(f"adata.obs missing required condition_col '{condition_col}'")
    if cell_type_col not in adata.obs.columns:
        adata.obs[cell_type_col] = str(default_cell_type)

    X = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    X = np.asarray(X, dtype=np.float32)
    if not np.isfinite(X).all():
        raise ValueError("Expression matrix contains NaN or Inf values")
    if float(X.min()) < 0.0:
        raise ValueError("Expression matrix must be non-negative")

    obs_order = np.argsort(adata.obs_names.astype(str).to_numpy(), kind="mergesort")
    var_order = np.argsort(adata.var_names.astype(str).to_numpy(), kind="mergesort")
    adata = adata[obs_order, var_order].copy()
    X_ord = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    adata.X = np.asarray(X_ord, dtype=np.float32)
    return adata


def run_cellflow_otfm_jax_perturbation(
    adata_input: ad.AnnData | str | Path,
    pert_embeddings: Mapping[str, Sequence[float]],
    query_perturbations: Sequence[str],
    out_dir: str | Path,
    *,
    condition_col: str = "condition",
    cell_type_col: str = "cell_type",
    control_key: str = "ctrl",
    default_cell_type: str = "K562",
    custom_split: Mapping[str, Sequence[str]] | None = None,
    solver: str = "otfm",
    n_pcs: int = 50,
    condition_embedding_dim: int = 64,
    hidden_dims: Sequence[int] = (256, 256),
    decoder_dims: Sequence[int] = (256, 256),
    pool_dims: Sequence[int] = (128, 128),
    num_iterations: int = 2000,
    batch_size: int = 256,
    perturbation_type: str = "drug",
    seed: int = 42,
    method_id: str = "cellflow-otfm-jax-perturbation",
) -> dict[str, Any]:
    """Train native CellFlow (JAX/OTT-JAX OTFM) and predict queried perturbation profiles.

    Production defaults: solver='otfm', n_pcs=50, condition_embedding_dim=64,
    hidden_dims=(256, 256), decoder_dims=(256, 256), num_iterations=2000, batch_size=256, seed=42.
    """
    if num_iterations < 1 or batch_size < 2 or n_pcs < 2:
        raise ValueError("num_iterations >= 1, batch_size >= 2, and n_pcs >= 2 required")
    if not query_perturbations:
        raise ValueError("query_perturbations cannot be empty")
    if len(set(query_perturbations)) != len(query_perturbations):
        raise ValueError("query_perturbations contains duplicate entries")

    adata = _load_cf_adata(
        adata_input,
        condition_col=condition_col,
        cell_type_col=cell_type_col,
        default_cell_type=default_cell_type,
    )
    n_cells_input = int(adata.n_obs)
    n_genes_input = int(adata.n_vars)
    genes = adata.var_names.astype(str).tolist()
    cond_s = adata.obs[condition_col].astype(str)

    ctrl_mask = cond_s == str(control_key)
    if not bool(ctrl_mask.any()):
        raise ValueError(f"Zero control cells found with {condition_col} == '{control_key}'")

    if not pert_embeddings:
        raise ValueError("pert_embeddings cannot be empty")
    emb_map: dict[str, np.ndarray] = {}
    emb_dim: int | None = None
    for k in sorted(pert_embeddings.keys()):
        v = np.asarray(pert_embeddings[k], dtype=np.float32).ravel()
        if v.size == 0 or not np.isfinite(v).all():
            raise ValueError(f"Invalid perturbation embedding for '{k}'")
        if emb_dim is None:
            emb_dim = int(v.size)
        elif int(v.size) != emb_dim:
            raise ValueError(f"Inconsistent embedding dimension for '{k}'")
        emb_map[str(k)] = v
    assert emb_dim is not None

    for q in query_perturbations:
        if str(q) not in emb_map:
            raise ValueError(f"Query perturbation '{q}' missing from pert_embeddings")

    if custom_split is not None:
        tr_set = set(map(str, custom_split.get("train", [])))
        va_set = set(map(str, custom_split.get("val", [])))
        te_set = set(map(str, custom_split.get("test", [])))
        for a, b in ((tr_set, va_set), (tr_set, te_set), (va_set, te_set)):
            ov = (a & b) - {str(control_key)}
            if ov:
                raise ValueError(f"Cross-arm perturbation leakage detected in custom_split: {sorted(ov)}")
        train_mask = cond_s.isin(tr_set)
    else:
        q_set = set(map(str, query_perturbations))
        train_mask = ~cond_s.isin(q_set)

    train_adata = adata[train_mask].copy()
    if train_adata.n_obs < 8:
        raise ValueError("Fewer than 8 training cells matched after split filtering (refusing silent fallback)")
    tr_conds = train_adata.obs[condition_col].astype(str)
    if not bool((tr_conds == str(control_key)).any()) or not bool((tr_conds != str(control_key)).any()):
        raise ValueError("Training set must include both control and perturbed cells")
    missing_tr = sorted({c for c in tr_conds.tolist() if c not in emb_map})
    if missing_tr:
        raise ValueError(f"Training conditions missing from pert_embeddings: {missing_tr}")

    # Strictly fit PCA on training cells only (zero test leakage)
    n_pcs_eff = min(int(n_pcs), int(train_adata.n_obs) - 1, n_genes_input)
    if n_pcs_eff < 2:
        raise ValueError("Effective PCA components must be >= 2")
    pca = PCA(n_components=n_pcs_eff, svd_solver="full", random_state=int(seed))
    X_tr_pca = pca.fit_transform(np.asarray(train_adata.X, dtype=np.float64)).astype(np.float32)

    # Use non-colliding internal keys for CellFlow DataManager
    ctrl_flag_col = "__cf_is_ctrl__"
    pert_key_col = "__cf_pert__"
    train_adata.obsm["X_pca"] = X_tr_pca
    train_adata.obs[ctrl_flag_col] = (tr_conds == str(control_key)).to_numpy()
    train_adata.obs[pert_key_col] = tr_conds.to_numpy()
    train_adata.uns["__cf_pert_emb__"] = emb_map

    np.random.seed(seed)
    cf = CellFlow(train_adata, solver=str(solver))
    cf.prepare_data(
        sample_rep="X_pca",
        control_key=ctrl_flag_col,
        perturbation_covariates={pert_key_col: [pert_key_col]},
        perturbation_covariate_reps={pert_key_col: "__cf_pert_emb__"},
    )
    cf.prepare_model(
        condition_embedding_dim=int(condition_embedding_dim),
        hidden_dims=tuple(int(x) for x in hidden_dims),
        decoder_dims=tuple(int(x) for x in decoder_dims),
        layers_after_pool={"layer_type": "mlp", "dims": tuple(int(x) for x in pool_dims)},
        seed=int(seed),
    )
    bs_eff = min(int(batch_size), int(train_adata.n_obs))
    cf.train(num_iterations=int(num_iterations), batch_size=bs_eff)

    # Predict from unperturbed control cells
    ctrl_adata = adata[ctrl_mask].copy()
    ctrl_adata.obsm["X_pca"] = pca.transform(np.asarray(ctrl_adata.X, dtype=np.float64)).astype(np.float32)
    ctrl_adata.obs[ctrl_flag_col] = True
    ctrl_adata.obs[pert_key_col] = str(control_key)
    ctrl_adata.uns["__cf_pert_emb__"] = emb_map

    cov_df = pd.DataFrame(
        {
            pert_key_col: [str(q) for q in query_perturbations],
            ctrl_flag_col: [False] * len(query_perturbations),
        }
    )
    preds_pca = cf.predict(
        adata=ctrl_adata,
        sample_rep="X_pca",
        condition_id_key=pert_key_col,
        covariate_data=cov_df,
    )

    ctrl_mean = np.asarray(ctrl_adata.X, dtype=np.float64).mean(axis=0)
    ct_label = str(adata.obs[cell_type_col].astype(str).iloc[0])

    rows: list[dict[str, Any]] = []
    for q in query_perturbations:
        q_str = str(q)
        z_pred = np.asarray(preds_pca[q_str], dtype=np.float64)
        x_pred = pca.inverse_transform(z_pred)
        pred_mean = x_pred.mean(axis=0)
        pred_std = x_pred.std(axis=0, ddof=0)
        delta_pred = pred_mean - ctrl_mean

        obs_mask = cond_s == q_str
        if bool(obs_mask.any()):
            obs_mean = np.asarray(adata[obs_mask].X, dtype=np.float64).mean(axis=0)
            delta_obs = obs_mean - ctrl_mean
        else:
            obs_mean = np.full(n_genes_input, np.nan, dtype=np.float64)
            delta_obs = np.full(n_genes_input, np.nan, dtype=np.float64)

        for gi, gene in enumerate(genes):
            rows.append(
                {
                    "perturbation": q_str,
                    "perturbation_type": str(perturbation_type),
                    "gene": gene,
                    "pred_mean": float(pred_mean[gi]),
                    "ctrl_mean": float(ctrl_mean[gi]),
                    "delta_pred": float(delta_pred[gi]),
                    "obs_mean": float(obs_mean[gi]) if math.isfinite(obs_mean[gi]) else np.nan,
                    "delta_obs": float(delta_obs[gi]) if math.isfinite(delta_obs[gi]) else np.nan,
                    "pred_std": float(pred_std[gi]),
                    "gi_synergy_score": np.nan,
                    "cell_type": ct_label,
                    "method_id": str(method_id),
                }
            )

    df = pd.DataFrame(rows, columns=list(OUTPUT_COLUMNS))
    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    csv_path = out_path / "perturbation_response_profile.csv"
    tsv_path = out_path / "perturbation_response_profile.tsv"
    df.to_csv(csv_path, index=False, lineterminator="\n")
    df.to_csv(tsv_path, sep="\t", index=False, lineterminator="\n")

    jax_devs = [str(d) for d in jax.devices()]
    has_cuda = any("cuda" in d.lower() or "gpu" in d.lower() for d in jax_devs)
    params_used: dict[str, Any] = {
        "anndata_version": _pkg_version("anndata"),
        "batch_size_effective": int(bs_eff),
        "batch_size_requested": int(batch_size),
        "boundary_note": BOUNDARY_NOTE,
        "cell_type_col": str(cell_type_col),
        "cellflow_version": _pkg_version("cellflow-tools"),
        "condition_col": str(condition_col),
        "condition_embedding_dim": int(condition_embedding_dim),
        "control_key": str(control_key),
        "cuda_available": bool(has_cuda),
        "decoder_dims": [int(x) for x in decoder_dims],
        "device_used": jax_devs[0] if jax_devs else "cpu",
        "estimator": "cellflow_optimal_transport_flow_matching_jax",
        "estimator_scope": "distributional_ot_flow_matching_perturbation_prediction",
        "hidden_dims": [int(x) for x in hidden_dims],
        "jax_devices": jax_devs,
        "jax_version": jax.__version__,
        "method_id": str(method_id),
        "n_cells_ctrl": int(ctrl_mask.sum()),
        "n_cells_effective": int(train_adata.n_obs),
        "n_cells_input": n_cells_input,
        "n_genes_effective": n_genes_input,
        "n_genes_input": n_genes_input,
        "n_pcs_effective": int(n_pcs_eff),
        "n_pcs_requested": int(n_pcs),
        "n_queries_effective": len(query_perturbations),
        "n_queries_input": len(query_perturbations),
        "num_iterations": int(num_iterations),
        "ott_jax_version": getattr(ott, "__version__", _pkg_version("ott-jax")),
        "pert_embedding_dim": int(emb_dim),
        "perturbation_type": str(perturbation_type),
        "pool_dims": [int(x) for x in pool_dims],
        "python_version": sys.version.splitlines()[0],
        "seed": int(seed),
        "solver": str(solver),
    }
    _write_json(params_used, out_path / "params_used.json")
    return {"table": df, "params": params_used, "csv_path": csv_path, "tsv_path": tsv_path}
