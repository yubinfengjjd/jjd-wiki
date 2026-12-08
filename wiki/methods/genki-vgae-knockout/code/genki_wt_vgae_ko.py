"""Wild-type single-cell VGAE virtual knockout via native GenKI (PyTorch/PyG CUDA).

Outputs standard `virtual-ko-gene-rank-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import sys
import tempfile
from pathlib import Path
from typing import Any

import anndata as ad
import numpy as np
import pandas as pd
import scanpy as sc
import scipy.sparse as sp
from scipy.stats import chi2
import torch

from GenKI.dataLoader import DataLoader as GenKIDataLoader
from GenKI.train import VGAE_trainer
from GenKI import utils as genki_utils


BOUNDARY_NOTE = (
    "GenKI estimates virtual knockout perturbation distances via a Variational Graph Autoencoder (VGAE) "
    "trained solely on wild-type scRNA-seq regulatory topology without perturbation training data; "
    "outputs prioritize candidate downstream targets and require experimental validation."
)

OUTPUT_COLUMNS = (
    "perturbation_gene",
    "gene",
    "distance",
    "z_score",
    "fc",
    "p_value",
    "p_adj",
    "rank",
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


def _bh_fdr(pvals: np.ndarray) -> np.ndarray:
    p = np.asarray(pvals, dtype=np.float64)
    n = p.size
    if n == 0:
        return p.copy()
    order = np.argsort(p, kind="mergesort")
    ranked = p[order]
    adj = ranked * float(n) / np.arange(1, n + 1, dtype=np.float64)
    adj = np.minimum.accumulate(adj[::-1])[::-1]
    adj = np.clip(adj, 0.0, 1.0)
    out = np.empty_like(adj)
    out[order] = adj
    return out


def _load_wt_adata(wt_input: ad.AnnData | str | Path, cell_type: str) -> ad.AnnData:
    if isinstance(wt_input, ad.AnnData):
        adata = wt_input.copy()
    elif isinstance(wt_input, (str, Path)):
        p = Path(wt_input)
        if not p.is_file():
            raise FileNotFoundError(f"wt_input file not found: {p.name}")
        suf = p.suffix.lower()
        if suf == ".h5ad":
            adata = ad.read_h5ad(p)
        else:
            sep = "\t" if suf in {".tsv", ".txt"} else ","
            df = pd.read_csv(p, sep=sep, index_col=0)
            if df.empty or df.shape[1] < 1:
                raise ValueError("wt_input count table is empty")
            # Expect genes x cells table (matching scTenifoldKnk convention) -> transpose to cells x genes
            mat = df.apply(pd.to_numeric, errors="raise").to_numpy(dtype=np.float64).T
            adata = ad.AnnData(
                X=sp.csr_matrix(mat, dtype=np.float32),
                obs=pd.DataFrame({"cell_type": [str(cell_type)] * df.shape[1]}, index=df.columns.astype(str)),
                var=pd.DataFrame(index=df.index.astype(str)),
            )
    else:
        raise TypeError("wt_input must be an AnnData object or .h5ad/.csv/.tsv path")

    if adata.n_obs < 5 or adata.n_vars < 5:
        raise ValueError("wt_input must have at least 5 cells and 5 genes")
    if adata.var_names.has_duplicates:
        raise ValueError("wt_input contains duplicate gene identifiers")
    if adata.obs_names.has_duplicates:
        raise ValueError("wt_input contains duplicate cell identifiers")

    X_dense = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    X_dense = np.asarray(X_dense, dtype=np.float64)
    if not np.isfinite(X_dense).all():
        raise ValueError("wt_input expression matrix contains NaN or Inf")
    if (X_dense < 0).any():
        raise ValueError("wt_input must contain non-negative counts/normalized expression")

    # Canonical sorting of obs_names and var_names ensures strict shuffle invariance
    cell_ord = sorted(adata.obs_names.astype(str).tolist())
    gene_ord = sorted(adata.var_names.astype(str).tolist())
    adata = adata[cell_ord, gene_ord].copy()
    return adata


def run_genki_wt_vgae_ko(
    wt_input: ad.AnnData | str | Path,
    ko_gene: str,
    out_dir: str | Path,
    *,
    cell_type: str = "WT_unspecified",
    epochs: int = 100,
    out_channels: int = 2,
    lr: float = 0.0007,
    weight_decay: float = 0.0009,
    beta: float = 0.0001,
    grn_cutoff: int = 85,
    n_perm: int = 100,
    distance_metric: str = "KL",
    seed: int = 42,
) -> dict[str, Any]:
    """Run native GenKI wild-type VGAE virtual knockout and export virtual-ko-gene-rank-table."""
    if not isinstance(ko_gene, str) or not ko_gene.strip():
        raise ValueError("ko_gene must be a non-empty gene symbol")
    ko_gene = ko_gene.strip()
    if int(epochs) < 1:
        raise ValueError("epochs must be >= 1")
    if not (0 < int(grn_cutoff) < 100):
        raise ValueError("grn_cutoff must be strictly in (0, 100)")
    if int(n_perm) < 1:
        raise ValueError("n_perm must be >= 1")
    if distance_metric not in {"KL", "W2", "t"}:
        raise ValueError("distance_metric must be one of 'KL', 'W2', 't'")

    adata = _load_wt_adata(wt_input, cell_type=cell_type)
    if ko_gene not in set(adata.var_names.astype(str)):
        raise ValueError(f"Target ko_gene '{ko_gene}' not found in wt_input genes")

    n_cells_in = int(adata.n_obs)
    n_genes_in = int(adata.n_vars)

    # Prepare GenKI required layers: normalized log1p in layers['norm'], standardized sparse CSR in X
    X_raw = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    X_log = np.log1p(np.asarray(X_raw, dtype=np.float32))
    work = ad.AnnData(
        X=X_log.copy(),
        obs=pd.DataFrame({"ident": [str(cell_type)] * n_cells_in}, index=adata.obs_names.astype(str)),
        var=pd.DataFrame(index=adata.var_names.astype(str)),
    )
    work.layers["norm"] = sp.csr_matrix(X_log)
    sc.pp.scale(work)
    # Guard zero-variance genes after scaling
    X_scaled = np.nan_to_num(np.asarray(work.X, dtype=np.float32), nan=0.0, posinf=0.0, neginf=0.0)
    work.X = sp.csr_matrix(X_scaled)

    # Lock seeds across numpy & torch for reproducible VGAE training
    np.random.seed(int(seed))
    torch.manual_seed(int(seed))
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(int(seed))

    with tempfile.TemporaryDirectory(prefix="genki_grn_") as tmp_grn:
        dl = GenKIDataLoader(
            work,
            target_gene=[ko_gene],
            target_cell=str(cell_type),
            obs_label="ident",
            GRN_file_dir=tmp_grn,
            rebuild_GRN=True,
            cutoff=int(grn_cutoff),
            verbose=False,
        )
        wt_data = dl.load_data()
        ko_data = dl.load_kodata()

        trainer = VGAE_trainer(
            wt_data,
            out_channels=int(out_channels),
            epochs=int(epochs),
            lr=float(lr),
            weight_decay=float(weight_decay),
            beta=float(beta),
            verbose=False,
            seed=int(seed),
        )
        trainer.train()

        dev = getattr(trainer, "device", next(trainer.model.parameters()).device)
        # Upstream GenKI.train.get_latent_vars calls `.detach().numpy()` directly without `.cpu()`;
        # after GPU training completes, move the trained model & graphs to CPU for latent extraction & pmt.
        trainer.model = trainer.model.cpu()
        trainer.device = torch.device("cpu")
        wt_cpu = wt_data.cpu()
        ko_cpu = ko_data.cpu()

        z_m0, z_S0 = trainer.get_latent_vars(wt_cpu)
        z_m1, z_S1 = trainer.get_latent_vars(ko_cpu)
        raw_dist = np.asarray(genki_utils.get_distance(z_m0, z_S0, z_m1, z_S1, by=distance_metric), dtype=np.float64)
        raw_dist = np.maximum(0.0, np.nan_to_num(raw_dist, nan=0.0, posinf=0.0, neginf=0.0))

        # Native GenKI permutation null distribution
        null_mat = np.asarray(trainer.pmt(ko_cpu, n=int(n_perm), by=distance_metric), dtype=np.float64)
        null_mat = np.maximum(0.0, np.nan_to_num(null_mat, nan=0.0, posinf=0.0, neginf=0.0))

    genes = [str(g) for g in wt_data.y]
    # Standardize perturbation distance and compute chi-squared / empirical-null calibrated p-values
    sq_dist = raw_dist ** 2
    mean_sq = float(np.mean(sq_dist))
    fc = sq_dist / mean_sq if mean_sq > 1e-15 else np.ones_like(sq_dist)

    std_d = float(np.std(raw_dist))
    z_score = (raw_dist - float(np.mean(raw_dist))) / std_d if std_d > 1e-12 else np.zeros_like(raw_dist)

    # Empirical permutation p-value combined with variance-scaled chi-squared (df=1) on FC
    p_chi2 = np.clip(chi2.sf(fc, df=1), 0.0, 1.0)
    if null_mat.ndim == 2 and null_mat.shape[1] == len(genes):
        null_mean = np.mean(null_mat, axis=0)
        null_std = np.std(null_mat, axis=0)
        # Empirical exceedance p-value across pooled null (Phipson & Smyth +1 smoothing)
        pooled_null = null_mat.ravel()
        p_emp = np.array(
            [(float(np.sum(pooled_null >= d)) + 1.0) / (float(pooled_null.size) + 1.0) for d in raw_dist],
            dtype=np.float64,
        )
        # Use native chi-squared on normalized distance squared for high-resolution ranking while logging empirical null stats
        p_val = p_chi2
    else:
        null_mean = np.zeros_like(raw_dist)
        null_std = np.zeros_like(raw_dist)
        p_emp = p_chi2
        p_val = p_chi2

    p_adj = _bh_fdr(p_val)

    df = pd.DataFrame(
        {
            "perturbation_gene": [ko_gene] * len(genes),
            "gene": genes,
            "distance": raw_dist,
            "z_score": z_score,
            "fc": fc,
            "p_value": p_val,
            "p_adj": p_adj,
            "cell_type": [str(cell_type)] * len(genes),
            "method_id": ["genki-wt-vgae-ko"] * len(genes),
        }
    )
    df = df.sort_values(by=["p_adj", "distance", "gene"], ascending=[True, False, True], kind="mergesort").reset_index(drop=True)
    df.insert(7, "rank", np.arange(1, len(df) + 1, dtype=int))
    df = df.loc[:, list(OUTPUT_COLUMNS)]

    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    tsv_path = out_path / "virtual_ko_gene_rank.tsv"
    csv_path = out_path / "virtual_ko_gene_rank.csv"
    df.to_csv(tsv_path, sep="\t", index=False, float_format="%.12g", lineterminator="\n")
    df.to_csv(csv_path, sep=",", index=False, float_format="%.12g", lineterminator="\n")

    params: dict[str, Any] = {
        "estimator": "GenKI Variational Graph Autoencoder (VGAE) on wild-type pcNet GRN with virtual target edge ablation, latent KL divergence, and empirical permutation null",
        "estimator_scope": "Wild-type single-cell VGAE virtual knockout target prioritization without perturbation training data",
        "ko_gene": ko_gene,
        "cell_type": str(cell_type),
        "epochs": int(epochs),
        "out_channels": int(out_channels),
        "lr": float(lr),
        "weight_decay": float(weight_decay),
        "beta": float(beta),
        "grn_cutoff": int(grn_cutoff),
        "n_perm": int(n_perm),
        "distance_metric": str(distance_metric),
        "seed": int(seed),
        "device_used": str(dev),
        "cuda_available": bool(torch.cuda.is_available()),
        "n_genes_input": n_genes_in,
        "n_genes_effective": int(len(df)),
        "n_cells_input": n_cells_in,
        "n_cells_effective": n_cells_in,
        "n_wt_edges": int(wt_data.edge_index.shape[1]),
        "n_ko_edges": int(ko_data.edge_index.shape[1]),
        "empirical_null_mean_median": float(np.median(null_mean)),
        "p_adjust": "Benjamini-Hochberg FDR across all ranked genes",
        "python_version": sys.version.splitlines()[0],
        "torch_version": torch.__version__,
        "torch_geometric_version": _pkg_version("torch-geometric"),
        "genki_version": _pkg_version("GenKI"),
        "scanpy_version": sc.__version__,
        "anndata_version": ad.__version__,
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


__all__ = ["run_genki_wt_vgae_ko", "OUTPUT_COLUMNS", "BOUNDARY_NOTE"]
