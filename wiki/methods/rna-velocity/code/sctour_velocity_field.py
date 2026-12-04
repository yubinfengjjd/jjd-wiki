"""Native scTour PyTorch VAE + Neural ODE spliced-free cellular velocity vector field.

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 4D & Fig S3D):
infers single-cell transcriptional velocity vector field (vf_1, vf_2, speed) and latent time
directly from mature mRNA counts without requiring spliced/unspliced intron layers.
Three-layer governance compliant: production defaults nepoch=400, batch_size=1024 (tests override explicitly),
parameterized loss_mode/min_cells/use_gpu/alpha_z/alpha_predz, post-filter non-empty gene guard,
deterministic single-thread PyTorch seeding, and complete params_used receipt.
"""
from __future__ import annotations

import importlib.metadata
import random

import anndata as ad
import numpy as np
import pandas as pd
import scanpy as sc
import sctour as sct
import torch


def _pkg_version(name: str, mod=None) -> str:
    try:
        return importlib.metadata.version(name)
    except importlib.metadata.PackageNotFoundError:
        if mod is not None:
            v = getattr(mod, "__version__", None)
            if isinstance(v, str) and v and v != "N/A":
                return v
        return "unknown"


def run_sctour_velocity_field(
    counts_df: pd.DataFrame,
    *,
    nepoch: int = 400,
    batch_size: int = 1024,
    random_state: int = 42,
    loss_mode: str = "mse",
    min_cells: int = 3,
    use_gpu: bool = False,
    alpha_z: float = 0.5,
    alpha_predz: float = 0.5,
) -> dict:
    if not isinstance(counts_df, pd.DataFrame) or counts_df.shape[0] < 5 or counts_df.shape[1] < 5:
        raise ValueError("counts_df must be a DataFrame with >= 5 genes and >= 5 cells")
    if isinstance(nepoch, bool) or not isinstance(nepoch, (int, np.integer)) or int(nepoch) < 1:
        raise ValueError("nepoch must be a positive integer")
    if isinstance(batch_size, bool) or not isinstance(batch_size, (int, np.integer)) or int(batch_size) < 2:
        raise ValueError("batch_size must be an integer >= 2")
    if isinstance(random_state, bool) or not isinstance(random_state, (int, np.integer)):
        raise ValueError("random_state must be an integer")
    if loss_mode not in {"mse", "nb", "zinb"}:
        raise ValueError(f"loss_mode must be one of 'mse', 'nb', 'zinb'; got {loss_mode!r}")
    if isinstance(min_cells, bool) or not isinstance(min_cells, (int, np.integer)) or int(min_cells) < 0:
        raise ValueError("min_cells must be a non-negative integer")
    if not isinstance(use_gpu, bool):
        raise ValueError("use_gpu must be boolean")
    if isinstance(alpha_z, bool) or not isinstance(alpha_z, (int, float, np.number)) or not np.isfinite(alpha_z) or alpha_z < 0 or alpha_z > 1:
        raise ValueError("alpha_z must be a finite number in [0, 1]")
    if isinstance(alpha_predz, bool) or not isinstance(alpha_predz, (int, float, np.number)) or not np.isfinite(alpha_predz) or alpha_predz < 0 or alpha_predz > 1:
        raise ValueError("alpha_predz must be a finite number in [0, 1]")
    if float(alpha_z) + float(alpha_predz) <= 0:
        raise ValueError("alpha_z + alpha_predz must be > 0")

    cell_ids = counts_df.columns.tolist()
    if any(pd.isna(c) or not str(c).strip() for c in cell_ids) or len(set(str(c) for c in cell_ids)) != len(cell_ids):
        raise ValueError("counts_df must have unique non-empty cell column names")
    gene_ids = counts_df.index.tolist()
    if any(pd.isna(g) or not str(g).strip() for g in gene_ids) or len(set(str(g) for g in gene_ids)) != len(gene_ids):
        raise ValueError("counts_df must have unique non-empty gene row names")

    try:
        arr = counts_df.to_numpy(dtype=np.float64)
    except (ValueError, TypeError) as exc:
        raise ValueError("counts_df must contain numeric expression counts") from exc
    if not np.isfinite(arr).all():
        raise ValueError("counts_df contains non-finite values (NaN/Inf)")
    if (arr < 0).any():
        raise ValueError("counts_df contains negative count values")

    torch.set_num_threads(1)
    random.seed(int(random_state))
    np.random.seed(int(random_state))
    torch.manual_seed(int(random_state))
    try:
        torch.use_deterministic_algorithms(True, warn_only=True)
    except Exception:
        pass

    n_genes_input = int(counts_df.shape[0])
    X = arr.astype(np.float32).T
    adata = ad.AnnData(
        X=X,
        obs=pd.DataFrame(index=pd.Index([str(c) for c in cell_ids])),
        var=pd.DataFrame(index=pd.Index([str(g) for g in gene_ids])),
    )
    if int(min_cells) > 0:
        sc.pp.filter_genes(adata, min_cells=int(min_cells))
    if adata.n_vars < 5:
        raise ValueError(f"Too few genes ({adata.n_vars}) survived min_cells={int(min_cells)} filter (need >= 5)")

    sc.pp.calculate_qc_metrics(adata, percent_top=None, inplace=True)
    if loss_mode == "mse":
        sc.pp.normalize_total(adata, target_sum=1e4)
        sc.pp.log1p(adata)
    adata.X = np.asarray(adata.X, dtype=np.float32)

    tnode = sct.train.Trainer(
        adata,
        loss_mode=loss_mode,
        nepoch=int(nepoch),
        batch_size=int(batch_size),
        random_state=int(random_state),
        use_gpu=bool(use_gpu),
    )
    tnode.train()
    ptime = np.asarray(tnode.get_time()).ravel()
    mix_zs, _, _ = tnode.get_latentsp(alpha_z=float(alpha_z), alpha_predz=float(alpha_predz))
    vf = tnode.get_vector_field(ptime, mix_zs)
    speed = np.linalg.norm(vf, axis=1)

    vel_df = pd.DataFrame({
        "cell_id": adata.obs_names.astype(str),
        "latent_time": ptime,
        "latent_1": mix_zs[:, 0],
        "latent_2": mix_zs[:, 1],
        "vf_1": vf[:, 0],
        "vf_2": vf[:, 1],
        "velocity_speed": speed,
    })

    params_used = {
        "nepoch": int(nepoch),
        "batch_size": int(batch_size),
        "random_state": int(random_state),
        "loss_mode": loss_mode,
        "min_cells": int(min_cells),
        "use_gpu": bool(use_gpu),
        "alpha_z": float(alpha_z),
        "alpha_predz": float(alpha_predz),
        "n_cells": int(adata.n_obs),
        "n_genes_input": n_genes_input,
        "n_genes_used": int(adata.n_vars),
        "sctour_version": _pkg_version("sctour", sct),
        "torch_version": torch.__version__,
        "scanpy_version": _pkg_version("scanpy", sc),
        "anndata_version": _pkg_version("anndata", ad),
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": f"scTour_VAE_NeuralODE_velocity (loss_mode={loss_mode})",
    }
    return {"velocity": vel_df, "params_used": params_used}
