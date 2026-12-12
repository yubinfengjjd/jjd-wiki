"""Classifier-free guided latent diffusion with PPI debiasing via native dbDiffusion (PyTorch CUDA).

Wraps the official ergan-shang/dbDiffusion (PNAS) architecture:
  1) Latent expression VAE (`VAE.VAE_model.VAE`);
  2) Classifier-free guidance diffusion U-Net (`Cell_Unet_classifier_free` + `SpacedDiffusion`);
  3) Training-only Prediction-Powered Inference (PPI) bias rectifier (zero test-set leakage).
Outputs standard `perturbation-response-profile-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import math
import os
import sys
from pathlib import Path
from typing import Any, Mapping, Sequence

import anndata as ad
import einops  # noqa: F401 - required by upstream Cell_Unet_classifier_free
import numpy as np
import pandas as pd
import scipy.sparse as sp
import torch


BOUNDARY_NOTE = (
    "dbDiffusion trains a latent VAE and classifier-free guidance (CFG) Gaussian diffusion model "
    "conditioned on perturbation embeddings, with optional training-set-only Prediction-Powered "
    "Inference (PPI) debiasing; unseen perturbation predictions must be benchmarked against simple "
    "baselines under Systema (perturbation-benchmark-eval) before making biological claims."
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


def _import_dbdiffusion(repo_dir: str | Path | None = None) -> tuple[Any, Any, Any]:
    candidate = repo_dir or os.environ.get("DBDIFFUSION_REPO_DIR")
    if candidate:
        p = Path(candidate).resolve()
        cf_dir = p / "functions" / "classifier_free" if (p / "functions" / "classifier_free").is_dir() else p
        if not cf_dir.is_dir():
            raise FileNotFoundError("dbDiffusion classifier_free directory does not exist")
        if str(cf_dir) not in sys.path:
            sys.path.insert(0, str(cf_dir))
    try:
        from guided_diffusion.script_util_classifier_free_v3 import (
            create_model_and_diffusion,
            model_and_diffusion_defaults,
        )
        from VAE.VAE_model import VAE as DbVAE
    except ImportError as exc:
        raise ImportError(
            "Unable to import native dbDiffusion ('VAE.VAE_model' and "
            "'guided_diffusion.script_util_classifier_free_v3'). Clone https://github.com/ergan-shang/dbDiffusion "
            "and pass repo_dir or set DBDIFFUSION_REPO_DIR."
        ) from exc
    return DbVAE, create_model_and_diffusion, model_and_diffusion_defaults


def _load_pert_adata(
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
            raise ValueError("dbDiffusion adata_input path must be a .h5ad file")
        adata = ad.read_h5ad(p)
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad path")

    if adata.n_obs < 8 or adata.n_vars < 4:
        raise ValueError("adata_input must have at least 8 cells and 4 genes")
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


def run_dbdiffusion_vae_cfg_debiasing(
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
    latent_dim: int = 128,
    hidden_num: Sequence[int] = (512, 512, 256, 128),
    diffusion_steps: int = 1000,
    timestep_respacing: str = "ddim50",
    eta: float = 1.5,
    vae_epochs: int = 100,
    diff_epochs: int = 100,
    batch_size: int = 128,
    diff_lr: float = 1e-4,
    n_gen_samples: int = 200,
    use_ppi_debiasing: bool = True,
    perturbation_type: str = "crispri",
    seed: int = 42,
    device: str | None = None,
    repo_dir: str | Path | None = None,
    method_id: str = "dbdiffusion-vae-cfg-debiasing",
) -> dict[str, Any]:
    """Train native dbDiffusion VAE + CFG diffusion model and predict unseen perturbations with PPI debiasing.

    Production defaults: latent_dim=128, hidden_num=(512,512,256,128), diffusion_steps=1000,
    timestep_respacing='ddim50', eta=1.5, vae_epochs=100, diff_epochs=100, batch_size=128,
    n_gen_samples=200, use_ppi_debiasing=True, seed=42.
    """
    if vae_epochs < 1 or diff_epochs < 1 or batch_size < 2 or n_gen_samples < 2:
        raise ValueError("vae_epochs >= 1, diff_epochs >= 1, batch_size >= 2, n_gen_samples >= 2 required")
    if not query_perturbations:
        raise ValueError("query_perturbations cannot be empty")
    if len(set(query_perturbations)) != len(query_perturbations):
        raise ValueError("query_perturbations contains duplicate entries")

    DbVAE, create_model_and_diffusion, model_and_diffusion_defaults = _import_dbdiffusion(repo_dir)
    adata = _load_pert_adata(
        adata_input,
        condition_col=condition_col,
        cell_type_col=cell_type_col,
        default_cell_type=default_cell_type,
    )
    n_cells_input = int(adata.n_obs)
    n_genes_input = int(adata.n_vars)
    genes = adata.var_names.astype(str).tolist()
    cond_series = adata.obs[condition_col].astype(str)

    ctrl_mask = cond_series == str(control_key)
    if not bool(ctrl_mask.any()):
        raise ValueError(f"Zero control cells found with {condition_col} == '{control_key}'")

    # Validate perturbation embeddings dictionary
    if not pert_embeddings:
        raise ValueError("pert_embeddings mapping cannot be empty")
    emb_map: dict[str, np.ndarray] = {}
    emb_dim: int | None = None
    for k in sorted(pert_embeddings.keys()):
        v = np.asarray(pert_embeddings[k], dtype=np.float32).ravel()
        if v.size == 0 or not np.isfinite(v).all():
            raise ValueError(f"Invalid perturbation embedding for '{k}'")
        if emb_dim is None:
            emb_dim = int(v.size)
        elif int(v.size) != emb_dim:
            raise ValueError(f"Inconsistent embedding dimension for '{k}': expected {emb_dim}, got {v.size}")
        emb_map[str(k)] = v
    assert emb_dim is not None

    for q in query_perturbations:
        if str(q) not in emb_map:
            raise ValueError(f"Query perturbation '{q}' missing from pert_embeddings")

    # Split validation (strict zero cross-arm leakage)
    if custom_split is not None:
        tr_set = set(map(str, custom_split.get("train", [])))
        va_set = set(map(str, custom_split.get("val", [])))
        te_set = set(map(str, custom_split.get("test", [])))
        for a, b in ((tr_set, va_set), (tr_set, te_set), (va_set, te_set)):
            ov = (a & b) - {str(control_key)}
            if ov:
                raise ValueError(f"Cross-arm perturbation leakage detected in custom_split: {sorted(ov)}")
        train_mask = cond_series.isin(tr_set)
    else:
        q_set = set(map(str, query_perturbations))
        train_mask = ~cond_series.isin(q_set)

    train_adata = adata[train_mask].copy()
    if train_adata.n_obs < 4:
        raise ValueError("Fewer than 4 training cells matched after split filtering (refusing silent fallback)")
    train_conds = train_adata.obs[condition_col].astype(str).tolist()
    missing_tr = sorted({c for c in train_conds if c not in emb_map})
    if missing_tr:
        raise ValueError(f"Training perturbations missing from pert_embeddings: {missing_tr}")

    dev_str = device or ("cuda" if torch.cuda.is_available() else "cpu")
    dev = torch.device(dev_str)
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)

    # 1) Train native dbDiffusion VAE strictly on training cells
    vae = DbVAE(
        num_genes=n_genes_input,
        device=dev_str,
        seed=int(seed),
        loss_ae="mse",
        hidden_dim=int(latent_dim),
        decoder_activation="ReLU",
    )
    X_tr_t = torch.tensor(np.asarray(train_adata.X, dtype=np.float32), dtype=torch.float32, device=dev)
    C_tr_np = np.vstack([emb_map[c] for c in train_conds]).astype(np.float32)
    C_tr_t = torch.tensor(C_tr_np, dtype=torch.float32, device=dev)
    n_tr = X_tr_t.shape[0]
    bs = min(int(batch_size), n_tr)
    if bs < 2:
        raise ValueError("Effective batch size must be >= 2 for dbDiffusion VAE BatchNorm1d")

    vae_final_loss = float("nan")
    for _ in range(int(vae_epochs)):
        perm = torch.randperm(n_tr, device=dev)
        ep_l: list[float] = []
        for start in range(0, n_tr, bs):
            idx = perm[start : start + bs]
            if idx.numel() < 2:
                continue
            stats = vae.train(X_tr_t[idx])
            ep_l.append(float(stats["loss_reconstruction"]))
        if ep_l:
            vae_final_loss = float(np.mean(ep_l))

    vae.encoder.eval()
    vae.decoder.eval()
    with torch.no_grad():
        Z_tr_t = vae(X_tr_t, return_latent=True).detach()
    eff_latent_dim = int(Z_tr_t.shape[1])

    # 2) Train native dbDiffusion classifier-free guidance U-Net in VAE latent space
    cfg = model_and_diffusion_defaults()
    cfg.update(
        input_dim=eff_latent_dim,
        class_input_dim=emb_dim,
        hidden_num=[int(h) for h in hidden_num],
        diffusion_steps=int(diffusion_steps),
        timestep_respacing=str(timestep_respacing),
        eta=float(eta),
    )
    diff_model, diffusion = create_model_and_diffusion(**cfg)
    diff_model.to(dev)
    opt = torch.optim.AdamW(diff_model.parameters(), lr=float(diff_lr))
    n_steps_eff = int(diffusion.num_timesteps)

    diff_model.train()
    diff_final_loss = float("nan")
    for _ in range(int(diff_epochs)):
        perm = torch.randperm(n_tr, device=dev)
        ep_l2: list[float] = []
        for start in range(0, n_tr, bs):
            idx = perm[start : start + bs]
            zb = Z_tr_t[idx]
            cb = C_tr_t[idx]
            tb = torch.randint(0, n_steps_eff, (zb.shape[0],), device=dev).long()
            opt.zero_grad()
            losses = diffusion.training_losses(diff_model, zb, tb, cb)
            loss = losses["loss"].mean()
            loss.backward()
            opt.step()
            ep_l2.append(float(loss.detach().cpu().item()))
        if ep_l2:
            diff_final_loss = float(np.mean(ep_l2))

    # 3) Training-set-only PPI debiasing rectifier (zero test leakage)
    diff_model.eval()
    guide_start = max(1, n_steps_eff // 2)
    ppi_rectifier = np.zeros(n_genes_input, dtype=np.float64)
    if use_ppi_debiasing:
        train_unique_perts = sorted(set(train_conds) - {str(control_key)})
        if train_unique_perts:
            bias_terms = []
            with torch.no_grad():
                for tp in train_unique_perts:
                    obs_tp = np.asarray(train_adata[train_adata.obs[condition_col].astype(str) == tp].X, dtype=np.float64).mean(axis=0)
                    ce_tp = torch.tensor(emb_map[tp], dtype=torch.float32, device=dev).unsqueeze(0).repeat(int(n_gen_samples), 1)
                    z_gen, _ = diffusion.p_sample_loop(
                        diff_model,
                        (int(n_gen_samples), eff_latent_dim),
                        ce_tp,
                        progress=False,
                        start_time=n_steps_eff,
                        start_guide_steps=guide_start,
                        nw=0.5,
                    )
                    x_gen = vae(z_gen, return_decoded=True).detach().cpu().numpy().astype(np.float64)
                    bias_terms.append(obs_tp - x_gen.mean(axis=0))
            ppi_rectifier = np.mean(bias_terms, axis=0)

    # 4) Sample unseen / queried perturbations & assemble standard table
    ctrl_mean = np.asarray(adata[ctrl_mask].X, dtype=np.float64).mean(axis=0)
    ct_label = str(adata.obs[cell_type_col].astype(str).iloc[0])

    rows: list[dict[str, Any]] = []
    with torch.no_grad():
        for q in query_perturbations:
            q_str = str(q)
            ce_q = torch.tensor(emb_map[q_str], dtype=torch.float32, device=dev).unsqueeze(0).repeat(int(n_gen_samples), 1)
            z_q, _ = diffusion.p_sample_loop(
                diff_model,
                (int(n_gen_samples), eff_latent_dim),
                ce_q,
                progress=False,
                start_time=n_steps_eff,
                start_guide_steps=guide_start,
                nw=0.5,
            )
            x_q = vae(z_q, return_decoded=True).detach().cpu().numpy().astype(np.float64)
            pred_mean = x_q.mean(axis=0) + ppi_rectifier
            pred_std = x_q.std(axis=0, ddof=0)
            delta_pred = pred_mean - ctrl_mean

            obs_mask = cond_series == q_str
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

    params_used: dict[str, Any] = {
        "anndata_version": _pkg_version("anndata"),
        "batch_size_effective": int(bs),
        "batch_size_requested": int(batch_size),
        "boundary_note": BOUNDARY_NOTE,
        "cell_type_col": str(cell_type_col),
        "condition_col": str(condition_col),
        "control_key": str(control_key),
        "cuda_available": bool(torch.cuda.is_available()),
        "dbdiffusion_upstream_repo": "ergan-shang/dbDiffusion",
        "device_used": str(dev),
        "diff_epochs": int(diff_epochs),
        "diff_loss_final": float(diff_final_loss),
        "diff_lr": float(diff_lr),
        "diffusion_steps": int(diffusion_steps),
        "diffusion_steps_effective": int(n_steps_eff),
        "einops_version": _pkg_version("einops"),
        "estimator": "dbdiffusion_vae_cfg_gaussian_diffusion_ppi_debiasing",
        "estimator_scope": "unseen_perturbation_response_prediction_with_debiasing",
        "eta": float(eta),
        "hidden_num": [int(h) for h in hidden_num],
        "latent_dim_effective": int(eff_latent_dim),
        "latent_dim_requested": int(latent_dim),
        "method_id": str(method_id),
        "n_cells_ctrl": int(ctrl_mask.sum()),
        "n_cells_effective": int(train_adata.n_obs),
        "n_cells_input": n_cells_input,
        "n_gen_samples": int(n_gen_samples),
        "n_genes_effective": n_genes_input,
        "n_genes_input": n_genes_input,
        "n_queries_effective": len(query_perturbations),
        "n_queries_input": len(query_perturbations),
        "pert_embedding_dim": int(emb_dim),
        "perturbation_type": str(perturbation_type),
        "ppi_rectifier_l2_norm": float(np.linalg.norm(ppi_rectifier)),
        "python_version": sys.version.splitlines()[0],
        "seed": int(seed),
        "timestep_respacing": str(timestep_respacing),
        "torch_version": torch.__version__,
        "use_ppi_debiasing": bool(use_ppi_debiasing),
        "vae_epochs": int(vae_epochs),
        "vae_loss_final": float(vae_final_loss),
    }
    _write_json(params_used, out_path / "params_used.json")
    return {"table": df, "params": params_used, "csv_path": csv_path, "tsv_path": tsv_path}
