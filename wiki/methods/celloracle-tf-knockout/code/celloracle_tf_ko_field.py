"""TF virtual knockout signal propagation and 2D perturbation vector field via native CellOracle 0.20.0.

Outputs standard `perturbation-vector-field-table` TSV/CSV (including developmental gradient
inner product Perturbation Score) + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import sys
from pathlib import Path
from typing import Any, Mapping

import anndata as ad
import celloracle as co
import numpy as np
import pandas as pd
import scipy.sparse as sp


BOUNDARY_NOTE = (
    "CellOracle models TF virtual knockout via cluster-specific Ridge/Bagging GRN fitting, "
    "multi-step linear signal propagation, and transition-probability 2D embedding projection; "
    "perturbation vector fields and developmental gradient inner products represent in silico "
    "mechanistic hypotheses requiring lineage or perturbation validation."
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


def _estimate_pseudotime_gradient(embed: np.ndarray, pseudotime: np.ndarray, k: int = 10) -> np.ndarray:
    """Estimate normalized local developmental gradient vector (gx, gy) on the shared 2D embedding."""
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


def _load_adata(adata_input: ad.AnnData | str | Path, *, cluster_col: str, embedding_key: str) -> ad.AnnData:
    if isinstance(adata_input, ad.AnnData):
        adata = adata_input.copy()
    elif isinstance(adata_input, (str, Path)):
        p = Path(adata_input)
        if not p.is_file():
            raise FileNotFoundError(f"adata_input file not found: {p.name}")
        if p.suffix.lower() != ".h5ad":
            raise ValueError("CellOracle requires an AnnData (.h5ad) with raw counts, cluster annotations, and 2D embedding")
        adata = ad.read_h5ad(p)
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad path")

    if adata.n_obs < 10 or adata.n_vars < 5:
        raise ValueError("adata_input must have at least 10 cells and 5 genes")
    if adata.obs_names.has_duplicates:
        raise ValueError("adata_input contains duplicate cell identifiers")
    if adata.var_names.has_duplicates:
        raise ValueError("adata_input contains duplicate gene identifiers")
    if cluster_col not in adata.obs.columns:
        raise ValueError(f"adata_input.obs missing required cluster column '{cluster_col}'")
    if embedding_key not in adata.obsm:
        raise ValueError(f"adata_input.obsm missing required 2D embedding '{embedding_key}'")

    emb = np.asarray(adata.obsm[embedding_key], dtype=np.float64)
    if emb.ndim != 2 or emb.shape[1] < 2 or not np.isfinite(emb[:, :2]).all():
        raise ValueError(f"Embedding '{embedding_key}' must be finite 2D coordinates")

    raw_src = adata.layers["raw_count"] if "raw_count" in adata.layers else adata.X
    X_arr = raw_src.toarray() if sp.issparse(raw_src) else np.asarray(raw_src)
    X_arr = np.asarray(X_arr, dtype=np.float32)
    if not np.isfinite(X_arr).all():
        raise ValueError("Count matrix contains NaN or Inf values")
    if (X_arr < 0).any():
        raise ValueError("Count matrix must contain non-negative raw counts")

    # Canonical alphabetical ordering of cells and genes guarantees strict shuffle invariance
    cell_ord = sorted(adata.obs_names.astype(str).tolist())
    gene_ord = sorted(adata.var_names.astype(str).tolist())
    adata = adata[cell_ord, gene_ord].copy()

    raw_sorted = adata.layers["raw_count"] if "raw_count" in adata.layers else adata.X
    X_sorted = raw_sorted.toarray() if sp.issparse(raw_sorted) else np.asarray(raw_sorted)
    adata.X = np.asarray(X_sorted, dtype=np.float32).copy()
    adata.obs[cluster_col] = pd.Categorical(adata.obs[cluster_col].astype(str))
    adata.obsm[embedding_key] = np.asarray(adata.obsm[embedding_key], dtype=np.float64)[:, :2].copy()
    return adata


def _parse_base_grn(
    base_grn: pd.DataFrame | Mapping[str, list[str]] | str | Path,
    valid_genes: set[str],
) -> dict[str, list[str]]:
    """Parse base GRN into CellOracle's canonical `{target_gene: [sorted_unique_TFs]}` dict."""
    tf_dict: dict[str, set[str]] = {}
    if isinstance(base_grn, (str, Path)):
        p = Path(base_grn)
        if not p.is_file():
            raise FileNotFoundError(f"base_grn file not found: {p.name}")
        sep = "\t" if p.suffix.lower() in {".tsv", ".txt"} else ","
        df = pd.read_csv(p, sep=sep)
        base_grn = df

    if isinstance(base_grn, pd.DataFrame):
        if not {"tf", "target"}.issubset(set(base_grn.columns)):
            raise ValueError("base_grn DataFrame must contain 'tf' and 'target' columns")
        if base_grn.empty:
            raise ValueError("base_grn edge table is empty")
        for tf, tgt in zip(base_grn["tf"].astype(str), base_grn["target"].astype(str)):
            if tf in valid_genes and tgt in valid_genes and tf != tgt:
                tf_dict.setdefault(tgt, set()).add(tf)
    elif isinstance(base_grn, Mapping):
        if not base_grn:
            raise ValueError("base_grn mapping is empty")
        for tgt, tfs in base_grn.items():
            tgt_s = str(tgt)
            if tgt_s not in valid_genes:
                continue
            for tf in tfs:
                tf_s = str(tf)
                if tf_s in valid_genes and tf_s != tgt_s:
                    tf_dict.setdefault(tgt_s, set()).add(tf_s)
    else:
        raise TypeError("base_grn must be a DataFrame(tf, target), dict(target -> [tfs]), or CSV/TSV path")

    cleaned = {tgt: sorted(tfs) for tgt, tfs in sorted(tf_dict.items()) if tfs}
    if not cleaned:
        raise ValueError("Zero overlapping TF-target edges between base_grn and adata genes")
    return cleaned


def run_celloracle_tf_ko_field(
    adata_input: ad.AnnData | str | Path,
    base_grn: pd.DataFrame | Mapping[str, list[str]] | str | Path,
    ko_tf: str,
    out_dir: str | Path,
    *,
    cluster_col: str = "cluster",
    embedding_key: str = "X_umap",
    pseudotime_col: str | None = "pseudotime",
    perturb_value: float = 0.0,
    n_propagation: int = 3,
    alpha: float = 10.0,
    bagging_number: int = 20,
    link_p_threshold: float = 0.001,
    link_top_n: int = 2000,
    n_pca_dims: int = 30,
    knn_k: int = 30,
    n_neighbors_tp: int = 200,
    sigma_corr: float = 0.05,
    use_cluster_specific_grn: bool = True,
    n_jobs: int = 1,
    seed: int = 42,
) -> dict[str, Any]:
    """Run native CellOracle 0.20.0 TF perturbation simulation and export perturbation-vector-field-table."""
    if not isinstance(ko_tf, str) or not ko_tf.strip():
        raise ValueError("ko_tf must be a non-empty TF gene symbol")
    ko_tf = ko_tf.strip()
    if float(perturb_value) < 0.0:
        raise ValueError("perturb_value must be >= 0.0 (0.0 represents complete TF knockout)")
    if int(n_propagation) < 1:
        raise ValueError("n_propagation must be >= 1")
    if float(alpha) <= 0.0:
        raise ValueError("alpha must be > 0")
    if int(n_jobs) < 1:
        raise ValueError("n_jobs must be >= 1")

    adata = _load_adata(adata_input, cluster_col=cluster_col, embedding_key=embedding_key)
    valid_genes = set(adata.var_names.astype(str))
    tf_dict = _parse_base_grn(base_grn, valid_genes)

    all_tfs = sorted({tf for tfs in tf_dict.values() for tf in tfs})
    if ko_tf not in set(all_tfs):
        raise ValueError(f"ko_tf '{ko_tf}' is not present as a regulator TF in the filtered base_grn")

    np.random.seed(int(seed))
    n_pca_eff = min(int(n_pca_dims), adata.n_obs - 1, adata.n_vars - 1)
    k_eff = min(int(knn_k), max(5, adata.n_obs // 2))
    tp_nbr_eff = min(int(n_neighbors_tp), max(5, adata.n_obs - 1))

    oracle = co.Oracle()
    oracle.import_anndata_as_raw_count(
        adata=adata,
        cluster_column_name=cluster_col,
        embedding_name=embedding_key,
        transform="natural_log",
    )
    oracle.import_TF_data(TFdict=tf_dict)
    oracle.perform_PCA(n_components=n_pca_eff)
    oracle.knn_imputation(
        n_pca_dims=n_pca_eff,
        k=k_eff,
        balanced=True,
        b_sight=min(adata.n_obs, max(k_eff * 2, 10)),
        b_maxl=min(adata.n_obs, max(k_eff, 5)),
        n_jobs=int(n_jobs),
    )

    if use_cluster_specific_grn:
        links = oracle.get_links(
            cluster_name_for_GRN_unit=cluster_col,
            alpha=float(alpha),
            bagging_number=int(bagging_number),
            verbose_level=0,
            n_jobs=int(n_jobs),
        )
        links.filter_links(p=float(link_p_threshold), weight="coef_abs", threshold_number=int(link_top_n))
        oracle.get_cluster_specific_TFdict_from_Links(links_object=links)
        # Verify ko_tf survived cluster-specific filtering; if not, report clearly instead of crashing opaquely
        surviving_tfs = {
            tf
            for c_dict in oracle.cluster_specific_TFdict.values()
            for tfs in c_dict.values()
            for tf in tfs
        }
        use_cs = ko_tf in surviving_tfs
    else:
        use_cs = False

    oracle.fit_GRN_for_simulation(
        GRN_unit="cluster",
        alpha=float(alpha),
        use_cluster_specific_TFdict=use_cs,
        verbose_level=0,
    )
    oracle.simulate_shift(
        perturb_condition={ko_tf: float(perturb_value)},
        n_propagation=int(n_propagation),
    )
    oracle.estimate_transition_prob(
        n_neighbors=tp_nbr_eff,
        knn_random=True,
        sampled_fraction=1.0,
        n_jobs=int(n_jobs),
        calculate_randomized=False,
        random_seed=int(seed),
    )
    oracle.calculate_embedding_shift(sigma_corr=float(sigma_corr))

    embed_xy = np.asarray(oracle.adata.obsm[embedding_key], dtype=np.float64)[:, :2]
    delta_xy = np.nan_to_num(np.asarray(oracle.delta_embedding, dtype=np.float64)[:, :2], nan=0.0)

    if pseudotime_col and pseudotime_col in oracle.adata.obs.columns:
        pt = pd.to_numeric(oracle.adata.obs[pseudotime_col], errors="raise").to_numpy(dtype=np.float64)
        pt_grad = _estimate_pseudotime_gradient(embed_xy, pt, k=min(10, oracle.adata.n_obs - 1))
        inner_prod = np.sum(delta_xy * pt_grad, axis=1)
    else:
        pt = np.full(oracle.adata.n_obs, np.nan, dtype=np.float64)
        inner_prod = np.full(oracle.adata.n_obs, np.nan, dtype=np.float64)

    pert_tag = f"{ko_tf}_KO" if float(perturb_value) == 0.0 else f"{ko_tf}_set_{perturb_value:g}"
    df = pd.DataFrame(
        {
            "cell_id": oracle.adata.obs_names.astype(str).tolist(),
            "perturbation": [pert_tag] * oracle.adata.n_obs,
            "cell_type": oracle.adata.obs[cluster_col].astype(str).tolist(),
            "embed_1": embed_xy[:, 0],
            "embed_2": embed_xy[:, 1],
            "delta_1": delta_xy[:, 0],
            "delta_2": delta_xy[:, 1],
            "pseudotime": pt,
            "inner_product": inner_prod,
            "fate_prob_delta": np.full(oracle.adata.n_obs, np.nan, dtype=np.float64),
            "method_id": ["celloracle-tf-ko-field"] * oracle.adata.n_obs,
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

    n_edges = sum(len(v) for v in tf_dict.values())
    params: dict[str, Any] = {
        "estimator": "CellOracle cluster-specific Ridge/Bagging GRN + multi-step linear TF signal propagation + transition-probability 2D embedding shift + developmental gradient inner product",
        "estimator_scope": "In silico TF perturbation vector field on a fixed 2D developmental manifold; requires experimental validation",
        "ko_tf": ko_tf,
        "perturb_value": float(perturb_value),
        "n_propagation": int(n_propagation),
        "alpha": float(alpha),
        "bagging_number": int(bagging_number),
        "link_p_threshold": float(link_p_threshold),
        "link_top_n": int(link_top_n),
        "use_cluster_specific_grn_requested": bool(use_cluster_specific_grn),
        "use_cluster_specific_grn_effective": bool(use_cs),
        "n_pca_dims_effective": int(n_pca_eff),
        "knn_k_effective": int(k_eff),
        "n_neighbors_tp_effective": int(tp_nbr_eff),
        "sigma_corr": float(sigma_corr),
        "n_jobs": int(n_jobs),
        "seed": int(seed),
        "n_cells_input": int(adata.n_obs),
        "n_cells_effective": int(len(df)),
        "n_genes_input": int(adata.n_vars),
        "n_genes_effective": int(oracle.adata.n_vars),
        "n_tfs_in_base_grn": int(len(all_tfs)),
        "n_base_grn_edges": int(n_edges),
        "python_version": sys.version.splitlines()[0],
        "celloracle_version": co.__version__,
        "anndata_version": ad.__version__,
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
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


__all__ = ["run_celloracle_tf_ko_field", "OUTPUT_COLUMNS", "BOUNDARY_NOTE"]
