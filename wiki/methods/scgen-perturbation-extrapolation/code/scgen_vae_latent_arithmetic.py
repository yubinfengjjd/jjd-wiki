"""Cross-cell-type perturbation prediction via native scGen (VAE latent vector arithmetic, PyTorch CUDA).

Trains native `scgen.SCGEN` strictly excluding held-out `(target_cell_type, stim_key)` cells
(zero test-set leakage), computes latent perturbation shift `delta = mean(z_stim) - mean(z_ctrl)`
on training cell types, and decodes shifted unperturbed target-cell-type latent vectors.
Outputs standard `perturbation-response-profile-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import math
import sys
from pathlib import Path
from typing import Any, Sequence

import anndata as ad
import numpy as np
import pandas as pd
import scgen
import scipy.sparse as sp
import scvi
import torch


BOUNDARY_NOTE = (
    "scGen extrapolates perturbation responses to an unseen cell type by applying a global VAE "
    "latent shift vector (z_stim - z_ctrl) learned from other cell types; it assumes approximate "
    "shared perturbation geometry across cell types and must be benchmarked against simple "
    "baselines under Systema (perturbation-benchmark-eval)."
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


def _load_scgen_adata(
    adata_input: ad.AnnData | str | Path,
    *,
    condition_col: str,
    cell_type_col: str,
) -> ad.AnnData:
    if isinstance(adata_input, ad.AnnData):
        adata = adata_input.copy()
    elif isinstance(adata_input, (str, Path)):
        p = Path(adata_input)
        if not p.is_file():
            raise FileNotFoundError(f"adata_input file not found: {p.name}")
        if p.suffix.lower() != ".h5ad":
            raise ValueError("scGen adata_input path must be a .h5ad file")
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
        raise ValueError(f"adata.obs missing required cell_type_col '{cell_type_col}'")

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


def run_scgen_vae_latent_arithmetic(
    adata_input: ad.AnnData | str | Path,
    ctrl_key: str,
    stim_key: str,
    target_cell_types: Sequence[str],
    out_dir: str | Path,
    *,
    condition_col: str = "condition",
    cell_type_col: str = "cell_type",
    perturbation_type: str = "cytokine",
    n_hidden: int = 800,
    n_latent: int = 100,
    n_layers: int = 2,
    dropout_rate: float = 0.2,
    max_epochs: int = 100,
    batch_size: int = 32,
    early_stopping: bool = True,
    early_stopping_patience: int = 25,
    seed: int = 42,
    accelerator: str | None = None,
    method_id: str = "scgen-vae-latent-arithmetic",
) -> dict[str, Any]:
    """Train native scGen VAE and extrapolate stim_key response to target_cell_types via latent vector arithmetic.

    Production defaults: n_hidden=800, n_latent=100, n_layers=2, dropout_rate=0.2,
    max_epochs=100, batch_size=32, early_stopping=True, early_stopping_patience=25, seed=42.
    """
    if max_epochs < 1 or batch_size < 2 or n_latent < 2 or n_hidden < 4:
        raise ValueError("max_epochs >= 1, batch_size >= 2, n_latent >= 2, n_hidden >= 4 required")
    if str(ctrl_key) == str(stim_key):
        raise ValueError("ctrl_key and stim_key must be distinct condition labels")
    if not target_cell_types:
        raise ValueError("target_cell_types cannot be empty")
    if len(set(target_cell_types)) != len(target_cell_types):
        raise ValueError("target_cell_types contains duplicate entries")

    adata = _load_scgen_adata(adata_input, condition_col=condition_col, cell_type_col=cell_type_col)
    n_cells_input = int(adata.n_obs)
    n_genes_input = int(adata.n_vars)
    genes = adata.var_names.astype(str).tolist()

    cond_s = adata.obs[condition_col].astype(str)
    ct_s = adata.obs[cell_type_col].astype(str)

    if not bool((cond_s == str(ctrl_key)).any()):
        raise ValueError(f"Zero cells matched ctrl_key '{ctrl_key}' in '{condition_col}'")
    if not bool((cond_s == str(stim_key)).any()):
        raise ValueError(f"Zero cells matched stim_key '{stim_key}' in '{condition_col}'")

    target_set = {str(ct) for ct in target_cell_types}
    for ct in target_cell_types:
        if not bool(((ct_s == str(ct)) & (cond_s == str(ctrl_key))).any()):
            raise ValueError(f"No control ({ctrl_key}) cells found for target cell_type '{ct}'")

    # Strictly hold out (target_cell_types, stim_key) from training (zero test leakage)
    holdout_mask = ct_s.isin(target_set) & (cond_s == str(stim_key))
    train_adata = adata[(~holdout_mask) & cond_s.isin({str(ctrl_key), str(stim_key)})].copy()

    # Verify training data still retains stimulated reference cells in non-target cell types
    tr_cond = train_adata.obs[condition_col].astype(str)
    if not bool((tr_cond == str(stim_key)).any()):
        raise ValueError("Zero training stimulated cells remain after holding out target_cell_types")
    if not bool((tr_cond == str(ctrl_key)).any()):
        raise ValueError("Zero training control cells remain after filtering")

    acc = accelerator or ("gpu" if torch.cuda.is_available() else "cpu")
    scvi.settings.seed = int(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)

    # Sort obs categories deterministically before setup_anndata
    train_adata.obs[condition_col] = pd.Categorical(
        train_adata.obs[condition_col].astype(str),
        categories=sorted(set(train_adata.obs[condition_col].astype(str).tolist())),
    )
    train_adata.obs[cell_type_col] = pd.Categorical(
        train_adata.obs[cell_type_col].astype(str),
        categories=sorted(set(train_adata.obs[cell_type_col].astype(str).tolist())),
    )

    scgen.SCGEN.setup_anndata(train_adata, batch_key=condition_col, labels_key=cell_type_col)
    model = scgen.SCGEN(
        train_adata,
        n_hidden=int(n_hidden),
        n_latent=int(n_latent),
        n_layers=int(n_layers),
        dropout_rate=float(dropout_rate),
    )
    bs_eff = min(int(batch_size), int(train_adata.n_obs))
    model.train(
        max_epochs=int(max_epochs),
        batch_size=bs_eff,
        early_stopping=bool(early_stopping),
        early_stopping_patience=int(early_stopping_patience),
        accelerator=acc,
        devices=1,
        enable_progress_bar=False,
    )

    rows: list[dict[str, Any]] = []
    delta_norms: dict[str, float] = {}
    for ct in target_cell_types:
        ct_str = str(ct)
        np.random.seed(seed)
        torch.manual_seed(seed)
        pred_adata, delta_vec = model.predict(
            ctrl_key=str(ctrl_key),
            stim_key=str(stim_key),
            celltype_to_predict=ct_str,
        )
        delta_norms[ct_str] = float(np.linalg.norm(delta_vec))
        pred_X = np.asarray(pred_adata.X, dtype=np.float64)
        pred_mean = pred_X.mean(axis=0)
        pred_std = pred_X.std(axis=0, ddof=0)

        ctrl_ct_X = np.asarray(adata[(ct_s == ct_str) & (cond_s == str(ctrl_key))].X, dtype=np.float64)
        ctrl_mean = ctrl_ct_X.mean(axis=0)
        delta_pred = pred_mean - ctrl_mean

        obs_mask = (ct_s == ct_str) & (cond_s == str(stim_key))
        if bool(obs_mask.any()):
            obs_mean = np.asarray(adata[obs_mask].X, dtype=np.float64).mean(axis=0)
            delta_obs = obs_mean - ctrl_mean
        else:
            obs_mean = np.full(n_genes_input, np.nan, dtype=np.float64)
            delta_obs = np.full(n_genes_input, np.nan, dtype=np.float64)

        for gi, gene in enumerate(genes):
            rows.append(
                {
                    "perturbation": str(stim_key),
                    "perturbation_type": str(perturbation_type),
                    "gene": gene,
                    "pred_mean": float(pred_mean[gi]),
                    "ctrl_mean": float(ctrl_mean[gi]),
                    "delta_pred": float(delta_pred[gi]),
                    "obs_mean": float(obs_mean[gi]) if math.isfinite(obs_mean[gi]) else np.nan,
                    "delta_obs": float(delta_obs[gi]) if math.isfinite(delta_obs[gi]) else np.nan,
                    "pred_std": float(pred_std[gi]),
                    "gi_synergy_score": np.nan,
                    "cell_type": ct_str,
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

    params_used: dict[str, Any] = {
        "accelerator": str(acc),
        "anndata_version": _pkg_version("anndata"),
        "batch_size_effective": int(bs_eff),
        "batch_size_requested": int(batch_size),
        "boundary_note": BOUNDARY_NOTE,
        "cell_type_col": str(cell_type_col),
        "condition_col": str(condition_col),
        "ctrl_key": str(ctrl_key),
        "cuda_available": bool(torch.cuda.is_available()),
        "device_used": "cuda" if acc == "gpu" and torch.cuda.is_available() else "cpu",
        "dropout_rate": float(dropout_rate),
        "early_stopping": bool(early_stopping),
        "early_stopping_patience": int(early_stopping_patience),
        "estimator": "scgen_vae_latent_vector_arithmetic",
        "estimator_scope": "cross_cell_type_perturbation_extrapolation",
        "latent_delta_l2_norms": delta_norms,
        "max_epochs": int(max_epochs),
        "method_id": str(method_id),
        "n_cells_effective": int(train_adata.n_obs),
        "n_cells_heldout_eval": int(holdout_mask.sum()),
        "n_cells_input": n_cells_input,
        "n_genes_effective": n_genes_input,
        "n_genes_input": n_genes_input,
        "n_hidden": int(n_hidden),
        "n_latent": int(n_latent),
        "n_layers": int(n_layers),
        "n_target_cell_types": len(target_cell_types),
        "perturbation_type": str(perturbation_type),
        "python_version": sys.version.splitlines()[0],
        "scgen_version": _pkg_version("scgen"),
        "scvi_tools_version": _pkg_version("scvi-tools"),
        "seed": int(seed),
        "stim_key": str(stim_key),
        "torch_version": torch.__version__,
    }
    _write_json(params_used, out_path / "params_used.json")
    return {"table": df, "params": params_used, "csv_path": csv_path, "tsv_path": tsv_path}
