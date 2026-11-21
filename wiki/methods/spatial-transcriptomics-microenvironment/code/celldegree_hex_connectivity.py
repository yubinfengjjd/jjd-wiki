"""Visium 6-nearest-neighbor hexagonal heterotypic cellular connectivity (CellDegree).

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 3C/G).
"""
from __future__ import annotations

import numpy as np
import pandas as pd
from scipy.spatial import cKDTree


def run_celldegree_hex(
    spot_df: pd.DataFrame,
    *,
    source_col: str = "TSPAN1_MC2",
    partner_cols: tuple[str, ...] = ("Fibroblasts", "Endothelials"),
    x_col: str = "x",
    y_col: str = "y",
    k_neighbors: int = 6,
    active_quantile: float = 0.72,
    max_threshold: float = 0.30,
) -> pd.DataFrame:
    coords = spot_df[[x_col, y_col]].to_numpy(dtype=float)
    n = len(spot_df)
    k = min(int(k_neighbors), n - 1)
    tree = cKDTree(coords)
    _, idx = tree.query(coords, k=k + 1)
    nbrs = idx[:, 1:]  # exclude self

    def binarize(col: str) -> np.ndarray:
        v = spot_df[col].to_numpy(dtype=float)
        thr = min(float(max_threshold), max(0.08, float(np.quantile(v, active_quantile))))
        return (v >= thr).astype(int)

    src_active = binarize(source_col)
    out = pd.DataFrame({
        "barcode": spot_df["barcode"].astype(str).values,
        "x": coords[:, 0],
        "y": coords[:, 1],
        f"{source_col}_active": src_active,
    })
    for p in partner_cols:
        if p in spot_df.columns:
            p_act = binarize(p)
            deg = np.where(src_active == 1, p_act[nbrs].sum(axis=1), 0)
            out[f"{source_col}_{p}_degree"] = deg
    return out
