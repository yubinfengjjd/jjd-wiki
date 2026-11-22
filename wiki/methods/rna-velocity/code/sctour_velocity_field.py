"""Native scTour PyTorch VAE + Neural ODE spliced-free cellular velocity vector field.

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 4D & Fig S3D):
infers single-cell transcriptional velocity vector field (vf_1, vf_2, speed) and latent time
directly from mature mRNA counts without requiring spliced/unspliced intron layers.
"""
from __future__ import annotations

import anndata as ad
import numpy as np
import pandas as pd
import scanpy as sc
import sctour as sct
import torch


def run_sctour_velocity_field(
    counts_df: pd.DataFrame,
    *,
    nepoch: int = 20,
    batch_size: int = 32,
    random_state: int = 42,
) -> pd.DataFrame:
    torch.manual_seed(int(random_state))
    np.random.seed(int(random_state))
    X = counts_df.to_numpy(dtype=np.float32).T
    adata = ad.AnnData(
        X=X,
        obs=pd.DataFrame(index=counts_df.columns.astype(str)),
        var=pd.DataFrame(index=counts_df.index.astype(str)),
    )
    sc.pp.filter_genes(adata, min_cells=3)
    sc.pp.calculate_qc_metrics(adata, percent_top=None, inplace=True)
    sc.pp.normalize_total(adata, target_sum=1e4)
    sc.pp.log1p(adata)
    adata.X = np.asarray(adata.X, dtype=np.float32)
    tnode = sct.train.Trainer(
        adata,
        loss_mode="mse",
        nepoch=int(nepoch),
        batch_size=int(batch_size),
        random_state=int(random_state),
        use_gpu=False,
    )
    tnode.train()
    ptime = np.asarray(tnode.get_time()).ravel()
    mix_zs, _, _ = tnode.get_latentsp(alpha_z=0.5, alpha_predz=0.5)
    vf = tnode.get_vector_field(ptime, mix_zs)
    speed = np.linalg.norm(vf, axis=1)
    return pd.DataFrame({
        "cell_id": adata.obs_names.astype(str),
        "latent_time": ptime,
        "latent_1": mix_zs[:, 0],
        "latent_2": mix_zs[:, 1],
        "vf_1": vf[:, 0],
        "vf_2": vf[:, 1],
        "velocity_speed": speed,
    })
