"""Conditional diffusion latent trajectory interpolation via native Squidiff (PyTorch CUDA).

Trains native `Squidiff` semantic-encoder diffusion model (`create_model_and_diffusion`,
`MLPModel`, `training_losses`, `ddim_sample_loop`), shifts cell semantic embeddings along
the perturbation direction `z_mod = z_i + alpha * (z_target - z_ctrl)`, samples counterfactual
states via DDIM, and projects state displacements into the shared 2D reference embedding frame.
Outputs standard `perturbation-vector-field-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import math
import sys
from pathlib import Path
from typing import Any

import anndata as ad
import numpy as np
import pandas as pd
import scipy.sparse as sp
import torch
from sklearn.linear_model import Ridge
from sklearn.neighbors import NearestNeighbors

from Squidiff.script_util import create_model_and_diffusion, model_and_diffusion_defaults


BOUNDARY_NOTE = (
    "Squidiff models single-cell state transitions using a semantic-encoder conditional diffusion "
    "model and DDIM sampling; 2D vector field shifts (delta_1, delta_2) are obtained by projecting "
    "DDIM-interpolated gene expression back onto the shared reference 2D embedding via Ridge mapping "
    "and reflect learned latent diffusion trajectories rather than direct RNA velocity measurements."
)

OUTPUT_COLUMNS = (
    "cell_id",
    "perturbation",
    "cell_type",
    "embed_1",
    "embed_2",
    "delta_1",
    "delta_2",
    "pseudotime",
    "inner_product",
    "fate_prob_delta",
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


def _estimate_pseudotime_gradient(emb: np.ndarray, pseudotime: np.ndarray, n_neighbors: int) -> np.ndarray:
    k = min(max(4, int(n_neighbors)), emb.shape[0] - 1)
    nn = NearestNeighbors(n_neighbors=k + 1).fit(emb)
    _, idxs = nn.kneighbors(emb)
    grads = np.zeros_like(emb, dtype=np.float64)
    for i in range(emb.shape[0]):
        nbrs = idxs[i, 1:]
        dpos = emb[nbrs] - emb[i]
        dpt = pseudotime[nbrs] - pseudotime[i]
        gram = dpos.T @ dpos + 1e-6 * np.eye(2, dtype=np.float64)
        g = np.linalg.solve(gram, dpos.T @ dpt)
        norm = float(np.linalg.norm(g))
        grads[i] = g / norm if norm > 1e-12 else 0.0
    return grads


def _load_traj_adata(
    adata_input: ad.AnnData | str | Path,
    *,
    condition_col: str,
    cell_type_col: str,
    embedding_key: str,
    pseudotime_col: str | None,
) -> ad.AnnData:
    if isinstance(adata_input, ad.AnnData):
        adata = adata_input.copy()
    elif isinstance(adata_input, (str, Path)):
        p = Path(adata_input)
        if not p.is_file():
            raise FileNotFoundError(f"adata_input file not found: {p.name}")
        if p.suffix.lower() != ".h5ad":
            raise ValueError("Squidiff adata_input path must be a .h5ad file")
        adata = ad.read_h5ad(p)
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad path")

    if adata.n_obs < 10 or adata.n_vars < 4:
        raise ValueError("adata_input must have at least 10 cells and 4 genes")
    if adata.obs_names.has_duplicates:
        raise ValueError("adata_input contains duplicate cell identifiers")
    if adata.var_names.has_duplicates:
        raise ValueError("adata_input contains duplicate gene identifiers")
    if condition_col not in adata.obs.columns:
        raise ValueError(f"adata.obs missing required condition_col '{condition_col}'")
    if cell_type_col not in adata.obs.columns:
        raise ValueError(f"adata.obs missing required cell_type_col '{cell_type_col}'")
    if embedding_key not in adata.obsm:
        raise ValueError(f"adata.obsm missing required embedding_key '{embedding_key}'")

    emb = np.asarray(adata.obsm[embedding_key], dtype=np.float64)
    if emb.ndim != 2 or emb.shape[0] != adata.n_obs or emb.shape[1] < 2:
        raise ValueError(f"adata.obsm['{embedding_key}'] must have shape (n_obs, >=2)")
    if not np.isfinite(emb[:, :2]).all():
        raise ValueError("2D embedding contains NaN or Inf values")

    if pseudotime_col is not None:
        if pseudotime_col not in adata.obs.columns:
            raise ValueError(f"adata.obs missing declared pseudotime_col '{pseudotime_col}'")
        pt = pd.to_numeric(adata.obs[pseudotime_col], errors="raise").to_numpy(dtype=np.float64)
        if not np.isfinite(pt).all():
            raise ValueError("pseudotime_col contains NaN or Inf values")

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


def run_squidiff_ddim_latent_trajectory(
    adata_input: ad.AnnData | str | Path,
    ctrl_key: str,
    target_key: str,
    out_dir: str | Path,
    *,
    condition_col: str = "condition",
    cell_type_col: str = "cell_type",
    embedding_key: str = "X_umap",
    pseudotime_col: str | None = "pseudotime",
    interp_alpha: float = 1.0,
    num_layers: int = 3,
    num_channels: int = 128,
    diffusion_steps: int = 1000,
    timestep_respacing: str = "ddim50",
    n_epochs: int = 100,
    batch_size: int = 64,
    lr: float = 1e-4,
    ridge_alpha: float = 1.0,
    n_neighbors_grad: int = 10,
    seed: int = 42,
    device: str | None = None,
    method_id: str = "squidiff-ddim-latent-trajectory",
) -> dict[str, Any]:
    """Train native Squidiff diffusion model and generate latent-interpolated 2D perturbation vector field.

    Production defaults: num_layers=3, num_channels=128, diffusion_steps=1000,
    timestep_respacing='ddim50', n_epochs=100, batch_size=64, lr=1e-4, seed=42.
    """
    if n_epochs < 1 or batch_size < 1 or diffusion_steps < 2:
        raise ValueError("n_epochs >= 1, batch_size >= 1, and diffusion_steps >= 2 are required")
    if str(ctrl_key) == str(target_key):
        raise ValueError("ctrl_key and target_key must be distinct condition labels")
    if not math.isfinite(interp_alpha) or interp_alpha <= 0.0:
        raise ValueError("interp_alpha must be finite and > 0")

    adata = _load_traj_adata(
        adata_input,
        condition_col=condition_col,
        cell_type_col=cell_type_col,
        embedding_key=embedding_key,
        pseudotime_col=pseudotime_col,
    )
    n_cells_input = int(adata.n_obs)
    n_genes_input = int(adata.n_vars)

    conds = adata.obs[condition_col].astype(str).to_numpy()
    ctrl_mask = conds == str(ctrl_key)
    target_mask = conds == str(target_key)
    if not np.any(ctrl_mask):
        raise ValueError(f"Zero cells matched ctrl_key '{ctrl_key}' in '{condition_col}'")
    if not np.any(target_mask):
        raise ValueError(f"Zero cells matched target_key '{target_key}' in '{condition_col}'")

    dev = torch.device(device or ("cuda" if torch.cuda.is_available() else "cpu"))
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)

    X_raw = np.asarray(adata.X, dtype=np.float32)
    x_mean = X_raw.mean(axis=0, keepdims=True)
    x_std = X_raw.std(axis=0, keepdims=True)
    x_std_safe = np.where(x_std > 1e-6, x_std, 1.0).astype(np.float32)
    X_norm = (X_raw - x_mean) / x_std_safe

    cfg = model_and_diffusion_defaults()
    cfg.update(
        gene_size=n_genes_input,
        output_dim=n_genes_input,
        num_layers=int(num_layers),
        num_channels=int(num_channels),
        diffusion_steps=int(diffusion_steps),
        timestep_respacing=str(timestep_respacing),
        use_encoder=True,
        class_cond=False,
        use_drug_structure=False,
    )
    model, diffusion = create_model_and_diffusion(**cfg)
    model.to(dev)

    optimizer = torch.optim.AdamW(model.parameters(), lr=float(lr))
    X_t = torch.tensor(X_norm, dtype=torch.float32, device=dev)
    n_steps_eff = int(diffusion.num_timesteps)
    bs = min(int(batch_size), n_cells_input)

    model.train()
    final_loss = float("nan")
    for _ in range(int(n_epochs)):
        perm = torch.randperm(n_cells_input, device=dev)
        ep_losses: list[float] = []
        for start in range(0, n_cells_input, bs):
            idx = perm[start : start + bs]
            xb = X_t[idx]
            tb = torch.randint(0, n_steps_eff, (xb.shape[0],), device=dev).long()
            optimizer.zero_grad()
            losses = diffusion.training_losses(
                model,
                xb,
                tb,
                model_kwargs={"x_start": xb, "drug_dose": None, "control_feature": None},
            )
            loss = losses["loss"].mean()
            loss.backward()
            optimizer.step()
            ep_losses.append(float(loss.detach().cpu().item()))
        if ep_losses:
            final_loss = float(np.mean(ep_losses))

    # Semantic latent vector arithmetic + DDIM sampling
    model.eval()
    with torch.no_grad():
        z_all = model.encoder(X_t, label=None, drug_dose=None, control_feature=None)
        z_ctrl_mean = z_all[torch.tensor(ctrl_mask, device=dev)].mean(dim=0, keepdim=True)
        z_tgt_mean = z_all[torch.tensor(target_mask, device=dev)].mean(dim=0, keepdim=True)
        z_shift = z_tgt_mean - z_ctrl_mean
        z_mod = z_all + float(interp_alpha) * z_shift

        # Fixed shared initial noise for deterministic DDIM baseline vs shifted counterfactual comparison
        noise_init = torch.randn((n_cells_input, n_genes_input), device=dev)
        x_base_norm = diffusion.ddim_sample_loop(
            model,
            (n_cells_input, n_genes_input),
            noise=noise_init,
            model_kwargs={"z_mod": z_all},
            progress=False,
        )
        x_pert_norm = diffusion.ddim_sample_loop(
            model,
            (n_cells_input, n_genes_input),
            noise=noise_init,
            model_kwargs={"z_mod": z_mod},
            progress=False,
        )

        x_base = x_base_norm.detach().cpu().numpy().astype(np.float64) * x_std_safe + x_mean
        x_pert = x_pert_norm.detach().cpu().numpy().astype(np.float64) * x_std_safe + x_mean
        z_all_np = z_all.detach().cpu().numpy().astype(np.float64)
        z_shift_np = z_shift.detach().cpu().numpy().astype(np.float64).ravel()

    # Project expression displacement into the exact shared reference 2D embedding coordinate frame
    emb = np.asarray(adata.obsm[embedding_key], dtype=np.float64)[:, :2]
    projector = Ridge(alpha=float(ridge_alpha), random_state=int(seed))
    projector.fit(X_raw.astype(np.float64), emb)
    emb_base_hat = projector.predict(x_base)
    emb_pert_hat = projector.predict(x_pert)
    delta_emb = emb_pert_hat - emb_base_hat

    # Reference pseudotime and inner product
    if pseudotime_col is not None:
        pt = pd.to_numeric(adata.obs[pseudotime_col], errors="raise").to_numpy(dtype=np.float64)
        grads = _estimate_pseudotime_gradient(emb, pt, n_neighbors=int(n_neighbors_grad))
        inner_prod = np.sum(delta_emb * grads, axis=1)
    else:
        pt = np.full(n_cells_input, np.nan, dtype=np.float64)
        inner_prod = np.full(n_cells_input, np.nan, dtype=np.float64)

    # Fate trajectory scalar: projection of DDIM expression shift onto unit target-vs-ctrl axis
    expr_axis = X_raw[target_mask].mean(axis=0) - X_raw[ctrl_mask].mean(axis=0)
    axis_norm = float(np.linalg.norm(expr_axis))
    if axis_norm > 1e-12:
        unit_axis = expr_axis.astype(np.float64) / axis_norm
        fate_shift = (x_pert - x_base) @ unit_axis
    else:
        fate_shift = np.zeros(n_cells_input, dtype=np.float64)

    pert_label = f"{ctrl_key}_to_{target_key}_alpha{interp_alpha:g}"
    df = pd.DataFrame(
        {
            "cell_id": adata.obs_names.astype(str).tolist(),
            "perturbation": [pert_label] * n_cells_input,
            "cell_type": adata.obs[cell_type_col].astype(str).tolist(),
            "embed_1": emb[:, 0].astype(np.float64),
            "embed_2": emb[:, 1].astype(np.float64),
            "delta_1": delta_emb[:, 0].astype(np.float64),
            "delta_2": delta_emb[:, 1].astype(np.float64),
            "pseudotime": pt,
            "inner_product": inner_prod,
            "fate_prob_delta": fate_shift.astype(np.float64),
            "method_id": [str(method_id)] * n_cells_input,
        },
        columns=list(OUTPUT_COLUMNS),
    )

    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    csv_path = out_path / "perturbation_vector_field.csv"
    tsv_path = out_path / "perturbation_vector_field.tsv"
    df.to_csv(csv_path, index=False, lineterminator="\n")
    df.to_csv(tsv_path, sep="\t", index=False, lineterminator="\n")

    params_used: dict[str, Any] = {
        "anndata_version": _pkg_version("anndata"),
        "batch_size_effective": int(bs),
        "batch_size_requested": int(batch_size),
        "boundary_note": BOUNDARY_NOTE,
        "cell_type_col": str(cell_type_col),
        "condition_col": str(condition_col),
        "ctrl_key": str(ctrl_key),
        "cuda_available": bool(torch.cuda.is_available()),
        "device_used": str(dev),
        "diffusion_steps": int(diffusion_steps),
        "diffusion_steps_effective": int(n_steps_eff),
        "embedding_key": str(embedding_key),
        "estimator": "squidiff_semantic_encoder_ddim_trajectory",
        "estimator_scope": "conditional_diffusion_latent_interpolation_vector_field",
        "fate_metric": "ddim_expression_shift_projected_on_target_minus_ctrl_axis",
        "interp_alpha": float(interp_alpha),
        "lr": float(lr),
        "method_id": str(method_id),
        "n_cells_ctrl": int(ctrl_mask.sum()),
        "n_cells_effective": n_cells_input,
        "n_cells_input": n_cells_input,
        "n_cells_target": int(target_mask.sum()),
        "n_epochs": int(n_epochs),
        "n_genes_effective": n_genes_input,
        "n_genes_input": n_genes_input,
        "n_neighbors_grad": int(n_neighbors_grad),
        "num_channels": int(num_channels),
        "num_layers": int(num_layers),
        "perturbation": pert_label,
        "pseudotime_col": pseudotime_col,
        "python_version": sys.version.splitlines()[0],
        "ridge_alpha": float(ridge_alpha),
        "seed": int(seed),
        "semantic_shift_l2_norm": float(np.linalg.norm(z_shift_np)),
        "squidiff_version": _pkg_version("Squidiff"),
        "target_key": str(target_key),
        "timestep_respacing": str(timestep_respacing),
        "torch_version": torch.__version__,
        "train_loss_final": float(final_loss),
    }
    _write_json(params_used, out_path / "params_used.json")
    return {"table": df, "params": params_used, "csv_path": csv_path, "tsv_path": tsv_path}
