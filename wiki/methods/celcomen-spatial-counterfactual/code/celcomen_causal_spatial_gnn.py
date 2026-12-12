"""Spatial counterfactual perturbation and niche communication remodeling via native Celcomen (PyG CUDA).

Trains native `celcomen` (GCNConv intercellular G2G + Linear intracellular G2G_intra under Mean Field Theory
partition function) and simulates localized spatial counterfactual knockouts via native `simcomen`,
outputting standard `spatial-perturbation-comm-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import math
import sys
import tempfile
from pathlib import Path
from typing import Any, Sequence

import anndata as ad
import numpy as np
import pandas as pd
import scipy.sparse as sp
import torch
import torch_geometric
from sklearn.neighbors import kneighbors_graph

from celcomen.datareaders.datareader import get_dataset_loaders
from celcomen.models.celcomen import celcomen as CelcomenModel
from celcomen.models.simcomen import simcomen as SimcomenModel
from celcomen.training_plan.train import train as celcomen_train
from celcomen.utils.helpers import calc_gex, calc_sphex, normalize_g2g


BOUNDARY_NOTE = (
    "Celcomen disentangles intercellular (GCNConv) and intracellular (Linear) gene-gene interactions "
    "under a Mean Field Theory energy model and simulates localized spatial counterfactual knockouts "
    "via simcomen; predicted spatial deltas and permutation BH-FDR reflect energy-based counterfactual "
    "remodeling under the fitted spatial graph rather than direct wet-lab perturbation measurements."
)

OUTPUT_COLUMNS = (
    "spot_or_cell_id",
    "perturbation",
    "source_cell_type",
    "target_cell_type",
    "spatial_x",
    "spatial_y",
    "feature_or_lr",
    "baseline_score",
    "perturbed_score",
    "delta_score",
    "p_adj",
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


def _bh_adjust(pvals: np.ndarray) -> np.ndarray:
    p = np.asarray(pvals, dtype=np.float64)
    n = p.size
    if n == 0:
        return p.copy()
    order = np.argsort(p, kind="mergesort")
    ranked = p[order]
    adj = ranked * n / np.arange(1, n + 1, dtype=np.float64)
    adj = np.minimum.accumulate(adj[::-1])[::-1]
    adj = np.clip(adj, 0.0, 1.0)
    out = np.empty_like(adj)
    out[order] = adj
    return out


def _load_spatial_adata(
    adata_input: ad.AnnData | str | Path,
    *,
    cell_type_col: str,
    sample_col: str,
    spatial_key: str,
) -> ad.AnnData:
    if isinstance(adata_input, ad.AnnData):
        adata = adata_input.copy()
    elif isinstance(adata_input, (str, Path)):
        p = Path(adata_input)
        if not p.is_file():
            raise FileNotFoundError(f"adata_input file not found: {p.name}")
        if p.suffix.lower() != ".h5ad":
            raise ValueError("Spatial adata_input path must be a .h5ad file containing obsm[spatial_key]")
        adata = ad.read_h5ad(p)
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad path")

    if adata.n_obs < 8 or adata.n_vars < 4:
        raise ValueError("adata_input must have at least 8 spatial spots/cells and 4 genes")
    if adata.obs_names.has_duplicates:
        raise ValueError("adata_input contains duplicate spot/cell identifiers")
    if adata.var_names.has_duplicates:
        raise ValueError("adata_input contains duplicate gene identifiers")
    if cell_type_col not in adata.obs.columns:
        raise ValueError(f"adata.obs missing required cell_type_col '{cell_type_col}'")
    if spatial_key not in adata.obsm:
        raise ValueError(f"adata.obsm missing required spatial_key '{spatial_key}'")

    coords = np.asarray(adata.obsm[spatial_key], dtype=np.float64)
    if coords.ndim != 2 or coords.shape[0] != adata.n_obs or coords.shape[1] < 2:
        raise ValueError(f"adata.obsm['{spatial_key}'] must have shape (n_obs, >=2)")
    if not np.isfinite(coords[:, :2]).all():
        raise ValueError("Spatial coordinates contain NaN or Inf values")

    X = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    X = np.asarray(X, dtype=np.float32)
    if not np.isfinite(X).all():
        raise ValueError("Expression matrix contains NaN or Inf values")
    if float(X.min()) < 0.0:
        raise ValueError("Expression matrix must be non-negative")
    row_norms = np.linalg.norm(X, axis=1)
    if np.any(row_norms <= 0.0):
        raise ValueError("Every spatial spot/cell must have strictly positive expression norm for Celcomen")

    if sample_col not in adata.obs.columns:
        adata.obs[sample_col] = "slice_0"

    # Canonical lexicographic ordering for deterministic shuffle invariance
    obs_order = np.argsort(adata.obs_names.astype(str).to_numpy(), kind="mergesort")
    var_order = np.argsort(adata.var_names.astype(str).to_numpy(), kind="mergesort")
    adata = adata[obs_order, var_order].copy()
    X_ord = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    adata.X = sp.csr_matrix(np.asarray(X_ord, dtype=np.float32))
    return adata


def run_celcomen_causal_spatial_gnn(
    adata_input: ad.AnnData | str | Path,
    ko_gene: str,
    out_dir: str | Path,
    *,
    source_cell_type: str | None = None,
    lr_pairs: Sequence[tuple[str, str]] | None = None,
    cell_type_col: str = "cell_type",
    sample_col: str = "sample",
    spatial_key: str = "spatial",
    n_neighbors: int = 6,
    neighbor_distance: float = 50.0,
    train_epochs: int = 200,
    train_lr: float = 1e-1,
    sim_epochs: int = 50,
    sim_lr: float = 1e-3,
    zmft_scalar: float = 1e-1,
    n_perm: int = 100,
    seed: int = 42,
    device: str | None = None,
    method_id: str = "celcomen-causal-spatial-gnn",
) -> dict[str, Any]:
    """Run native Celcomen spatial causal GNN + simcomen counterfactual knockout.

    Production defaults: train_epochs=200, train_lr=0.1, sim_epochs=50, sim_lr=1e-3,
    n_neighbors=6, zmft_scalar=0.1, n_perm=100, seed=42.
    """
    if train_epochs < 1 or sim_epochs < 1:
        raise ValueError("train_epochs and sim_epochs must be >= 1")
    if n_neighbors < 1:
        raise ValueError("n_neighbors must be >= 1")
    if neighbor_distance <= 0.0 or not math.isfinite(neighbor_distance):
        raise ValueError("neighbor_distance must be finite and > 0")
    if n_perm < 10:
        raise ValueError("n_perm must be >= 10 for spatial permutation p_adj")

    adata = _load_spatial_adata(
        adata_input,
        cell_type_col=cell_type_col,
        sample_col=sample_col,
        spatial_key=spatial_key,
    )
    n_spots_input = int(adata.n_obs)
    n_genes_input = int(adata.n_vars)

    if n_neighbors >= adata.n_obs:
        raise ValueError(f"n_neighbors ({n_neighbors}) must be < n_spots ({adata.n_obs})")

    genes = adata.var_names.astype(str).tolist()
    if ko_gene not in genes:
        raise ValueError(f"ko_gene '{ko_gene}' not found in input gene symbols")
    ko_idx = genes.index(ko_gene)

    cell_types = adata.obs[cell_type_col].astype(str).to_numpy()
    unique_cts = sorted(set(cell_types.tolist()))
    if source_cell_type is not None:
        if source_cell_type not in unique_cts:
            raise ValueError(f"source_cell_type '{source_cell_type}' not found in '{cell_type_col}'")
        perturbed_mask = cell_types == source_cell_type
        pert_source_label = source_cell_type
    else:
        expr_ko = np.asarray(adata.X[:, ko_idx].toarray()).ravel()
        positive = expr_ko > 0.0
        if not np.any(positive):
            raise ValueError(f"ko_gene '{ko_gene}' has zero expression across all spots")
        perturbed_mask = expr_ko >= float(np.median(expr_ko[positive]))
        pert_source_label = sorted(set(cell_types[perturbed_mask].tolist()))[0]

    if not np.any(perturbed_mask):
        raise ValueError("No spatial spots matched the perturbation target mask")

    if lr_pairs is not None:
        resolved_pairs: list[tuple[str, str]] = []
        for lig, rec in lr_pairs:
            if lig not in genes or rec not in genes:
                raise ValueError(f"LR pair ({lig}, {rec}) references gene missing from input data")
            resolved_pairs.append((str(lig), str(rec)))
        if not resolved_pairs:
            raise ValueError("lr_pairs cannot be empty when explicitly provided")
    else:
        resolved_pairs = [(ko_gene, g) for g in genes if g != ko_gene][:4]
        if not resolved_pairs:
            raise ValueError("Unable to construct response features from input genes")

    dev = device or ("cuda" if torch.cuda.is_available() else "cpu")
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)

    # 1) Native Celcomen DataLoader + Model training on spatial kNN graph
    with tempfile.TemporaryDirectory() as td:
        h5_path = Path(td) / "celcomen_spatial.h5ad"
        adata_loader = adata.copy()
        if spatial_key != "spatial":
            adata_loader.obsm["spatial"] = np.asarray(adata.obsm[spatial_key], dtype=np.float32)[:, :2]
        adata_loader.write_h5ad(h5_path)
        loader = get_dataset_loaders(
            str(h5_path),
            sample_id_name=sample_col,
            n_neighbors=int(n_neighbors),
            distance=float(neighbor_distance),
            device=dev,
            verbose=False,
        )
        model = CelcomenModel(
            input_dim=n_genes_input,
            output_dim=n_genes_input,
            n_neighbors=int(n_neighbors),
            seed=int(seed),
        )
        rng = np.random.default_rng(seed)
        init_g2g = rng.uniform(0.05, 1.0, size=(n_genes_input, n_genes_input)).astype(np.float32)
        init_g2g = normalize_g2g((init_g2g + init_g2g.T) / 2.0)
        model.set_g2g(torch.from_numpy(init_g2g.copy()))
        model.set_g2g_intra(torch.from_numpy(init_g2g.copy()))
        model.to(dev)
        train_losses = celcomen_train(
            int(train_epochs),
            float(train_lr),
            model,
            loader,
            zmft_scalar=float(zmft_scalar),
            seed=int(seed),
            device=dev,
            verbose=False,
        )

    learned_g2g = model.conv1.lin.weight.detach().clone().to(dev)
    learned_g2g_intra = model.lin.weight.detach().clone().to(dev)

    # 2) Native simcomen counterfactual spatial perturbation
    coords = np.asarray(adata.obsm[spatial_key], dtype=np.float64)[:, :2]
    knn = kneighbors_graph(coords, n_neighbors=int(n_neighbors), include_self=False)
    coo = knn.tocoo()
    edge_index = torch.tensor(np.vstack([coo.row, coo.col]), dtype=torch.long, device=dev)

    X_dense = np.asarray(adata.X.toarray(), dtype=np.float32)
    expr_t = torch.from_numpy(X_dense)
    norms = torch.sqrt(torch.pow(expr_t, 2).sum(dim=1, keepdim=True))
    base_expr = (expr_t / norms).to(dev)

    # Apply localized knockout on target spots before counterfactual energy relaxation
    ko_init = X_dense.copy()
    ko_init[perturbed_mask, ko_idx] = 0.0
    ko_norms = np.linalg.norm(ko_init, axis=1, keepdims=True)
    if np.any(ko_norms <= 0.0):
        raise ValueError("Knocking out ko_gene left at least one spot with zero total expression norm")
    ko_normed = torch.from_numpy((ko_init / ko_norms).astype(np.float32)).to(dev)

    sim_model = SimcomenModel(
        input_dim=n_genes_input,
        output_dim=n_genes_input,
        n_neighbors=int(n_neighbors),
        seed=int(seed),
    )
    sim_model.set_g2g(learned_g2g)
    sim_model.set_g2g_intra(learned_g2g_intra)
    sim_model.to(dev)
    # Initialize counterfactual spherical coordinates from the localized KO state (clamp interior for stability)
    ko_safe = torch.clamp(ko_normed, min=1e-4)
    ko_safe = ko_safe / torch.linalg.norm(ko_safe, dim=1, keepdim=True)
    init_sphex = calc_sphex(ko_safe.cpu()).to(dev)
    sim_model.set_sphex(init_sphex)

    opt = torch.optim.SGD([sim_model.sphex], lr=float(sim_lr), momentum=0.0)
    sim_losses: list[float] = []
    for _ in range(int(sim_epochs)):
        opt.zero_grad()
        msg, msg_intra, log_z_mft = sim_model(edge_index, 1)
        loss = -(
            -log_z_mft
            + float(zmft_scalar) * torch.trace(torch.mm(msg, torch.t(sim_model.gex)))
            + float(zmft_scalar) * torch.trace(torch.mm(msg_intra, torch.t(sim_model.gex)))
        )
        loss.backward()
        opt.step()
        sim_losses.append(float(loss.detach().cpu().item()))

    with torch.no_grad():
        cf_expr = calc_gex(sim_model.sphex.detach().cpu()).numpy().astype(np.float64)
        base_np = base_expr.detach().cpu().numpy().astype(np.float64)
        # Re-impose hard KO constraint on perturbed spots for ko_gene
        cf_expr[perturbed_mask, ko_idx] = 0.0
        cf_expr = np.clip(cf_expr, 0.0, None)

        # Intercellular message magnitude under learned GCNConv g2g
        g2g_np = learned_g2g.detach().cpu().numpy().astype(np.float64)

    # Build row-normalized spatial adjacency matrix (only neighbor-to-spot paracrine interactions)
    adj = knn.toarray().astype(np.float64)
    deg = np.maximum(adj.sum(axis=1, keepdims=True), 1.0)
    adj_norm = adj / deg

    # Determine dominant neighbor source cell type for each spot (prioritizing perturbed niche neighbors)
    spot_ids = adata.obs_names.astype(str).tolist()
    pert_label = f"KO_{ko_gene}@{pert_source_label}" if source_cell_type is not None else f"KO_{ko_gene}"

    rows: list[dict[str, Any]] = []
    raw_pvals: list[float] = []
    perm_rng = np.random.default_rng(seed + 1009)
    # Precompute permutation indices for spatial-niche permutation null
    perm_indices = [perm_rng.permutation(n_spots_input) for _ in range(int(n_perm))]

    for lig, rec in resolved_pairs:
        li = genes.index(lig)
        ri = genes.index(rec)
        # Paracrine communication score at spot i: receptor_i * (mean neighbor ligand) * (1 + |g2g[r, l]|)
        w_lr = 1.0 + abs(float(g2g_np[ri, li]))
        base_nbr_lig = adj_norm @ base_np[:, li]
        cf_nbr_lig = adj_norm @ cf_expr[:, li]
        base_score = base_np[:, ri] * base_nbr_lig * w_lr
        cf_score = cf_expr[:, ri] * cf_nbr_lig * w_lr
        delta_score = cf_score - base_score

        # Spatial permutation null: permute perturbed spot mask labels across spots and compare |delta|
        obs_abs = np.abs(delta_score)
        null_exceed = np.zeros(n_spots_input, dtype=np.int64)
        for pidx in perm_indices:
            perm_nbr_lig = adj_norm @ cf_expr[pidx, li]
            perm_delta = np.abs(cf_expr[:, ri] * perm_nbr_lig * w_lr - base_score)
            null_exceed += (perm_delta >= obs_abs).astype(np.int64)
        p_emp = (null_exceed + 1.0) / (float(n_perm) + 1.0)

        feat_name = f"{lig}_{rec}"
        for i in range(n_spots_input):
            nbrs = np.where(adj[i] > 0)[0]
            if nbrs.size > 0:
                nbr_cts = cell_types[nbrs]
                # If perturbed source_cell_type is among direct neighbors, attribute paracrine signal to it
                if pert_source_label in nbr_cts:
                    src_ct = pert_source_label
                else:
                    vals, cnts = np.unique(nbr_cts, return_counts=True)
                    src_ct = str(vals[int(np.argmax(cnts))])
            else:
                src_ct = str(cell_types[i])
            rows.append(
                {
                    "spot_or_cell_id": spot_ids[i],
                    "perturbation": pert_label,
                    "source_cell_type": src_ct,
                    "target_cell_type": str(cell_types[i]),
                    "spatial_x": float(coords[i, 0]),
                    "spatial_y": float(coords[i, 1]),
                    "feature_or_lr": feat_name,
                    "baseline_score": float(base_score[i]),
                    "perturbed_score": float(cf_score[i]),
                    "delta_score": float(delta_score[i]),
                    "p_adj": 0.0,
                    "method_id": str(method_id),
                }
            )
            raw_pvals.append(float(p_emp[i]))

    df = pd.DataFrame(rows, columns=list(OUTPUT_COLUMNS))
    df["p_adj"] = _bh_adjust(np.asarray(raw_pvals, dtype=np.float64))

    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    csv_path = out_path / "spatial_perturbation_comm.csv"
    tsv_path = out_path / "spatial_perturbation_comm.tsv"
    df.to_csv(csv_path, index=False, lineterminator="\n")
    df.to_csv(tsv_path, sep="\t", index=False, lineterminator="\n")

    params_used: dict[str, Any] = {
        "anndata_version": _pkg_version("anndata"),
        "boundary_note": BOUNDARY_NOTE,
        "celcomen_version": _pkg_version("celcomen"),
        "cell_type_col": str(cell_type_col),
        "cuda_available": bool(torch.cuda.is_available()),
        "device_used": str(dev),
        "estimator": "celcomen_causal_spatial_gnn_mft_simcomen",
        "estimator_scope": "intercellular_gcn_intracellular_linear_spatial_counterfactual",
        "ko_gene": str(ko_gene),
        "lr_pairs": [f"{a}_{b}" for a, b in resolved_pairs],
        "method_id": str(method_id),
        "n_genes_effective": n_genes_input,
        "n_genes_input": n_genes_input,
        "n_neighbors": int(n_neighbors),
        "n_perm": int(n_perm),
        "n_perturbed_spots": int(perturbed_mask.sum()),
        "n_rows_output": int(len(df)),
        "n_spots_effective": n_spots_input,
        "n_spots_input": n_spots_input,
        "neighbor_distance": float(neighbor_distance),
        "p_adj_method": "spatial_neighborhood_permutation_bh_fdr",
        "perturbation": pert_label,
        "python_version": sys.version.splitlines()[0],
        "sample_col": str(sample_col),
        "seed": int(seed),
        "sim_epochs": int(sim_epochs),
        "sim_loss_final": float(sim_losses[-1]),
        "sim_lr": float(sim_lr),
        "source_cell_type": str(pert_source_label),
        "spatial_key": str(spatial_key),
        "torch_geometric_version": _pkg_version("torch-geometric"),
        "torch_version": torch.__version__,
        "train_epochs": int(train_epochs),
        "train_loss_final": float(train_losses[-1]),
        "train_lr": float(train_lr),
        "zmft_scalar": float(zmft_scalar),
    }
    _write_json(params_used, out_path / "params_used.json")

    return {
        "table": df,
        "params": params_used,
        "csv_path": csv_path,
        "tsv_path": tsv_path,
    }
