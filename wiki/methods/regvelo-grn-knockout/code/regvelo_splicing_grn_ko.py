"""Splicing-kinetics + prior GRN coupled in silico TF knockout via native RegVelo (PyTorch CUDA).

Outputs standard `perturbation-vector-field-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import os
import sys
import tempfile
from pathlib import Path
from typing import Any, Sequence

import anndata as ad
import numpy as np
import pandas as pd
import scanpy as sc
import scipy.sparse as sp
import scvelo as scv
import torch
import regvelo as rgv


BOUNDARY_NOTE = (
    "RegVelo couples splicing-kinetics ODEs with a prior TF-target GRN to simulate in silico "
    "regulatory weight knockout on velocity vector fields and latent time; requires genuine "
    "spliced/unspliced counts (velocyto/STARsolo) and experimental validation of fate predictions."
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


def _to_dense(mat: Any) -> np.ndarray:
    arr = mat.toarray() if sp.issparse(mat) else np.asarray(mat)
    return np.asarray(arr, dtype=np.float32)


def _extract_latent_time_shift(
    adata_wt: ad.AnnData,
    adata_ko: ad.AnnData,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Extract WT/KO mean latent time and delta = KO - WT; fail fast if required layers are missing."""
    if "latent_time_velovi" not in adata_wt.layers:
        raise ValueError(
            "RegVelo WT output missing required layer 'latent_time_velovi'; refusing silent zero fallback"
        )
    if "latent_time_regvelo" not in adata_ko.layers:
        raise ValueError(
            "RegVelo KO output missing required layer 'latent_time_regvelo'; refusing silent wt fallback"
        )
    wt_lt = np.mean(_to_dense(adata_wt.layers["latent_time_velovi"]), axis=1).astype(np.float64)
    ko_lt = np.mean(_to_dense(adata_ko.layers["latent_time_regvelo"]), axis=1).astype(np.float64)
    if not (np.isfinite(wt_lt).all() and np.isfinite(ko_lt).all()):
        raise ValueError("RegVelo latent_time layers contain NaN or Inf")
    return wt_lt, ko_lt, ko_lt - wt_lt


def _estimate_pseudotime_gradient(embed: np.ndarray, pseudotime: np.ndarray, k: int = 10) -> np.ndarray:
    """Estimate smooth local developmental gradient vector (gx, gy) on 2D embedding via kNN regression."""
    n = embed.shape[0]
    k_eff = min(max(3, int(k)), n - 1)
    grads = np.zeros((n, 2), dtype=np.float64)
    for i in range(n):
        diff = embed - embed[i]
        dists = np.sum(diff ** 2, axis=1)
        nbrs = np.argsort(dists, kind="mergesort")[1 : k_eff + 1]
        dx = diff[nbrs]
        dt = pseudotime[nbrs] - pseudotime[i]
        coef, *_ = np.linalg.lstsq(dx, dt, rcond=None)
        norm = float(np.linalg.norm(coef))
        grads[i] = coef / norm if norm > 1e-12 else 0.0
    return grads


def _load_spliced_adata(adata_input: ad.AnnData | str | Path) -> ad.AnnData:
    if isinstance(adata_input, ad.AnnData):
        adata = adata_input.copy()
    elif isinstance(adata_input, (str, Path)):
        p = Path(adata_input)
        if not p.is_file():
            raise FileNotFoundError(f"adata_input file not found: {p.name}")
        if p.suffix.lower() != ".h5ad":
            raise ValueError("RegVelo requires an AnnData (.h5ad) containing spliced and unspliced layers")
        adata = ad.read_h5ad(p)
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad path")

    if adata.n_obs < 10 or adata.n_vars < 5:
        raise ValueError("adata_input must have at least 10 cells and 5 genes")
    if adata.obs_names.has_duplicates:
        raise ValueError("adata_input contains duplicate cell identifiers")
    if adata.var_names.has_duplicates:
        raise ValueError("adata_input contains duplicate gene identifiers")
    if "spliced" not in adata.layers or "unspliced" not in adata.layers:
        raise ValueError("adata_input must contain both 'spliced' and 'unspliced' layers")

    S = _to_dense(adata.layers["spliced"])
    U = _to_dense(adata.layers["unspliced"])
    if not (np.isfinite(S).all() and np.isfinite(U).all()):
        raise ValueError("spliced/unspliced layers contain NaN or Inf")
    if (S < 0).any() or (U < 0).any():
        raise ValueError("spliced/unspliced layers must be non-negative")
    if np.allclose(S, U, atol=1e-8, rtol=1e-6):
        raise ValueError("spliced and unspliced layers are identical; refusing duplicated total counts")

    # Canonical alphabetical ordering guarantees strict cell/gene shuffle invariance
    cell_ord = sorted(adata.obs_names.astype(str).tolist())
    gene_ord = sorted(adata.var_names.astype(str).tolist())
    adata = adata[cell_ord, gene_ord].copy()
    return adata


def run_regvelo_splicing_grn_ko(
    adata_input: ad.AnnData | str | Path,
    prior_grn: pd.DataFrame | np.ndarray | str | Path,
    regulators: Sequence[str],
    ko_tf: str,
    out_dir: str | Path,
    *,
    cell_type_col: str = "cell_type",
    embedding_key: str = "X_umap",
    pseudotime_col: str | None = "pseudotime",
    effects: float = 0.0,
    max_epochs: int = 1500,
    lr: float = 0.01,
    lam: float = 1.0,
    lam2: float = 0.0,
    soft_constraint: bool = True,
    n_samples: int = 30,
    batch_size: int = 256,
    n_pcs: int = 30,
    n_neighbors: int = 30,
    seed: int = 42,
) -> dict[str, Any]:
    """Fit native RegVelo ODE+GRN model, perform in silico TF knockout, and export perturbation-vector-field-table."""
    if not isinstance(ko_tf, str) or not ko_tf.strip():
        raise ValueError("ko_tf must be a non-empty TF gene symbol")
    ko_tf = ko_tf.strip()
    if int(max_epochs) < 1:
        raise ValueError("max_epochs must be >= 1")
    if int(n_samples) < 1:
        raise ValueError("n_samples must be >= 1")
    if float(effects) < 0.0:
        raise ValueError("effects must be >= 0.0 (0.0 represents complete TF knockout)")

    adata = _load_spliced_adata(adata_input)
    genes = adata.var_names.astype(str).tolist()
    gene_set = set(genes)

    reg_list = sorted({str(r).strip() for r in regulators if str(r).strip()})
    if not reg_list:
        raise ValueError("regulators must be a non-empty sequence of TF gene symbols")
    missing_regs = [r for r in reg_list if r not in gene_set]
    if missing_regs:
        raise ValueError(f"regulators not found in adata genes: {missing_regs[:5]}")
    if ko_tf not in set(reg_list):
        raise ValueError(f"ko_tf '{ko_tf}' must be present in regulators")

    # Load and align prior GRN matrix (genes x genes, target rows x regulator cols)
    if isinstance(prior_grn, (str, Path)):
        p = Path(prior_grn)
        if not p.is_file():
            raise FileNotFoundError(f"prior_grn file not found: {p.name}")
        sep = "\t" if p.suffix.lower() in {".tsv", ".txt"} else ","
        grn_df = pd.read_csv(p, sep=sep, index_col=0)
    elif isinstance(prior_grn, pd.DataFrame):
        grn_df = prior_grn.copy()
    elif isinstance(prior_grn, np.ndarray):
        if prior_grn.shape != (len(genes), len(genes)):
            raise ValueError(f"prior_grn ndarray shape {prior_grn.shape} must match ({len(genes)}, {len(genes)})")
        grn_df = pd.DataFrame(prior_grn, index=genes, columns=genes)
    else:
        raise TypeError("prior_grn must be a DataFrame, ndarray, or CSV/TSV path")

    grn_df.index = grn_df.index.astype(str)
    grn_df.columns = grn_df.columns.astype(str)
    overlap_rows = set(grn_df.index) & gene_set
    overlap_cols = set(grn_df.columns) & gene_set
    if not overlap_rows or not overlap_cols:
        raise ValueError("Zero gene overlap between prior_grn and adata var_names")

    W_df = grn_df.reindex(index=genes, columns=genes, fill_value=0.0).apply(pd.to_numeric, errors="raise")
    W_mat = W_df.to_numpy(dtype=np.float32)
    if not np.isfinite(W_mat).all():
        raise ValueError("prior_grn contains NaN or Inf values")

    # Deterministic seeds across numpy, torch & lightning
    np.random.seed(int(seed))
    torch.manual_seed(int(seed))
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(int(seed))

    n_pcs_eff = min(int(n_pcs), adata.n_obs - 1, adata.n_vars - 1)
    n_nbr_eff = min(int(n_neighbors), max(3, adata.n_obs - 1))
    batch_eff = min(int(batch_size), adata.n_obs)

    adata.X = _to_dense(adata.layers["spliced"]).copy()
    if "X_pca" not in adata.obsm:
        sc.pp.pca(adata, n_comps=n_pcs_eff, random_state=int(seed))
    if "neighbors" not in adata.uns:
        sc.pp.neighbors(adata, n_neighbors=n_nbr_eff, n_pcs=n_pcs_eff, random_state=int(seed))
    if embedding_key not in adata.obsm:
        sc.tl.umap(adata, random_state=int(seed))
        embedding_key_eff = "X_umap"
    else:
        embedding_key_eff = embedding_key

    embed_xy = np.asarray(adata.obsm[embedding_key_eff], dtype=np.float64)[:, :2]
    if not np.isfinite(embed_xy).all():
        raise ValueError(f"Embedding '{embedding_key_eff}' contains NaN or Inf")

    scv.pp.moments(adata, n_pcs=n_pcs_eff, n_neighbors=n_nbr_eff)
    adata.uns["skeleton"] = pd.DataFrame(W_mat, index=genes, columns=genes)
    adata.var["TF"] = [g in set(reg_list) for g in genes]

    # Fit native RegVelo REGVELOVI model
    rgv.REGVELOVI.setup_anndata(adata, spliced_layer="Ms", unspliced_layer="Mu")
    model = rgv.REGVELOVI(
        adata,
        W=torch.tensor(W_mat, dtype=torch.float32),
        regulators=reg_list,
        soft_constraint=bool(soft_constraint),
        lam=float(lam),
        lam2=float(lam2),
    )
    accel = "gpu" if torch.cuda.is_available() else "cpu"
    model.train(max_epochs=int(max_epochs), lr=float(lr), batch_size=batch_eff, accelerator=accel)
    rgv.tl.set_output(adata, model, n_samples=int(n_samples), batch_size=batch_eff)

    # Compute WT 2D velocity embedding
    basis_name = embedding_key_eff[2:] if embedding_key_eff.startswith("X_") else embedding_key_eff
    scv.tl.velocity_graph(adata, vkey="velocity", xkey="Ms", n_jobs=1, show_progress_bar=False)
    scv.tl.velocity_embedding(adata, basis=basis_name, vkey="velocity")
    v_wt_2d = np.nan_to_num(np.asarray(adata.obsm[f"velocity_{basis_name}"], dtype=np.float64)[:, :2], nan=0.0)
    if "latent_time_velovi" not in adata.layers:
        raise ValueError(
            "RegVelo WT output missing required layer 'latent_time_velovi'; refusing silent zero fallback"
        )

    # Save freshly trained model to local temp dir & execute native in_silico_block_simulation
    prev_env = os.environ.get("TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD")
    os.environ["TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD"] = "1"
    try:
        with tempfile.TemporaryDirectory(prefix="regvelo_ko_") as tmp_dir:
            model.save(tmp_dir, overwrite=True)
            adata_ko, _ = rgv.tl.in_silico_block_simulation(
                model=tmp_dir,
                adata=adata,
                TF=ko_tf,
                effects=float(effects),
                n_samples=int(n_samples),
                batch_size=batch_eff,
            )
    finally:
        if prev_env is None:
            os.environ.pop("TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD", None)
        else:
            os.environ["TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD"] = prev_env

    scv.tl.velocity_graph(adata_ko, vkey="velocity", xkey="Ms", n_jobs=1, show_progress_bar=False)
    scv.tl.velocity_embedding(adata_ko, basis=basis_name, vkey="velocity")
    v_ko_2d = np.nan_to_num(np.asarray(adata_ko.obsm[f"velocity_{basis_name}"], dtype=np.float64)[:, :2], nan=0.0)

    # Perturbation vector field = KO velocity minus WT velocity in identical 2D embedding space
    delta_2d = v_ko_2d - v_wt_2d
    wt_lt, _ko_lt, fate_delta = _extract_latent_time_shift(adata, adata_ko)

    # Reference pseudotime and inner product (Perturbation Score)
    if pseudotime_col and pseudotime_col in adata.obs.columns:
        pt = pd.to_numeric(adata.obs[pseudotime_col], errors="raise").to_numpy(dtype=np.float64)
    else:
        pt = wt_lt
    pt_grad = _estimate_pseudotime_gradient(embed_xy, pt, k=min(10, adata.n_obs - 1))
    inner_prod = np.sum(delta_2d * pt_grad, axis=1)

    ct_vals = (
        adata.obs[cell_type_col].astype(str).tolist()
        if cell_type_col in adata.obs.columns
        else ["WT_cell"] * adata.n_obs
    )

    df = pd.DataFrame(
        {
            "cell_id": adata.obs_names.astype(str).tolist(),
            "perturbation": [f"{ko_tf}_KO"] * adata.n_obs,
            "cell_type": ct_vals,
            "embed_1": embed_xy[:, 0],
            "embed_2": embed_xy[:, 1],
            "delta_1": delta_2d[:, 0],
            "delta_2": delta_2d[:, 1],
            "pseudotime": pt,
            "inner_product": inner_prod,
            "fate_prob_delta": fate_delta,
            "method_id": ["regvelo-splicing-grn-ko"] * adata.n_obs,
        },
        columns=OUTPUT_COLUMNS,
    )
    df = df.sort_values(by=["cell_id"], kind="mergesort").reset_index(drop=True)

    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    tsv_path = out_path / "perturbation_vector_field.tsv"
    csv_path = out_path / "perturbation_vector_field.csv"
    df.to_csv(tsv_path, sep="\t", index=False, float_format="%.12g", lineterminator="\n")
    df.to_csv(csv_path, sep=",", index=False, float_format="%.12g", lineterminator="\n")

    params: dict[str, Any] = {
        "estimator": "RegVelo coupled splicing-kinetics Neural-ODE + prior TF-target GRN with in silico TF regulatory block simulation and 2D velocity shift projection",
        "estimator_scope": "Mechanistic splicing-GRN perturbation vector field and latent-time shift estimation; requires genuine spliced/unspliced counts",
        "ko_tf": ko_tf,
        "effects": float(effects),
        "max_epochs": int(max_epochs),
        "lr": float(lr),
        "lam": float(lam),
        "lam2": float(lam2),
        "soft_constraint": bool(soft_constraint),
        "n_samples": int(n_samples),
        "batch_size_requested": int(batch_size),
        "batch_size_effective": int(batch_eff),
        "n_pcs_effective": int(n_pcs_eff),
        "n_neighbors_effective": int(n_nbr_eff),
        "accelerator": accel,
        "cuda_available": bool(torch.cuda.is_available()),
        "seed": int(seed),
        "n_cells_input": int(adata.n_obs),
        "n_cells_effective": int(len(df)),
        "n_genes_input": int(adata.n_vars),
        "n_genes_effective": int(len(genes)),
        "n_regulators_effective": int(len(reg_list)),
        "n_prior_grn_nonzero_edges": int(np.count_nonzero(W_mat)),
        "python_version": sys.version.splitlines()[0],
        "torch_version": torch.__version__,
        "regvelo_version": _pkg_version("regvelo"),
        "fate_metric": "latent_time_shift_ko_minus_wt",
        "scvelo_version": scv.__version__,
        "boundary_note": BOUNDARY_NOTE,
    }
    params_path = out_path / "params_used.json"
    _write_json(params, params_path)

    return {
        "table": df,
        "tsv_path": tsv_path,
        "csv_path": csv_path,
        "params_used_path": params_path,
        "params": params,
    }


__all__ = ["run_regvelo_splicing_grn_ko", "_extract_latent_time_shift", "OUTPUT_COLUMNS", "BOUNDARY_NOTE"]
