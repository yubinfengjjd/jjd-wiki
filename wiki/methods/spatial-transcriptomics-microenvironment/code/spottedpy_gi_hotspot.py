"""Simplified independent Getis-Ord Gi* Spatial Hotspot & Ternary Distance Analysis.

This is an explicit reference implementation used when the native ``spottedpy`` package is
unavailable; it is not native SpottedPy and must not be represented as the same estimator.
Derived from Wang et al. (Journal of Translational Medicine, 2026, PMC13169754) Visium spatial workflow.
Computes local Getis-Ord Gi* statistics over k-NN spatial graphs, identifies hotspot/coldspot
domains, computes Euclidean hotspot-to-hotspot distances, and projects spot proximity onto
barycentric ternary coordinates.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
from scipy.spatial import cKDTree
from scipy.stats import norm


def compute_getis_ord_gi_star(
    coords: np.ndarray,
    values: np.ndarray,
    n_neighbors: int = 8,
) -> tuple[np.ndarray, np.ndarray]:
    """Compute local Getis-Ord Gi* z-scores and two-sided p-values using k-NN binary weights."""
    n = len(values)
    x = np.asarray(values, dtype=float)
    x_bar = float(np.mean(x))
    s = float(np.std(x, ddof=0))
    if s <= 1e-12 or n < 3:
        return np.zeros(n, dtype=float), np.ones(n, dtype=float)

    k_eff = min(max(int(n_neighbors) + 1, 2), n)
    tree = cKDTree(coords)
    _, idx = tree.query(coords, k=k_eff)

    z_scores = np.zeros(n, dtype=float)
    for i in range(n):
        nbrs = idx[i]
        wi_sum = float(len(nbrs))
        wi_sq_sum = wi_sum
        num = float(np.sum(x[nbrs])) - x_bar * wi_sum
        denom_inner = max((n * wi_sq_sum - wi_sum * wi_sum) / max(n - 1, 1), 1e-12)
        z_scores[i] = num / (s * np.sqrt(denom_inner))

    p_vals = 2.0 * norm.sf(np.abs(z_scores))
    return z_scores, p_vals


def run_spottedpy_gi_hotspot(
    spots_df: pd.DataFrame,
    primary_col: str,
    comparison_cols: tuple[str, ...] | list[str],
    coord_cols: tuple[str, str] = ("image_col", "image_row"),
    n_neighbors: int = 8,
    p_thresh: float = 0.05,
    anchor_cols: tuple[str, str, str] | None = None,
) -> dict[str, object]:
    """Run SpottedPy Getis-Ord Gi* hotspot/coldspot detection, pairwise distances, and ternary coords."""
    df = spots_df.copy().reset_index(drop=True)
    coords = df[[coord_cols[0], coord_cols[1]]].to_numpy(dtype=float)

    all_cols = list(dict.fromkeys([primary_col, *comparison_cols]))
    if anchor_cols is not None:
        for c in anchor_cols:
            if c not in all_cols and c in df.columns:
                all_cols.append(c)

    spot_out = df[["spot_id", coord_cols[0], coord_cols[1]]].copy()
    for col in all_cols:
        z, p = compute_getis_ord_gi_star(coords, df[col].to_numpy(dtype=float), n_neighbors=n_neighbors)
        spot_out[f"{col}_gi_z"] = z
        spot_out[f"{col}_gi_p"] = p
        spot_out[f"{col}_state"] = np.where(
            (z > 0) & (p < p_thresh),
            "hotspot",
            np.where((z < 0) & (p < p_thresh), "coldspot", "neutral"),
        )

    # Fallback quantile hotspots if strict p_thresh yields <3 spots on small slices
    def _mask_state(col: str, target: str) -> np.ndarray:
        m = spot_out[f"{col}_state"].to_numpy() == target
        if m.sum() < 3:
            z = spot_out[f"{col}_gi_z"].to_numpy()
            q = np.quantile(z, 0.85 if target == "hotspot" else 0.15)
            m = z >= q if target == "hotspot" else z <= q
        return m

    prim_hot = _mask_state(primary_col, "hotspot")
    prim_cold = _mask_state(primary_col, "coldspot")

    dist_rows = []
    for comp in comparison_cols:
        comp_hot = _mask_state(comp, "hotspot")
        comp_tree = cKDTree(coords[comp_hot])
        for label, mask in [(f"{primary_col}_hot", prim_hot), (f"{primary_col}_cold", prim_cold)]:
            dists, _ = comp_tree.query(coords[mask], k=1)
            for sid, dval in zip(spot_out.loc[mask, "spot_id"], dists):
                dist_rows.append(
                    {
                        "spot_id": sid,
                        "primary_group": label,
                        "comparison_hotspot": comp,
                        "min_distance": float(dval),
                    }
                )
    distances_df = pd.DataFrame(dist_rows)

    # Compute barycentric ternary coordinates from inverse distance to 3 anchor domains
    hot_tree = cKDTree(coords[prim_hot])
    cold_tree = cKDTree(coords[prim_cold])
    third_col = anchor_cols[2] if (anchor_cols is not None and len(anchor_cols) >= 3) else comparison_cols[0]
    third_hot = _mask_state(third_col, "hotspot")
    third_tree = cKDTree(coords[third_hot])

    d1, _ = hot_tree.query(coords, k=1)
    d2, _ = cold_tree.query(coords, k=1)
    d3, _ = third_tree.query(coords, k=1)
    eps = 1e-6
    w1, w2, w3 = 1.0 / (d1 + eps), 1.0 / (d2 + eps), 1.0 / (d3 + eps)
    w_sum = w1 + w2 + w3
    ternary_df = pd.DataFrame(
        {
            "spot_id": spot_out["spot_id"],
            "dist_primary_hot": d1,
            "dist_primary_cold": d2,
            "dist_anchor_hot": d3,
            "pct_primary_hot": w1 / w_sum,
            "pct_primary_cold": w2 / w_sum,
            "pct_anchor_hot": w3 / w_sum,
        }
    )

    return {
        "spot_gi_stats": spot_out,
        "hotspot_distances": distances_df,
        "ternary_coords": ternary_df,
        "params_used": {
            "primary_col": primary_col,
            "comparison_cols": list(comparison_cols),
            "coord_cols": list(coord_cols),
            "n_neighbors": int(n_neighbors),
            "p_thresh": float(p_thresh),
            "anchor_cols": list(anchor_cols) if anchor_cols is not None else None,
            "estimator": "simplified Getis-Ord Gi* reference implementation",
        },
    }
