"""Native Cell2location two-stage Negative Binomial Bayesian spatial deconvolution.

Stage 1: Reference cell-type signature estimation (`cell2location.models.RegressionModel`).
Stage 2: Spatial abundance mapping (`cell2location.models.Cell2location`), exporting
conservative `q05_cell_abundance_w_sf` and posterior `means_cell_abundance_w_sf`.

Strict preconditions:
  - Both reference scRNA-seq and spatial Visium AnnData matrices MUST be raw non-negative integer UMI counts.
  - Production defaults stay in the function signature; test/verify scripts explicitly pass small-fixture bounds.
"""

from __future__ import annotations

import time
import numpy as np
import pandas as pd
import scipy.sparse as sp


def _validate_raw_integer_counts(mat, label: str) -> None:
    """Reject negative, non-finite, or non-integer (e.g. log-normalized) expression matrices."""
    if sp.issparse(mat):
        data = mat.data
    else:
        data = np.asarray(mat).ravel()
    if data.size == 0:
        raise ValueError(f"{label} count matrix has zero non-zero entries")
    if not np.all(np.isfinite(data)):
        raise ValueError(f"{label} count matrix contains NaN or Inf values")
    if np.any(data < 0):
        raise ValueError(f"{label} count matrix contains negative values; raw integer counts required")
    if not np.all(np.isclose(data, np.round(data), atol=1e-6)):
        raise ValueError(
            f"{label} count matrix contains non-integer values; Cell2location requires raw integer UMI counts, not log-normalized data"
        )


def _strip_prefix(df: pd.DataFrame, prefix: str) -> pd.DataFrame:
    out = df.copy()
    out.columns = [c[len(prefix):] if c.startswith(prefix) else c for c in out.columns]
    return out


def run_cell2location_nb_spatial_deconv(
    ref_adata,
    st_adata,
    labels_key: str = "cell_type",
    ref_batch_key: str | None = None,
    st_batch_key: str | None = None,
    ref_max_epochs: int = 250,
    spatial_max_epochs: int = 3000,
    n_cells_per_location: float = 30.0,
    detection_alpha: float = 20.0,
    ref_batch_size: int = 2500,
    num_samples: int = 1000,
    posterior_batch_size: int | None = None,
    accelerator: str = "auto",
    num_threads: int | None = None,
    seed: int = 42,
) -> dict:
    """Run native two-stage Cell2location deconvolution and return abundances + params_used receipt."""
    import torch
    import scvi
    import cell2location
    from cell2location.models import Cell2location, RegressionModel

    if labels_key not in ref_adata.obs.columns:
        raise ValueError(f"labels_key '{labels_key}' not found in ref_adata.obs")
    if ref_batch_key is not None and ref_batch_key not in ref_adata.obs.columns:
        raise ValueError(f"ref_batch_key '{ref_batch_key}' not found in ref_adata.obs")
    if st_batch_key is not None and st_batch_key not in st_adata.obs.columns:
        raise ValueError(f"st_batch_key '{st_batch_key}' not found in st_adata.obs")

    _validate_raw_integer_counts(ref_adata.X, "ref_adata")
    _validate_raw_integer_counts(st_adata.X, "st_adata")

    shared_genes = ref_adata.var_names.intersection(st_adata.var_names)
    if len(shared_genes) < 10:
        raise ValueError(f"Too few shared genes between ref_adata and st_adata: {len(shared_genes)}")

    if num_threads is not None:
        torch.set_num_threads(int(num_threads))
    scvi.settings.seed = int(seed)
    torch.manual_seed(int(seed))
    np.random.seed(int(seed))

    t0 = time.perf_counter()
    ref_sub = ref_adata[:, shared_genes].copy()
    st_sub = st_adata[:, shared_genes].copy()

    # Ensure float32/int counts in dense/csr format compatible with scvi-tools
    if sp.issparse(ref_sub.X):
        ref_sub.X = ref_sub.X.tocsr().astype(np.float32)
    else:
        ref_sub.X = np.asarray(ref_sub.X, dtype=np.float32)
    if sp.issparse(st_sub.X):
        st_sub.X = st_sub.X.tocsr().astype(np.float32)
    else:
        st_sub.X = np.asarray(st_sub.X, dtype=np.float32)

    # Stage 1: Reference NB RegressionModel
    t_ref0 = time.perf_counter()
    RegressionModel.setup_anndata(
        adata=ref_sub,
        batch_key=ref_batch_key,
        labels_key=labels_key,
    )
    mod_ref = RegressionModel(ref_sub)
    mod_ref.train(
        max_epochs=int(ref_max_epochs),
        batch_size=min(int(ref_batch_size), ref_sub.n_obs),
        accelerator=accelerator,
        enable_progress_bar=False,
    )
    ref_post_bs = int(posterior_batch_size) if posterior_batch_size is not None else min(2500, ref_sub.n_obs)
    ref_sub = mod_ref.export_posterior(
        ref_sub,
        sample_kwargs={"num_samples": int(num_samples), "batch_size": ref_post_bs},
    )
    ref_train_sec = time.perf_counter() - t_ref0

    factor_names = list(ref_sub.uns["mod"]["factor_names"])
    cols = [f"means_per_cluster_mu_fg_{i}" for i in factor_names]
    if "means_per_cluster_mu_fg" in ref_sub.varm.keys():
        inf_aver = ref_sub.varm["means_per_cluster_mu_fg"][cols].copy()
    else:
        inf_aver = ref_sub.var[cols].copy()
    inf_aver.columns = factor_names

    # Stage 2: Spatial Cell2location NB mapping
    t_st0 = time.perf_counter()
    intersect = np.intersect1d(st_sub.var_names, inf_aver.index)
    st_sub = st_sub[:, intersect].copy()
    inf_aver = inf_aver.loc[intersect, :].copy()

    Cell2location.setup_anndata(adata=st_sub, batch_key=st_batch_key)
    mod_st = Cell2location(
        st_sub,
        cell_state_df=inf_aver,
        N_cells_per_location=float(n_cells_per_location),
        detection_alpha=float(detection_alpha),
    )
    mod_st.train(
        max_epochs=int(spatial_max_epochs),
        batch_size=None,
        train_size=1,
        accelerator=accelerator,
        enable_progress_bar=False,
    )
    st_post_bs = int(posterior_batch_size) if posterior_batch_size is not None else st_sub.n_obs
    st_sub = mod_st.export_posterior(
        st_sub,
        sample_kwargs={"num_samples": int(num_samples), "batch_size": st_post_bs},
    )
    spatial_train_sec = time.perf_counter() - t_st0
    elapsed_sec = time.perf_counter() - t0

    q05_df = _strip_prefix(st_sub.obsm["q05_cell_abundance_w_sf"], "q05cell_abundance_w_sf_")
    means_df = _strip_prefix(st_sub.obsm["means_cell_abundance_w_sf"], "meanscell_abundance_w_sf_")

    params_used = {
        "labels_key": labels_key,
        "ref_batch_key": ref_batch_key,
        "st_batch_key": st_batch_key,
        "n_ref_cells": int(ref_sub.n_obs),
        "n_spots": int(st_sub.n_obs),
        "n_shared_genes": int(len(intersect)),
        "n_cell_types": int(len(factor_names)),
        "cell_types": factor_names,
        "ref_max_epochs": int(ref_max_epochs),
        "spatial_max_epochs": int(spatial_max_epochs),
        "n_cells_per_location": float(n_cells_per_location),
        "detection_alpha": float(detection_alpha),
        "ref_batch_size": min(int(ref_batch_size), ref_sub.n_obs),
        "num_samples": int(num_samples),
        "posterior_batch_size": st_post_bs,
        "accelerator": accelerator,
        "num_threads": int(num_threads) if num_threads is not None else torch.get_num_threads(),
        "seed": int(seed),
        "ref_train_sec": round(ref_train_sec, 3),
        "spatial_train_sec": round(spatial_train_sec, 3),
        "elapsed_sec": round(elapsed_sec, 3),
        "cell2location_version": getattr(cell2location, "__version__", "unknown"),
        "scvi_version": getattr(scvi, "__version__", "unknown"),
        "torch_version": torch.__version__,
        "estimator": "cell2location.models.RegressionModel + Cell2location (NB spatial deconvolution)",
    }

    return {
        "q05_abundance": q05_df,
        "means_abundance": means_df,
        "inf_aver": inf_aver,
        "st_adata": st_sub,
        "params_used": params_used,
    }
