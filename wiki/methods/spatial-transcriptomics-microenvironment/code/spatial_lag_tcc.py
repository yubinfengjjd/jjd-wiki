"""Distance-weighted spatial lag feature matrix (sparse CSR weights) and Tumor Cell Community (TCC) clustering.

Adapted from MIT-licensed scimap (spatial_expression, spatial_cluster) as used in
Nirmal et al., Cancer Discovery 2022 (PMC9167783).
Three-layer governance compliant: replaces dense (n x n) weight matrix with scipy.sparse CSR
to prevent OOM on large FOVs, rejects NaN/Inf coords & features, refuses missing declared
cell_id_col, records n_isolated_cells and requested vs effective n_clusters, and emits full params_used.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
import scipy
from scipy import sparse
import sklearn
from sklearn.cluster import KMeans
from sklearn.neighbors import BallTree


def run_spatial_lag_tcc(
    cells_df: pd.DataFrame,
    feature_cols: list[str],
    *,
    x_col: str = "X_um",
    y_col: str = "Y_um",
    fov_col: str = "fov_id",
    cell_id_col: str | None = "cell_uid",
    radius: float = 20.0,
    n_clusters: int = 6,
    random_state: int = 42,
) -> dict:
    """Compute sparse CSR inverse-distance-normalized spatial lag matrix and KMeans TCC communities."""
    if not isinstance(cells_df, pd.DataFrame) or len(cells_df) < 4:
        raise ValueError("cells_df must be a DataFrame with >= 4 cells")
    if not feature_cols or len(feature_cols) < 1:
        raise ValueError("feature_cols must be a non-empty list of feature column names")
    feature_cols = [str(c) for c in feature_cols]
    required = {x_col, y_col, fov_col} | set(feature_cols)
    missing = required - set(cells_df.columns)
    if missing:
        raise ValueError(f"Missing required columns: {sorted(missing)}")
    if isinstance(radius, bool) or not isinstance(radius, (int, float, np.number)) or not np.isfinite(radius) or float(radius) <= 0:
        raise ValueError("radius must be a positive finite number")
    if isinstance(n_clusters, bool) or not isinstance(n_clusters, (int, np.integer)) or int(n_clusters) < 2:
        raise ValueError("n_clusters must be an integer >= 2")
    if isinstance(random_state, bool) or not isinstance(random_state, (int, np.integer)):
        raise ValueError("random_state must be an integer")

    df = cells_df.reset_index(drop=True).copy()
    if cell_id_col is not None:
        if cell_id_col not in df.columns:
            raise ValueError(f"Declared cell_id_col {cell_id_col!r} absent from cells_df")
        if df[cell_id_col].isna().any() or df[cell_id_col].astype(str).str.strip().eq("").any():
            raise ValueError(f"cell_id_col {cell_id_col!r} contains missing or blank IDs")
        cid_vals = df[cell_id_col].astype(str).tolist()
        if len(set(cid_vals)) != len(cid_vals):
            raise ValueError(f"cell_id_col {cell_id_col!r} contains duplicate IDs")
        cid_out_col = cell_id_col
    else:
        cid_out_col = "cell_id"
        df[cid_out_col] = [f"cell_{i}" for i in range(len(df))]

    if df[fov_col].isna().any() or df[fov_col].astype(str).str.strip().eq("").any():
        raise ValueError(f"fov_col {fov_col!r} contains missing or blank values")
    try:
        xy_all = df[[x_col, y_col]].to_numpy(dtype=float)
        feat_all = df[feature_cols].to_numpy(dtype=float)
    except (ValueError, TypeError) as exc:
        raise ValueError("Coordinate and feature columns must be numeric") from exc
    if not np.isfinite(xy_all).all():
        raise ValueError("Spatial coordinates contain NaN or Inf values")
    if not np.isfinite(feat_all).all():
        raise ValueError("Feature columns contain NaN or Inf values")

    lag_parts = []
    n_isolated_cells = 0
    n_fovs = int(df[fov_col].astype(str).nunique())

    for _, grp in df.groupby(fov_col, sort=True):
        coords = grp[[x_col, y_col]].to_numpy(dtype=float)
        expr = grp[feature_cols].to_numpy(dtype=float)
        n = len(grp)
        tree = BallTree(coords, metric="euclidean")
        ind, dist = tree.query_radius(coords, r=float(radius), return_distance=True)

        # Build sparse CSR row-normalized inverse-distance weight matrix (zero dense n x n allocation!)
        row_idx_list: list[int] = []
        col_idx_list: list[int] = []
        data_list: list[float] = []
        for row, (cols, vals) in enumerate(zip(ind, dist)):
            mask = cols != row
            cols = cols[mask]
            vals = vals[mask]
            if len(vals) == 0:
                n_isolated_cells += 1
                row_idx_list.append(row)
                col_idx_list.append(row)
                data_list.append(1.0)
            elif len(vals) == 1:
                row_idx_list.append(row)
                col_idx_list.append(int(cols[0]))
                data_list.append(1.0)
            else:
                span = float(vals.max() - vals.min())
                if span > 1e-9:
                    w = (vals.max() - vals) / span
                else:
                    w = np.ones_like(vals, dtype=float)
                w_sum = float(w.sum())
                w = w / w_sum if w_sum > 0 else np.ones_like(vals, dtype=float) / len(vals)
                row_idx_list.extend([row] * len(cols))
                col_idx_list.extend(cols.astype(int).tolist())
                data_list.extend(w.tolist())

        weights_csr = sparse.csr_matrix(
            (np.asarray(data_list, dtype=float), (np.asarray(row_idx_list, dtype=np.int32), np.asarray(col_idx_list, dtype=np.int32))),
            shape=(n, n),
        )
        lag_mat = weights_csr @ expr
        lag_parts.append(pd.DataFrame(lag_mat, index=grp.index, columns=feature_cols))

    lag_df = pd.concat(lag_parts, axis=0).reindex(df.index)
    n_clust_req = int(n_clusters)
    n_clust_eff = max(2, min(n_clust_req, len(df)))
    km = KMeans(n_clusters=n_clust_eff, random_state=int(random_state), n_init=10)
    raw_lbl = km.fit_predict(lag_df.to_numpy(dtype=float))

    vc = pd.Series(raw_lbl).value_counts().to_dict()
    order = [k for k, _ in sorted(vc.items(), key=lambda kv: (-int(kv[1]), int(kv[0])))]
    lbl_map = {old: f"TCC{i + 1}" for i, old in enumerate(order)}
    tcc_labels = pd.Series(raw_lbl).map(lbl_map).to_numpy()

    assignments = pd.DataFrame({
        cid_out_col: df[cid_out_col].astype(str).values,
        fov_col: df[fov_col].astype(str).values,
        x_col: df[x_col].values,
        y_col: df[y_col].values,
        "TCC": tcc_labels,
    })

    profiles = lag_df.copy()
    profiles["TCC"] = tcc_labels
    tcc_profiles = profiles.groupby("TCC", sort=True)[feature_cols].median().reset_index()

    lag_out = lag_df.copy()
    lag_out.insert(0, cid_out_col, df[cid_out_col].astype(str).values)

    params_used = {
        "x_col": x_col,
        "y_col": y_col,
        "fov_col": fov_col,
        "cell_id_col": cid_out_col,
        "radius": float(radius),
        "n_clusters_requested": n_clust_req,
        "n_clusters_effective": int(n_clust_eff),
        "random_state": int(random_state),
        "weights_storage": "scipy.sparse.csr_matrix",
        "n_cells": int(len(df)),
        "n_fovs": int(n_fovs),
        "n_features": int(len(feature_cols)),
        "n_isolated_cells": int(n_isolated_cells),
        "sklearn_version": sklearn.__version__,
        "scipy_version": scipy.__version__,
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": "BallTree_sparse_CSR_spatial_lag + KMeans_TCC",
    }

    return {
        "lag_matrix": lag_out,
        "assignments": assignments,
        "tcc_profiles": tcc_profiles,
        "params_used": params_used,
    }
