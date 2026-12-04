"""Radius-based spatial neighborhood composition, Spatial LDA motifs, and KMeans RCN clustering.

Adapted from MIT-licensed scimap (spatial_count, spatial_lda, spatial_cluster) as used in
Nirmal et al., Cancer Discovery 2022 (PMC9167783).
Three-layer governance compliant: rejects NA/non-finite coords or phenotypes, refuses missing
declared cell_id_col (auto-generates only when cell_id_col is None), records requested vs effective
num_motifs/n_clusters, deterministic FOV & cluster tie-breaking, and complete params_used receipt.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
import sklearn
from sklearn.cluster import KMeans
from sklearn.decomposition import LatentDirichletAllocation
from sklearn.neighbors import BallTree


def run_scimap_rcn_spatial_lda(
    cells_df: pd.DataFrame,
    *,
    x_col: str = "X_um",
    y_col: str = "Y_um",
    phenotype_col: str = "phenotype_abbrev",
    fov_col: str = "fov_id",
    cell_id_col: str | None = "cell_uid",
    radius: float = 20.0,
    num_motifs: int = 6,
    n_clusters: int = 6,
    random_state: int = 42,
) -> dict:
    """Compute radius neighborhood counts, Spatial LDA motif weights, and KMeans RCN labels."""
    if not isinstance(cells_df, pd.DataFrame) or len(cells_df) < 4:
        raise ValueError("cells_df must be a DataFrame with >= 4 cells")
    required = {x_col, y_col, phenotype_col, fov_col}
    missing = required - set(cells_df.columns)
    if missing:
        raise ValueError(f"Missing required columns: {sorted(missing)}")
    if isinstance(radius, bool) or not isinstance(radius, (int, float, np.number)) or not np.isfinite(radius) or float(radius) <= 0:
        raise ValueError("radius must be a positive finite number")
    if isinstance(num_motifs, bool) or not isinstance(num_motifs, (int, np.integer)) or int(num_motifs) < 2:
        raise ValueError("num_motifs must be an integer >= 2")
    if isinstance(n_clusters, bool) or not isinstance(n_clusters, (int, np.integer)) or int(n_clusters) < 2:
        raise ValueError("n_clusters must be an integer >= 2")
    if isinstance(random_state, bool) or not isinstance(random_state, (int, np.integer)):
        raise ValueError("random_state must be an integer")

    df = cells_df.reset_index(drop=True).copy()
    if cell_id_col is not None:
        if cell_id_col not in df.columns:
            raise ValueError(f"Declared cell_id_col {cell_id_col!r} absent from cells_df")
        cid_s = df[cell_id_col]
        if cid_s.isna().any() or cid_s.astype(str).str.strip().eq("").any():
            raise ValueError(f"cell_id_col {cell_id_col!r} contains missing or blank cell IDs")
        cid_vals = cid_s.astype(str).tolist()
        if len(set(cid_vals)) != len(cid_vals):
            raise ValueError(f"cell_id_col {cell_id_col!r} contains duplicate cell IDs")
        cid_out_col = cell_id_col
    else:
        cid_out_col = "cell_id"
        df[cid_out_col] = [f"cell_{i}" for i in range(len(df))]

    # Strict finite coordinate & non-NA phenotype/FOV guards
    try:
        xy_all = df[[x_col, y_col]].to_numpy(dtype=float)
    except (ValueError, TypeError) as exc:
        raise ValueError("Spatial coordinate columns must be numeric") from exc
    if not np.isfinite(xy_all).all():
        raise ValueError("Spatial coordinates contain NaN or Inf values")

    for cc in (phenotype_col, fov_col):
        if df[cc].isna().any() or df[cc].astype(str).str.strip().eq("").any():
            raise ValueError(f"Column {cc!r} contains missing or blank values")

    cell_types = sorted(df[phenotype_col].astype(str).unique().tolist())
    n_cells = len(df)
    n_types = len(cell_types)
    if n_types < 2:
        raise ValueError(f"Need at least 2 distinct phenotypes in {phenotype_col!r}; found {n_types}")
    t_idx = {ct: i for i, ct in enumerate(cell_types)}

    count_mat = np.zeros((n_cells, n_types), dtype=np.int64)
    freq_mat = np.zeros((n_cells, n_types), dtype=float)
    n_fovs = int(df[fov_col].astype(str).nunique())

    for _, grp in df.groupby(fov_col, sort=True):
        idx = grp.index.to_numpy()
        coords = grp[[x_col, y_col]].to_numpy(dtype=float)
        phenos = grp[phenotype_col].astype(str).to_numpy()
        tree = BallTree(coords, metric="euclidean")
        neighbors = tree.query_radius(coords, r=float(radius), return_distance=False)
        for local_i, nbrs in enumerate(neighbors):
            g_i = idx[local_i]
            for j in nbrs:
                count_mat[g_i, t_idx[phenos[j]]] += 1
            nbrs_no_self = nbrs[nbrs != local_i]
            if len(nbrs_no_self) > 0:
                for j in nbrs_no_self:
                    freq_mat[g_i, t_idx[phenos[j]]] += 1.0
                freq_mat[g_i] /= float(len(nbrs_no_self))

    n_motifs_req = int(num_motifs)
    n_motifs_eff = max(2, min(n_motifs_req, n_types, n_cells))
    lda = LatentDirichletAllocation(n_components=n_motifs_eff, random_state=int(random_state))
    motif_weights = lda.fit_transform(count_mat)
    motif_cols = [f"Motif_{i + 1}" for i in range(n_motifs_eff)]

    n_clust_req = int(n_clusters)
    n_clust_eff = max(2, min(n_clust_req, n_cells))
    km = KMeans(n_clusters=n_clust_eff, random_state=int(random_state), n_init=10)
    raw_labels = km.fit_predict(motif_weights)

    # Order clusters deterministically by descending size, then ascending raw label
    vc = pd.Series(raw_labels).value_counts().to_dict()
    counts_order = [k for k, _ in sorted(vc.items(), key=lambda kv: (-int(kv[1]), int(kv[0])))]
    label_map = {old: f"RCN{i + 1}" for i, old in enumerate(counts_order)}
    rcn_labels = pd.Series(raw_labels).map(label_map).to_numpy()

    assignments = pd.DataFrame({
        cid_out_col: df[cid_out_col].astype(str).values,
        fov_col: df[fov_col].astype(str).values,
        x_col: df[x_col].values,
        y_col: df[y_col].values,
        phenotype_col: df[phenotype_col].astype(str).values,
        "RCN": rcn_labels,
    })

    motif_df = pd.DataFrame(motif_weights, columns=motif_cols)
    motif_df.insert(0, cid_out_col, df[cid_out_col].astype(str).values)

    spatial_count_df = pd.DataFrame(freq_mat, columns=cell_types)
    spatial_count_df.insert(0, cid_out_col, df[cid_out_col].astype(str).values)

    composition = (
        pd.crosstab(assignments["RCN"], assignments[phenotype_col], normalize="index")
        .reindex(index=[f"RCN{i + 1}" for i in range(n_clust_eff)], columns=cell_types)
        .reset_index()
    )

    topic_prob = lda.components_ / np.maximum(lda.components_.sum(axis=1, keepdims=True), 1e-12)
    motif_profiles = pd.DataFrame(topic_prob.T, columns=motif_cols)
    motif_profiles.insert(0, phenotype_col, cell_types)

    params_used = {
        "x_col": x_col,
        "y_col": y_col,
        "phenotype_col": phenotype_col,
        "fov_col": fov_col,
        "cell_id_col": cid_out_col,
        "radius": float(radius),
        "num_motifs_requested": n_motifs_req,
        "num_motifs_effective": int(n_motifs_eff),
        "n_clusters_requested": n_clust_req,
        "n_clusters_effective": int(n_clust_eff),
        "random_state": int(random_state),
        "n_cells": int(n_cells),
        "n_fovs": int(n_fovs),
        "n_types": int(n_types),
        "sklearn_version": sklearn.__version__,
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": "BallTree_radius_count + Spatial_LDA + KMeans_RCN",
    }

    return {
        "assignments": assignments,
        "composition": composition,
        "motif_weights": motif_df,
        "motif_profiles": motif_profiles,
        "spatial_count": spatial_count_df,
        "params_used": params_used,
    }
