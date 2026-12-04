"""PCA variance contribution, feature loadings ranking, and 2D UMAP embedding for CyCIF proteomics.

Adapted from MIT-licensed scimap (tools/umap.py) and Nirmal et al., Cancer Discovery 2022
(02_umap_marker_gradients.py).
Three-layer governance compliant: configurable meta_cols (zero paper-hardcoded metadata columns),
exposed metric & umap_input ('features' or 'pca'), finite-value guards, zero silent n_pcs/n_neighbors
clamping (rejects out-of-range by default or records requested_* vs effective_* when allow_clamp=True),
and complete params_used receipt.
"""
from __future__ import annotations

import math

import numpy as np
import pandas as pd
import sklearn
import umap as umap_lib
from sklearn.decomposition import PCA


def run_cycif_pca_umap(
    cells_df: pd.DataFrame,
    feature_cols: list[str],
    *,
    cell_id_col: str | None = "cell_uid",
    meta_cols: list[str] | None = None,
    n_pcs: int = 10,
    n_neighbors: int = 15,
    min_dist: float = 0.1,
    metric: str = "euclidean",
    umap_input: str = "features",
    allow_clamp: bool = False,
    random_state: int = 42,
) -> dict:
    """Compute PCA scree/loadings and 2D UMAP embedding on scaled single-cell marker features."""
    if not isinstance(cells_df, pd.DataFrame) or len(cells_df) < 3:
        raise ValueError("cells_df must be a DataFrame with at least 3 cells")
    if not isinstance(feature_cols, (list, tuple)) or len(feature_cols) < 2:
        raise ValueError("feature_cols must be a list/tuple of at least 2 column names")
    feature_cols = list(feature_cols)
    if any(not isinstance(c, str) or not c.strip() for c in feature_cols) or len(set(feature_cols)) != len(feature_cols):
        raise ValueError("feature_cols must contain unique non-empty column names")
    missing = [c for c in feature_cols if c not in cells_df.columns]
    if missing:
        raise ValueError(f"Missing feature columns: {sorted(missing)}")

    if meta_cols is not None:
        if not isinstance(meta_cols, (list, tuple)) or any(not isinstance(c, str) or not c.strip() for c in meta_cols):
            raise ValueError("meta_cols must be None or a list of non-empty column names")
        meta_cols = list(meta_cols)
        miss_meta = [c for c in meta_cols if c not in cells_df.columns]
        if miss_meta:
            raise ValueError(f"Missing declared meta_cols: {sorted(miss_meta)}")

    if isinstance(n_pcs, bool) or not isinstance(n_pcs, (int, np.integer)) or int(n_pcs) < 2:
        raise ValueError("n_pcs must be an integer >= 2")
    if isinstance(n_neighbors, bool) or not isinstance(n_neighbors, (int, np.integer)) or int(n_neighbors) < 2:
        raise ValueError("n_neighbors must be an integer >= 2")
    if isinstance(min_dist, bool) or not isinstance(min_dist, (int, float)) or not math.isfinite(float(min_dist)) or float(min_dist) < 0:
        raise ValueError("min_dist must be a non-negative finite float")
    if not isinstance(metric, str) or not metric.strip():
        raise ValueError("metric must be a non-empty distance metric name")
    if umap_input not in ("features", "pca"):
        raise ValueError("umap_input must be 'features' or 'pca'")
    if not isinstance(allow_clamp, bool):
        raise ValueError("allow_clamp must be boolean")

    df = cells_df.reset_index(drop=True).copy()
    if cell_id_col is None:
        id_col_out = "cell_id"
        df[id_col_out] = [f"cell_{i}" for i in range(len(df))]
        cell_id_source = "auto_generated"
    else:
        if not isinstance(cell_id_col, str) or not cell_id_col.strip():
            raise ValueError("cell_id_col must be None or a non-empty column name")
        if cell_id_col not in df.columns:
            raise ValueError(
                f"Declared cell_id_col {cell_id_col!r} is absent from cells_df; refusing silent auto-generation "
                "(pass cell_id_col=None explicitly to auto-generate sequential IDs)"
            )
        cid = df[cell_id_col]
        if cid.isna().any() or cid.astype(str).str.strip().eq("").any():
            raise ValueError(f"cell_id_col {cell_id_col!r} contains missing or blank values")
        if cid.astype(str).duplicated().any():
            raise ValueError(f"cell_id_col {cell_id_col!r} contains duplicate cell IDs")
        df[cell_id_col] = cid.astype(str)
        id_col_out = cell_id_col
        cell_id_source = f"column:{cell_id_col}"

    # Validate every feature column is numeric and finite before PCA/UMAP
    for col in feature_cols:
        s = df[col]
        if s.isna().any():
            raise ValueError(f"Feature column {col!r} contains missing values (NaN/None)")
        try:
            v = pd.to_numeric(s, errors="raise").to_numpy(dtype=float)
        except (ValueError, TypeError) as exc:
            raise ValueError(f"Feature column {col!r} must be numeric") from exc
        if not np.isfinite(v).all():
            raise ValueError(f"Feature column {col!r} contains non-finite values (NaN/Inf)")

    mat = df[feature_cols].to_numpy(dtype=float)
    req_n_pcs = int(n_pcs)
    max_pcs = min(mat.shape[1], mat.shape[0] - 1)
    if req_n_pcs > max_pcs:
        if not allow_clamp:
            raise ValueError(
                f"Requested n_pcs ({req_n_pcs}) exceeds maximum allowed ({max_pcs} from {mat.shape[0]} cells x {mat.shape[1]} features); "
                "refusing silent truncation (set allow_clamp=True explicitly to opt in)"
            )
        eff_n_pcs = max(2, max_pcs)
    else:
        eff_n_pcs = req_n_pcs

    req_n_neighbors = int(n_neighbors)
    max_neighbors = len(df) - 1
    if req_n_neighbors > max_neighbors:
        if not allow_clamp:
            raise ValueError(
                f"Requested n_neighbors ({req_n_neighbors}) exceeds maximum allowed ({max_neighbors} for {len(df)} cells); "
                "refusing silent clamping (set allow_clamp=True explicitly to opt in)"
            )
        eff_n_neighbors = max(2, max_neighbors)
    else:
        eff_n_neighbors = req_n_neighbors

    pca = PCA(n_components=eff_n_pcs, random_state=int(random_state))
    pcs = pca.fit_transform(mat)

    scree_df = pd.DataFrame({
        "PC": [f"PC{i + 1}" for i in range(eff_n_pcs)],
        "pc_num": np.arange(1, eff_n_pcs + 1),
        "explained_variance_ratio": np.round(pca.explained_variance_ratio_, 6),
        "cumulative_variance_ratio": np.round(np.cumsum(pca.explained_variance_ratio_), 6),
    })

    loadings_df = pd.DataFrame({
        "feature": feature_cols,
        "PC1_loading": np.round(pca.components_[0], 6),
        "PC2_loading": np.round(pca.components_[1], 6),
        "abs_PC1": np.round(np.abs(pca.components_[0]), 6),
        "abs_PC2": np.round(np.abs(pca.components_[1]), 6),
    }).sort_values("abs_PC1", ascending=False).reset_index(drop=True)

    umap_mat = pcs if umap_input == "pca" else mat
    reducer = umap_lib.UMAP(
        n_neighbors=eff_n_neighbors,
        n_components=2,
        metric=metric,
        min_dist=float(min_dist),
        random_state=int(random_state),
    )
    emb = reducer.fit_transform(umap_mat)

    embedding_df = pd.DataFrame({
        id_col_out: df[id_col_out].values,
        "PC1": np.round(pcs[:, 0], 5),
        "PC2": np.round(pcs[:, 1], 5),
        "UMAP_1": np.round(emb[:, 0], 5),
        "UMAP_2": np.round(emb[:, 1], 5),
    })
    carried_meta: list[str] = []
    if meta_cols:
        for mc in meta_cols:
            if mc not in embedding_df.columns:
                embedding_df[mc] = df[mc].values
                carried_meta.append(mc)

    params_used = {
        "cell_id_col": id_col_out,
        "cell_id_source": cell_id_source,
        "n_features": int(len(feature_cols)),
        "n_cells": int(len(df)),
        "meta_cols": carried_meta,
        "requested_n_pcs": req_n_pcs,
        "effective_n_pcs": eff_n_pcs,
        "requested_n_neighbors": req_n_neighbors,
        "effective_n_neighbors": eff_n_neighbors,
        "allow_clamp": allow_clamp,
        "min_dist": float(min_dist),
        "metric": metric,
        "umap_input": umap_input,
        "random_state": int(random_state),
        "sklearn_version": sklearn.__version__,
        "umap_version": getattr(umap_lib, "__version__", "unknown"),
        "pandas_version": pd.__version__,
        "numpy_version": np.__version__,
        "estimator": f"sklearn PCA(n={eff_n_pcs}) + umap-learn UMAP(input={umap_input}, metric={metric}, k={eff_n_neighbors})",
    }

    return {
        "pca_scree": scree_df,
        "pca_loadings": loadings_df,
        "embedding": embedding_df,
        "params_used": params_used,
    }
