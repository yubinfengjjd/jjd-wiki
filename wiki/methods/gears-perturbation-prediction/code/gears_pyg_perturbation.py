"""Single and combinatorial perturbation transcriptome prediction via native GEARS (PyG CUDA).

Outputs standard `perturbation-response-profile-table` TSV/CSV (including non-additive
Genetic Interaction synergy scores for double perturbations) + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import pickle
import sys
import tempfile
from pathlib import Path
from typing import Any, Mapping, Sequence

import anndata as ad
import numpy as np
import pandas as pd
import scipy.sparse as sp
import torch

from gears import GEARS, PertData


BOUNDARY_NOTE = (
    "GEARS predicts single- and double-gene perturbation transcriptomic shifts using a dual-graph "
    "(co-expression + Gene Ontology) GNN trained on Perturb-seq data; predicted responses and "
    "genetic interaction (GI) synergy scores must be benchmarked against simple baselines under "
    "Systema (perturbation-benchmark-eval) before claiming biological discovery."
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


class _SeriesIndexableCSR(sp.csr_matrix):
    """Compatibility wrapper: lets scipy>=1.14 sparse matrices accept pandas boolean Series masks used by GEARS 0.1.2."""

    def __getitem__(self, key):
        if isinstance(key, pd.Series):
            key = key.to_numpy()
        elif isinstance(key, tuple):
            key = tuple(k.to_numpy() if isinstance(k, pd.Series) else k for k in key)
        return super().__getitem__(key)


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


def _load_perturb_adata(
    adata_input: ad.AnnData | str | Path,
    *,
    condition_col: str,
    cell_type_col: str,
    gene_name_col: str,
    default_cell_type: str,
) -> ad.AnnData:
    if isinstance(adata_input, ad.AnnData):
        adata = adata_input.copy()
    elif isinstance(adata_input, (str, Path)):
        p = Path(adata_input)
        if not p.is_file():
            raise FileNotFoundError(f"adata_input file not found: {p.name}")
        if p.suffix.lower() == ".h5ad":
            adata = ad.read_h5ad(p)
        else:
            sep = "\t" if p.suffix.lower() in {".tsv", ".txt"} else ","
            df = pd.read_csv(p, sep=sep)
            if condition_col not in df.columns:
                raise ValueError(f"Input table missing required column '{condition_col}'")
            meta_cols = {condition_col}
            cid_col = "cell_id" if "cell_id" in df.columns else None
            if cid_col:
                meta_cols.add(cid_col)
            if cell_type_col in df.columns:
                meta_cols.add(cell_type_col)
            gene_cols = [c for c in df.columns if c not in meta_cols]
            if not gene_cols:
                raise ValueError("Input table has no numeric gene columns")
            mat = df[gene_cols].apply(pd.to_numeric, errors="raise").to_numpy(dtype=np.float32)
            obs_idx = df[cid_col].astype(str) if cid_col else pd.Index([f"cell_{i}" for i in range(len(df))])
            ct_vals = df[cell_type_col].astype(str).tolist() if cell_type_col in df.columns else [str(default_cell_type)] * len(df)
            adata = ad.AnnData(
                X=sp.csr_matrix(mat),
                obs=pd.DataFrame({condition_col: df[condition_col].astype(str).tolist(), cell_type_col: ct_vals}, index=obs_idx),
                var=pd.DataFrame({gene_name_col: gene_cols}, index=gene_cols),
            )
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad/.csv/.tsv path")

    if adata.n_obs < 6 or adata.n_vars < 5:
        raise ValueError("adata_input must have at least 6 cells and 5 genes")
    if adata.obs_names.has_duplicates:
        raise ValueError("adata_input contains duplicate cell identifiers")
    if adata.var_names.has_duplicates:
        raise ValueError("adata_input contains duplicate gene identifiers")
    if condition_col not in adata.obs.columns:
        raise ValueError(f"adata_input.obs missing required column '{condition_col}'")

    if cell_type_col not in adata.obs.columns:
        adata.obs[cell_type_col] = str(default_cell_type)
    if gene_name_col not in adata.var.columns:
        adata.var[gene_name_col] = adata.var_names.astype(str)

    # Standardize column names expected by native GEARS PertData
    obs_clean = pd.DataFrame(
        {
            "condition": adata.obs[condition_col].astype(str).tolist(),
            "cell_type": adata.obs[cell_type_col].astype(str).tolist(),
        },
        index=adata.obs_names.astype(str),
    )
    var_clean = pd.DataFrame(
        {"gene_name": adata.var[gene_name_col].astype(str).tolist()},
        index=adata.var_names.astype(str),
    )
    X_dense = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    X_dense = np.asarray(X_dense, dtype=np.float32)
    if not np.isfinite(X_dense).all():
        raise ValueError("adata_input expression matrix contains NaN or Inf")
    if (X_dense < 0).any():
        raise ValueError("adata_input expression matrix must be non-negative")

    clean = ad.AnnData(X=sp.csr_matrix(X_dense), obs=obs_clean, var=var_clean)
    # Canonical sorting ensures strict row/gene shuffle invariance
    cell_ord = sorted(clean.obs_names.tolist())
    gene_ord = sorted(clean.var_names.tolist())
    clean = clean[cell_ord, gene_ord].copy()

    if "ctrl" not in set(clean.obs["condition"]):
        raise ValueError("adata_input must include unperturbed control cells labeled 'ctrl'")
    return clean


def _build_local_coexpress_graph(X_dense: np.ndarray, threshold: float = 0.25, top_k: int = 5) -> tuple[torch.Tensor, torch.Tensor]:
    """Build deterministic undirected PyG co-expression edge_index & weights strictly from training cells."""
    n_genes = X_dense.shape[1]
    centered = X_dense - X_dense.mean(axis=0, keepdims=True)
    norms = np.linalg.norm(centered, axis=0, keepdims=True)
    norms = np.where(norms > 1e-12, norms, 1.0)
    corr = np.abs((centered.T @ centered) / (norms.T @ norms))
    np.fill_diagonal(corr, 0.0)
    src_list, dst_list, w_list = [], [], []
    k_eff = min(int(top_k), max(1, n_genes - 1))
    for i in range(n_genes):
        row = corr[i]
        idx = np.argsort(-row, kind="mergesort")[:k_eff]
        added = False
        for j in idx:
            if row[j] >= threshold:
                src_list.append(i)
                dst_list.append(int(j))
                w_list.append(float(row[j]))
                added = True
        if not added:
            j = (i + 1) % n_genes
            src_list.append(i)
            dst_list.append(j)
            w_list.append(0.1)
    edge_idx = torch.tensor([src_list, dst_list], dtype=torch.long)
    edge_w = torch.tensor(w_list, dtype=torch.float32)
    return edge_idx, edge_w


def _select_training_matrix(X_all: np.ndarray, conditions: pd.Series, train_conds: set[str]) -> np.ndarray:
    """Select training cells for local co-expression graph; fail fast if zero cells match."""
    tr_mask = conditions.isin(train_conds).to_numpy()
    if not tr_mask.any():
        raise ValueError(
            "Zero training cells matched split['train'] when building local co-expression graph; refusing silent fallback to all cells"
        )
    return X_all[tr_mask]


def _format_pert_key(genes: Sequence[str]) -> str:
    clean = [str(g).strip() for g in genes if str(g).strip() and str(g).strip().lower() != "ctrl"]
    if len(clean) == 1:
        return f"{clean[0]}+ctrl"
    if len(clean) == 2:
        return f"{clean[0]}+{clean[1]}"
    raise ValueError(f"GEARS supports 1- or 2-gene perturbations, got: {genes}")


def run_gears_pyg_perturbation(
    adata_input: ad.AnnData | str | Path,
    query_perturbations: Sequence[Sequence[str]],
    out_dir: str | Path,
    *,
    condition_col: str = "condition",
    cell_type_col: str = "cell_type",
    gene_name_col: str = "gene_name",
    default_cell_type: str = "K562",
    split: str = "simulation",
    custom_split: Mapping[str, Sequence[str]] | None = None,
    epochs: int = 20,
    batch_size: int = 32,
    hidden_size: int = 64,
    num_go_gnn_layers: int = 1,
    num_gene_gnn_layers: int = 1,
    decoder_hidden_size: int = 16,
    lr: float = 1e-3,
    weight_decay: float = 5e-4,
    coexpress_threshold: float = 0.4,
    use_local_graphs: bool = False,
    cache_dir: str | Path | None = None,
    device: str | None = None,
    seed: int = 42,
) -> dict[str, Any]:
    """Train native GEARS PyG model and export perturbation-response-profile-table with GI scores."""
    if not query_perturbations:
        raise ValueError("query_perturbations must be a non-empty sequence of gene lists, e.g. [['G1'], ['G1', 'G2']]")
    if int(epochs) < 1:
        raise ValueError("epochs must be >= 1")
    if int(batch_size) < 1:
        raise ValueError("batch_size must be >= 1")
    if int(hidden_size) < 2:
        raise ValueError("hidden_size must be >= 2")

    adata = _load_perturb_adata(
        adata_input,
        condition_col=condition_col,
        cell_type_col=cell_type_col,
        gene_name_col=gene_name_col,
        default_cell_type=default_cell_type,
    )
    gene_set = set(adata.var["gene_name"].astype(str))
    normalized_queries: list[list[str]] = []
    for q in query_perturbations:
        if isinstance(q, str) or not isinstance(q, Sequence) or len(q) not in (1, 2):
            raise ValueError(f"Each query perturbation must be a 1- or 2-gene sequence, got: {q!r}")
        q_clean = [str(g).strip() for g in q]
        for g in q_clean:
            if g not in gene_set:
                raise ValueError(f"Query perturbation gene '{g}' not found in dataset gene_name")
        if len(q_clean) == 2 and q_clean[0] == q_clean[1]:
            raise ValueError(f"Duplicate gene in double perturbation query: {q_clean}")
        normalized_queries.append(q_clean)

    # Check split leakage if custom_split provided
    if custom_split is not None:
        tr_set = set(custom_split.get("train", [])) - {"ctrl"}
        va_set = set(custom_split.get("val", [])) - {"ctrl"}
        te_set = set(custom_split.get("test", [])) - {"ctrl"}
        if (tr_set & te_set) or (tr_set & va_set) or (va_set & te_set):
            raise ValueError("custom_split contains overlapping non-control perturbations across train/val/test arms")

    dev_str = device if device is not None else ("cuda" if torch.cuda.is_available() else "cpu")
    np.random.seed(int(seed))
    torch.manual_seed(int(seed))
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(int(seed))

    # Ground-truth statistics per condition (for ctrl_mean and optional held-out obs_mean/delta_obs)
    X_all = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X, dtype=np.float64)
    conds_arr = adata.obs["condition"].to_numpy()
    ctrl_mean = X_all[conds_arr == "ctrl"].mean(axis=0).astype(np.float64)
    obs_means_by_cond: dict[str, np.ndarray] = {}
    for cond in sorted(set(conds_arr.tolist())):
        if cond != "ctrl":
            obs_means_by_cond[cond] = X_all[conds_arr == cond].mean(axis=0).astype(np.float64)

    genes_ordered = adata.var["gene_name"].astype(str).tolist()
    ct_label = str(adata.obs["cell_type"].iloc[0])

    # Run native GEARS PertData + GEARS inside isolated temp or provided cache directory
    tmp_ctx = tempfile.TemporaryDirectory(prefix="gears_work_") if cache_dir is None else None
    work_root = Path(tmp_ctx.name) if tmp_ctx is not None else Path(cache_dir)
    work_root.mkdir(parents=True, exist_ok=True)
    try:
        ds_name = f"vc_ds_{int(seed)}_{adata.n_obs}_{adata.n_vars}"
        pd_obj = PertData(str(work_root))
        pd_obj.new_data_process(dataset_name=ds_name, adata=adata, skip_calc_de=False)

        if custom_split is not None:
            split_path = work_root / f"{ds_name}_split.pkl"
            with split_path.open("wb") as fh:
                pickle.dump(
                    {k: list(v) for k, v in custom_split.items()},
                    fh,
                )
            pd_obj.prepare_split(split="custom", split_dict_path=str(split_path), seed=int(seed))
        else:
            pd_obj.prepare_split(split=str(split), seed=int(seed))

        pd_obj.get_dataloader(batch_size=int(batch_size), test_batch_size=int(batch_size))

        # Wrap sparse matrix so native GEARS 0.1.2 Series indexing AND .toarray() both succeed on scipy>=1.14
        if sp.issparse(pd_obj.adata.X):
            pd_obj.adata.X = _SeriesIndexableCSR(pd_obj.adata.X)

        if use_local_graphs:
            # Align perturbation universe cleanly with local dataset genes when using local co-expression graph
            pd_obj.pert_names = np.array(genes_ordered, dtype=object)

        gm = GEARS(pd_obj, device=dev_str, weight_bias_track=False)
        init_kwargs: dict[str, Any] = {
            "hidden_size": int(hidden_size),
            "num_go_gnn_layers": int(num_go_gnn_layers),
            "num_gene_gnn_layers": int(num_gene_gnn_layers),
            "decoder_hidden_size": int(decoder_hidden_size),
            "coexpress_threshold": float(coexpress_threshold),
        }
        if use_local_graphs:
            # Build co-expression strictly on training cells (zero test-set leakage!)
            train_conds = set(pd_obj.set2conditions.get("train", []))
            X_tr = _select_training_matrix(X_all, adata.obs["condition"], train_conds)
            e_idx, e_w = _build_local_coexpress_graph(X_tr, threshold=min(float(coexpress_threshold), 0.25))
            init_kwargs["G_go"] = e_idx
            init_kwargs["G_go_weight"] = e_w
            init_kwargs["G_coexpress"] = e_idx
            init_kwargs["G_coexpress_weight"] = e_w

        gm.model_initialize(**init_kwargs)
        gm.train(epochs=int(epochs), lr=float(lr), weight_decay=float(weight_decay))

        # Collect single components needed for GI synergy calculation on double queries
        predict_list: list[list[str]] = []
        seen_keys: set[tuple[str, ...]] = set()
        for q in normalized_queries:
            t_q = tuple(q)
            if t_q not in seen_keys:
                predict_list.append(q)
                seen_keys.add(t_q)
            if len(q) == 2:
                for single_g in q:
                    if (single_g,) not in seen_keys:
                        predict_list.append([single_g])
                        seen_keys.add((single_g,))

        raw_preds = gm.predict(predict_list)
    finally:
        if tmp_ctx is not None:
            tmp_ctx.cleanup()

    # Map GEARS prediction keys ('G00', 'G00_G01') cleanly
    def _lookup_pred(q: Sequence[str]) -> np.ndarray:
        k1 = "_".join(q)
        k2 = "+".join(q)
        if k1 in raw_preds:
            return np.asarray(raw_preds[k1], dtype=np.float64).ravel()
        if k2 in raw_preds:
            return np.asarray(raw_preds[k2], dtype=np.float64).ravel()
        if len(q) == 2 and f"{q[1]}_{q[0]}" in raw_preds:
            return np.asarray(raw_preds[f"{q[1]}_{q[0]}"], dtype=np.float64).ravel()
        raise KeyError(f"GEARS prediction output missing query {q}; available={list(raw_preds.keys())}")

    rows: list[dict[str, Any]] = []
    for q in normalized_queries:
        pert_label = _format_pert_key(q)
        p_type = "double_ko" if len(q) == 2 else "single_ko"
        pred_vec = _lookup_pred(q)
        delta_pred_vec = pred_vec - ctrl_mean

        if len(q) == 2:
            d_a = _lookup_pred([q[0]]) - ctrl_mean
            d_b = _lookup_pred([q[1]]) - ctrl_mean
            gi_vec = delta_pred_vec - (d_a + d_b)
        else:
            gi_vec = np.full(len(genes_ordered), np.nan, dtype=np.float64)

        # Match held-out observed truth if present (check both A+B and B+A)
        obs_vec = obs_means_by_cond.get(pert_label)
        if obs_vec is None and len(q) == 2:
            obs_vec = obs_means_by_cond.get(f"{q[1]}+{q[0]}")
        delta_obs_vec = (obs_vec - ctrl_mean) if obs_vec is not None else np.full(len(genes_ordered), np.nan, dtype=np.float64)
        obs_out = obs_vec if obs_vec is not None else np.full(len(genes_ordered), np.nan, dtype=np.float64)

        for gi, g_name in enumerate(genes_ordered):
            rows.append(
                {
                    "perturbation": pert_label,
                    "perturbation_type": p_type,
                    "gene": g_name,
                    "pred_mean": float(pred_vec[gi]),
                    "ctrl_mean": float(ctrl_mean[gi]),
                    "delta_pred": float(delta_pred_vec[gi]),
                    "obs_mean": float(obs_out[gi]) if np.isfinite(obs_out[gi]) else np.nan,
                    "delta_obs": float(delta_obs_vec[gi]) if np.isfinite(delta_obs_vec[gi]) else np.nan,
                    "pred_std": np.nan,
                    "gi_synergy_score": float(gi_vec[gi]) if np.isfinite(gi_vec[gi]) else np.nan,
                    "cell_type": ct_label,
                    "method_id": "gears-pyg-perturbation",
                }
            )

    df = pd.DataFrame(rows, columns=OUTPUT_COLUMNS)
    df = df.sort_values(by=["perturbation", "gene"], ascending=[True, True], kind="mergesort").reset_index(drop=True)

    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    tsv_path = out_path / "perturbation_response_profile.tsv"
    csv_path = out_path / "perturbation_response_profile.csv"
    df.to_csv(tsv_path, sep="\t", index=False, float_format="%.12g", lineterminator="\n")
    df.to_csv(csv_path, sep=",", index=False, float_format="%.12g", lineterminator="\n")

    params: dict[str, Any] = {
        "estimator": "GEARS dual-graph (co-expression + GO) Graph Neural Network for single and combinatorial perturbation transcriptome prediction and additive-deviation GI synergy",
        "estimator_scope": "Supervised Perturb-seq extrapolation to unseen single and double-gene perturbations; requires Systema baseline benchmarking",
        "split": "custom" if custom_split is not None else str(split),
        "epochs": int(epochs),
        "batch_size": int(batch_size),
        "hidden_size": int(hidden_size),
        "num_go_gnn_layers": int(num_go_gnn_layers),
        "num_gene_gnn_layers": int(num_gene_gnn_layers),
        "decoder_hidden_size": int(decoder_hidden_size),
        "lr": float(lr),
        "weight_decay": float(weight_decay),
        "coexpress_threshold": float(coexpress_threshold),
        "use_local_graphs": bool(use_local_graphs),
        "device_used": str(dev_str),
        "cuda_available": bool(torch.cuda.is_available()),
        "seed": int(seed),
        "n_cells_input": int(adata.n_obs),
        "n_cells_effective": int(adata.n_obs),
        "n_genes_input": int(adata.n_vars),
        "n_genes_effective": int(len(genes_ordered)),
        "n_queries_input": int(len(query_perturbations)),
        "n_queries_effective": int(len(normalized_queries)),
        "python_version": sys.version.splitlines()[0],
        "torch_version": torch.__version__,
        "torch_geometric_version": _pkg_version("torch-geometric"),
        "cell_gears_version": _pkg_version("cell-gears"),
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


__all__ = ["run_gears_pyg_perturbation", "_select_training_matrix", "OUTPUT_COLUMNS", "BOUNDARY_NOTE"]
