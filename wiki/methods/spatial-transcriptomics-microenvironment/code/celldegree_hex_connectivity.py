"""Visium 6-nearest-neighbor hexagonal heterotypic cellular connectivity (CellDegree).

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 3C/G).
Tier-2 upgrade:
- Removed paper-specific column defaults (source_col / partner_cols must be explicitly supplied).
- Exposed min_threshold / barcode_col and strict missing-column / finite-value validation.
- Exact index-based self-exclusion handles tied/coincident coordinates deterministically
  (never counts a spot as its own neighbor).
- Backward-compatible pandas.DataFrame return with params_used attached at df.attrs["params_used"]
  (optional return_params=True returns {"degrees": df, "params_used": params_used}).
"""
from __future__ import annotations

from collections.abc import Sequence

import numpy as np
import pandas as pd
import scipy
from scipy.spatial import cKDTree


def run_celldegree_hex(
    spot_df: pd.DataFrame,
    *,
    source_col: str | None = None,
    partner_cols: Sequence[str] | None = None,
    x_col: str = "x",
    y_col: str = "y",
    k_neighbors: int = 6,
    active_quantile: float = 0.72,
    max_threshold: float = 0.30,
    min_threshold: float = 0.08,
    barcode_col: str = "barcode",
    return_params: bool = False,
) -> pd.DataFrame | dict[str, object]:
    if not isinstance(spot_df, pd.DataFrame) or len(spot_df) < 2:
        raise ValueError("spot_df must be a DataFrame with at least 2 spots")
    if not isinstance(source_col, str) or not source_col.strip():
        raise ValueError("source_col must be explicitly provided as a non-empty column name")
    if partner_cols is None or isinstance(partner_cols, (str, bytes)):
        raise ValueError("partner_cols must be explicitly provided as a non-empty sequence of column names")
    partners = list(dict.fromkeys(str(p) for p in partner_cols))
    if not partners or any(not p.strip() for p in partners):
        raise ValueError("partner_cols must be a non-empty sequence of non-empty column names")
    if not isinstance(return_params, bool):
        raise ValueError("return_params must be a boolean")

    if isinstance(k_neighbors, bool) or not isinstance(k_neighbors, (int, np.integer)) or int(k_neighbors) < 1:
        raise ValueError(f"k_neighbors must be an integer >= 1; got {k_neighbors!r}")
    for name, val in [
        ("active_quantile", active_quantile),
        ("min_threshold", min_threshold),
        ("max_threshold", max_threshold),
    ]:
        if isinstance(val, bool) or not isinstance(val, (int, float, np.number)) or not np.isfinite(float(val)):
            raise ValueError(f"{name} must be a finite number; got {val!r}")
    if not (0.0 <= float(active_quantile) <= 1.0):
        raise ValueError(f"active_quantile must be in [0, 1]; got {active_quantile!r}")
    if float(min_threshold) < 0.0 or float(min_threshold) > float(max_threshold):
        raise ValueError(
            f"Thresholds must satisfy 0 <= min_threshold <= max_threshold; got ({min_threshold}, {max_threshold})"
        )

    required = [barcode_col, x_col, y_col, source_col, *partners]
    missing = [c for c in required if c not in spot_df.columns]
    if missing:
        raise ValueError(f"spot_df missing required column(s): {missing}")

    barcodes = spot_df[barcode_col]
    if barcodes.isna().any() or barcodes.astype(str).str.strip().eq("").any() or barcodes.astype(str).duplicated().any():
        raise ValueError(f"barcode_col '{barcode_col}' must contain unique non-empty spot identifiers")

    coords = spot_df[[x_col, y_col]].apply(pd.to_numeric, errors="coerce").to_numpy(dtype=float)
    if not np.isfinite(coords).all():
        raise ValueError(f"Coordinate columns ({x_col}, {y_col}) must contain finite numeric values")

    n = len(spot_df)
    k_eff = min(int(k_neighbors), n - 1)
    tree = cKDTree(coords)
    _, raw_idx = tree.query(coords, k=k_eff + 1)
    if raw_idx.ndim == 1:
        raw_idx = raw_idx[:, None]

    # Exact index-based self-exclusion: NEVER blindly slice [:, 1:] (tied coords can put self at col >= 1)
    nbrs = np.empty((n, k_eff), dtype=int)
    n_self_excluded_via_tie_fallback = 0
    for i in range(n):
        row = raw_idx[i]
        if row[0] == i:
            nbrs[i] = row[1 : k_eff + 1]
        else:
            filtered = [int(j) for j in row if int(j) != i]
            if len(filtered) >= k_eff:
                nbrs[i] = filtered[:k_eff]
            else:
                # Exact deterministic fallback for heavily coincident coordinates
                d_all = np.hypot(coords[:, 0] - coords[i, 0], coords[:, 1] - coords[i, 1])
                d_all[i] = np.inf
                nbrs[i] = np.argsort(d_all, kind="mergesort")[:k_eff]
            n_self_excluded_via_tie_fallback += 1

    thresholds_used: dict[str, float] = {}

    def binarize(col: str) -> np.ndarray:
        v = pd.to_numeric(spot_df[col], errors="coerce").to_numpy(dtype=float)
        if not np.isfinite(v).all():
            raise ValueError(f"Score column '{col}' contains non-finite values")
        q_val = float(np.quantile(v, float(active_quantile)))
        thr = min(float(max_threshold), max(float(min_threshold), q_val))
        thresholds_used[col] = thr
        return (v >= thr).astype(int)

    src_active = binarize(source_col)
    out = pd.DataFrame({
        "barcode": barcodes.astype(str).to_numpy(),
        "x": coords[:, 0],
        "y": coords[:, 1],
        f"{source_col}_active": src_active,
    })
    for p in partners:
        p_act = binarize(p)
        deg = np.where(src_active == 1, p_act[nbrs].sum(axis=1), 0)
        out[f"{source_col}_{p}_degree"] = deg.astype(int)

    params_used = {
        "source_col": source_col,
        "partner_cols": partners,
        "x_col": x_col,
        "y_col": y_col,
        "barcode_col": barcode_col,
        "k_neighbors": int(k_neighbors),
        "k_effective": int(k_eff),
        "active_quantile": float(active_quantile),
        "min_threshold": float(min_threshold),
        "max_threshold": float(max_threshold),
        "thresholds_used": thresholds_used,
        "n_spots": int(n),
        "n_source_active": int(src_active.sum()),
        "n_tied_self_exclusion_rows": int(n_self_excluded_via_tie_fallback),
        "scipy_version": scipy.__version__,
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": "cKDTree_hex_heterotypic_celldegree",
    }
    out.attrs["params_used"] = params_used
    if return_params:
        return {"degrees": out, "params_used": params_used}
    return out
