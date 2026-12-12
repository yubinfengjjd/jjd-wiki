"""Cell-set Transformer perturbation transition via native Arc Institute STATE (arc-state, PyTorch CUDA).

Instantiates and trains native `state.tx.models.state_transition.StateTransitionPerturbationModel`
with a bidirectional cell-set Transformer backbone and distributional energy-distance loss
(`geomloss.SamplesLoss(loss="energy")`), predicting counterfactual expression sets for queried
or unseen perturbations.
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
import numpy as np
import pandas as pd
import scipy.sparse as sp
import torch
from geomloss import SamplesLoss
from state.tx.models.state_transition import StateTransitionPerturbationModel


BOUNDARY_NOTE = (
    "Arc Institute STATE (StateTransitionPerturbationModel) operates over sets of basal control "
    "cells and perturbation embeddings using a bidirectional cell-set Transformer trained with "
    "distributional Energy/Sinkhorn OT loss; HuggingFace ST-HVG checkpoints (ST-HVG-Replogle 471 MB, "
    "SE-100M 869 MB) fit under RTX 3080 Ti 12 GB VRAM for inference, while custom perturbation "
    "datasets can train lightweight ST models directly on 12 GB GPUs. Predictions must be "
    "benchmarked under Systema (perturbation-benchmark-eval)."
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


def _load_state_adata(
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
            raise ValueError("STATE adata_input path must be a .h5ad file")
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


def _sample_cell_set(X: np.ndarray, set_len: int, rng: np.random.Generator) -> np.ndarray:
    n = X.shape[0]
    replace = n < set_len
    idx = rng.choice(n, size=set_len, replace=replace)
    return X[idx]


def run_state_tx_transformer_perturbation(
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
    hidden_dim: int = 256,
    n_layers: int = 4,
    n_heads: int = 4,
    cell_set_len: int = 64,
    dropout: float = 0.1,
    n_epochs: int = 100,
    sets_per_pert: int = 8,
    lr: float = 1e-3,
    energy_blur: float = 0.05,
    perturbation_type: str = "crispri",
    seed: int = 42,
    device: str | None = None,
    method_id: str = "state-tx-transformer-perturbation",
) -> dict[str, Any]:
    """Train native Arc Institute StateTransitionPerturbationModel (ST) on cell sets and predict perturbations.

    Production defaults: hidden_dim=256, n_layers=4, n_heads=4, cell_set_len=64, dropout=0.1,
    n_epochs=100, sets_per_pert=8, lr=1e-3, energy_blur=0.05, seed=42.
    """
    if n_epochs < 1 or cell_set_len < 2 or sets_per_pert < 1 or hidden_dim < 8:
        raise ValueError("n_epochs >= 1, cell_set_len >= 2, sets_per_pert >= 1, hidden_dim >= 8 required")
    if hidden_dim % n_heads != 0:
        raise ValueError(f"hidden_dim ({hidden_dim}) must be divisible by n_heads ({n_heads})")
    if not query_perturbations:
        raise ValueError("query_perturbations cannot be empty")
    if len(set(query_perturbations)) != len(query_perturbations):
        raise ValueError("query_perturbations contains duplicate entries")

    adata = _load_state_adata(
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
        train_pert_names = sorted((tr_set - {str(control_key)}) & set(cond_s.tolist()))
    else:
        q_set = set(map(str, query_perturbations))
        train_pert_names = sorted(set(cond_s.tolist()) - q_set - {str(control_key)})

    if not train_pert_names:
        raise ValueError("Zero treated training perturbations remain after split filtering (refusing silent fallback)")
    missing_tr = [p for p in train_pert_names if p not in emb_map]
    if missing_tr:
        raise ValueError(f"Training perturbations missing from pert_embeddings: {missing_tr}")

    dev = torch.device(device or ("cuda" if torch.cuda.is_available() else "cpu"))
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)
    if dev.type == "cuda" and torch.cuda.is_available():
        torch.cuda.reset_peak_memory_stats(dev)

    loss_mod = SamplesLoss(loss="energy", blur=float(energy_blur))
    model = StateTransitionPerturbationModel(
        input_dim=n_genes_input,
        hidden_dim=int(hidden_dim),
        output_dim=n_genes_input,
        pert_dim=int(emb_dim),
        batch_dim=None,
        dropout=float(dropout),
        lr=float(lr),
        loss_fn=loss_mod,
        control_pert=str(control_key),
        embed_key=None,
        output_space="gene",
        gene_names=genes,
        cell_set_len=int(cell_set_len),
        transformer_backbone_key="GPT2",
        transformer_backbone_kwargs={
            "n_layer": int(n_layers),
            "n_head": int(n_heads),
            "n_embd": int(hidden_dim),
            "n_positions": int(cell_set_len) + 4,
        },
    ).to(dev)
    n_params = int(sum(p.numel() for p in model.parameters()))

    X_ctrl = np.asarray(adata[ctrl_mask].X, dtype=np.float32)
    pert_pools = {
        p: np.asarray(adata[cond_s == p].X, dtype=np.float32)
        for p in train_pert_names
    }
    n_train_cells_eff = int(X_ctrl.shape[0] + sum(arr.shape[0] for arr in pert_pools.values()))

    optimizer = torch.optim.AdamW(model.parameters(), lr=float(lr))
    rng = np.random.default_rng(seed)

    model.train()
    final_loss = float("nan")
    for _ in range(int(n_epochs)):
        ep_losses: list[float] = []
        for p in train_pert_names:
            X_tgt = pert_pools[p]
            p_emb_vec = emb_map[p]
            ctrl_sets = np.stack([_sample_cell_set(X_ctrl, int(cell_set_len), rng) for _ in range(int(sets_per_pert))], axis=0)
            tgt_sets = np.stack([_sample_cell_set(X_tgt, int(cell_set_len), rng) for _ in range(int(sets_per_pert))], axis=0)
            B, S, G = ctrl_sets.shape
            pert_sets = np.broadcast_to(p_emb_vec[None, None, :], (B, S, int(emb_dim))).copy()

            batch = {
                "ctrl_cell_emb": torch.tensor(ctrl_sets.reshape(B * S, G), dtype=torch.float32, device=dev),
                "pert_emb": torch.tensor(pert_sets.reshape(B * S, int(emb_dim)), dtype=torch.float32, device=dev),
                "pert_cell_emb": torch.tensor(tgt_sets.reshape(B * S, G), dtype=torch.float32, device=dev),
            }
            optimizer.zero_grad()
            pred_flat = model.forward(batch, padded=True)
            pred_sets = pred_flat.reshape(B, S, G)
            tgt_t = batch["pert_cell_emb"].reshape(B, S, G)
            loss = loss_mod(pred_sets, tgt_t).mean()
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), max_norm=5.0)
            optimizer.step()
            ep_losses.append(float(loss.detach().cpu().item()))
        if ep_losses:
            final_loss = float(np.mean(ep_losses))

    # Inference on basal control cell sets for every queried perturbation
    model.eval()
    ctrl_mean = X_ctrl.astype(np.float64).mean(axis=0)
    ct_label = str(adata.obs[cell_type_col].astype(str).iloc[0])

    rows: list[dict[str, Any]] = []
    with torch.no_grad():
        eval_sets = np.stack([_sample_cell_set(X_ctrl, int(cell_set_len), rng) for _ in range(max(4, int(sets_per_pert)))], axis=0)
        Be, Se, Ge = eval_sets.shape
        ctrl_eval_t = torch.tensor(eval_sets.reshape(Be * Se, Ge), dtype=torch.float32, device=dev)

        for q in query_perturbations:
            q_str = str(q)
            q_emb = emb_map[q_str]
            q_sets = np.broadcast_to(q_emb[None, None, :], (Be, Se, int(emb_dim))).copy()
            q_batch = {
                "ctrl_cell_emb": ctrl_eval_t,
                "pert_emb": torch.tensor(q_sets.reshape(Be * Se, int(emb_dim)), dtype=torch.float32, device=dev),
            }
            pred_q = model.forward(q_batch, padded=True).detach().cpu().numpy().astype(np.float64)
            pred_mean = pred_q.mean(axis=0)
            pred_std = pred_q.std(axis=0, ddof=0)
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

    peak_vram_mb = float(torch.cuda.max_memory_allocated(dev) / 1e6) if dev.type == "cuda" else 0.0

    df = pd.DataFrame(rows, columns=list(OUTPUT_COLUMNS))
    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    csv_path = out_path / "perturbation_response_profile.csv"
    tsv_path = out_path / "perturbation_response_profile.tsv"
    df.to_csv(csv_path, index=False, lineterminator="\n")
    df.to_csv(tsv_path, sep="\t", index=False, lineterminator="\n")

    params_used: dict[str, Any] = {
        "anndata_version": _pkg_version("anndata"),
        "arc_state_version": _pkg_version("arc-state"),
        "boundary_note": BOUNDARY_NOTE,
        "cell_set_len": int(cell_set_len),
        "cell_type_col": str(cell_type_col),
        "condition_col": str(condition_col),
        "control_key": str(control_key),
        "cuda_available": bool(torch.cuda.is_available()),
        "device_used": str(dev),
        "dropout": float(dropout),
        "energy_blur": float(energy_blur),
        "estimator": "arc_state_transition_cell_set_transformer_energy_ot",
        "estimator_scope": "set_level_perturbation_distribution_transition",
        "geomloss_version": _pkg_version("geomloss"),
        "hidden_dim": int(hidden_dim),
        "lr": float(lr),
        "method_id": str(method_id),
        "model_n_params": n_params,
        "n_cells_ctrl": int(ctrl_mask.sum()),
        "n_cells_effective": n_train_cells_eff,
        "n_cells_input": n_cells_input,
        "n_epochs": int(n_epochs),
        "n_genes_effective": n_genes_input,
        "n_genes_input": n_genes_input,
        "n_heads": int(n_heads),
        "n_layers": int(n_layers),
        "n_queries_effective": len(query_perturbations),
        "n_queries_input": len(query_perturbations),
        "n_train_perturbations": len(train_pert_names),
        "peak_vram_mb": round(peak_vram_mb, 2),
        "pert_embedding_dim": int(emb_dim),
        "perturbation_type": str(perturbation_type),
        "python_version": sys.version.splitlines()[0],
        "seed": int(seed),
        "sets_per_pert": int(sets_per_pert),
        "torch_version": torch.__version__,
        "train_loss_final": float(final_loss),
        "transformer_backbone": "GPT2BidirectionalModel",
    }
    _write_json(params_used, out_path / "params_used.json")
    return {"table": df, "params": params_used, "csv_path": csv_path, "tsv_path": tsv_path}
