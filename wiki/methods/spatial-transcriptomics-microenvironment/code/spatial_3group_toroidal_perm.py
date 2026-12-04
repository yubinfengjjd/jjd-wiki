"""Spatial three-group parent-set niche contrast with standard 3-group and masked 2D toroidal-shift permutations.

Implements the exact two-level parent-set niche stratification:
  - Parent_A = parent_a > mean(parent_a)
  - Parent_B = parent_b > mean(parent_b)
  - Target_A = Parent_A & (target_a > mean(target_a[Parent_A]))
  - Target_B = Parent_B & (target_b > mean(target_b[Parent_B]))
  - Group1   = Target_A & Target_B
  - Group2   = (Parent_A & Parent_B) & (~Group1)
  - Group3   = ~(Parent_A & Parent_B)  ("other")

Statistical inference is explicitly scoped to `within_slice_spatial_sensitivity`
(spot-level observations within one Visium slice are spatially autocorrelated and
do NOT constitute independent patient-level replicates).
"""

from __future__ import annotations

import numpy as np
import pandas as pd


def run_spatial_3group_toroidal_perm(
    spot_df: pd.DataFrame,
    parent_a_col: str,
    parent_b_col: str,
    target_a_col: str,
    target_b_col: str,
    outcome_col: str,
    row_col: str = "array_row",
    col_col: str = "array_col",
    n_perm: int = 1000,
    min_group_spots: int = 5,
    max_torus_shifts: int | None = None,
    seed: int = 123,
) -> dict:
    """Run two-level parent-set 3-group niche stratification with label and toroidal permutations.

    Production defaults stay in the function signature (`n_perm=1000`, `min_group_spots=5`);
    verification drivers explicitly pass small-fixture overrides.
    """
    required = [parent_a_col, parent_b_col, target_a_col, target_b_col, outcome_col, row_col, col_col]
    missing = [c for c in required if c not in spot_df.columns]
    if missing:
        raise ValueError(f"Missing required columns in spot_df: {missing}")
    if n_perm < 10:
        raise ValueError("n_perm must be >= 10")
    if min_group_spots < 2:
        raise ValueError("min_group_spots must be >= 2")

    df = spot_df[required].dropna().copy()
    n_spots = len(df)
    if n_spots < 3 * min_group_spots:
        raise ValueError(f"Insufficient non-NA spots ({n_spots}) for min_group_spots={min_group_spots}")

    pa = df[parent_a_col].to_numpy(dtype=float)
    pb = df[parent_b_col].to_numpy(dtype=float)
    ta = df[target_a_col].to_numpy(dtype=float)
    tb = df[target_b_col].to_numpy(dtype=float)
    y = df[outcome_col].to_numpy(dtype=float)
    rows = df[row_col].to_numpy(dtype=int)
    cols = df[col_col].to_numpy(dtype=int)

    # Exact two-level parent-set rule
    parent_a_mask = pa > float(np.mean(pa))
    parent_b_mask = pb > float(np.mean(pb))
    if not np.any(parent_a_mask) or not np.any(parent_b_mask):
        raise ValueError("Parent_A or Parent_B mask is empty under slice-mean threshold")

    thr_ta = float(np.mean(ta[parent_a_mask]))
    thr_tb = float(np.mean(tb[parent_b_mask]))
    target_a_mask = parent_a_mask & (ta > thr_ta)
    target_b_mask = parent_b_mask & (tb > thr_tb)

    g1_mask = target_a_mask & target_b_mask
    parent_both = parent_a_mask & parent_b_mask
    g2_mask = parent_both & (~g1_mask)
    g3_mask = ~parent_both

    # Labels: 1=Group1, 2=Group2, 3=other
    labels = np.full(n_spots, 3, dtype=np.int8)
    labels[g1_mask] = 1
    labels[g2_mask] = 2

    n_g1 = int(np.sum(g1_mask))
    n_g2 = int(np.sum(g2_mask))
    n_g3 = int(np.sum(g3_mask))
    if n_g1 + n_g2 + n_g3 != n_spots:
        raise RuntimeError("Group partition invariant violated")
    if n_g1 < min_group_spots or n_g2 < min_group_spots:
        raise ValueError(
            f"Group1 (n={n_g1}) or Group2 (n={n_g2}) has fewer than min_group_spots={min_group_spots}"
        )

    mean_g1 = float(np.mean(y[g1_mask]))
    mean_g2 = float(np.mean(y[g2_mask]))
    mean_g3 = float(np.mean(y[g3_mask])) if n_g3 > 0 else float("nan")
    obs_diff = mean_g1 - mean_g2

    # 1) Upper-tailed 3-group label permutation keeping `other` in the full spot pool
    rng = np.random.default_rng(int(seed))
    null_std = np.empty(int(n_perm), dtype=float)
    for k in range(int(n_perm)):
        perm_lbl = rng.permutation(labels)
        null_std[k] = float(np.mean(y[perm_lbl == 1]) - np.mean(y[perm_lbl == 2]))
    n_ge_std = int(np.sum(null_std >= obs_diff))
    p_std = float((n_ge_std + 1) / (int(n_perm) + 1))

    # 2) Masked 2D (R x C) toroidal shift permutation preserving spatial autocorrelation
    r0 = rows - int(np.min(rows))
    c0 = cols - int(np.min(cols))
    R = int(np.max(r0)) + 1
    C = int(np.max(c0)) + 1

    valid_grid = np.zeros((R, C), dtype=bool)
    y_grid = np.full((R, C), np.nan, dtype=float)
    g1_grid = np.zeros((R, C), dtype=bool)
    g2_grid = np.zeros((R, C), dtype=bool)

    valid_grid[r0, c0] = True
    y_grid[r0, c0] = y
    g1_grid[r0, c0] = g1_mask
    g2_grid[r0, c0] = g2_mask

    all_shifts = [(dr, dc) for dr in range(R) for dc in range(C) if not (dr == 0 and dc == 0)]
    torus_mode = "exhaustive_nonzero_shifts"
    if max_torus_shifts is not None and len(all_shifts) > int(max_torus_shifts):
        sel_idx = rng.choice(len(all_shifts), size=int(max_torus_shifts), replace=False)
        all_shifts = [all_shifts[i] for i in sel_idx]
        torus_mode = f"random_subset_{int(max_torus_shifts)}_shifts"

    null_torus = []
    for dr, dc in all_shifts:
        s_g1 = np.roll(np.roll(g1_grid, dr, axis=0), dc, axis=1) & valid_grid
        s_g2 = np.roll(np.roll(g2_grid, dr, axis=0), dc, axis=1) & valid_grid
        c1 = int(np.sum(s_g1))
        c2 = int(np.sum(s_g2))
        if c1 >= min_group_spots and c2 >= min_group_spots:
            d_val = float(np.mean(y_grid[s_g1]) - np.mean(y_grid[s_g2]))
            null_torus.append(d_val)

    n_valid_torus = len(null_torus)
    if n_valid_torus > 0:
        null_torus_arr = np.asarray(null_torus, dtype=float)
        n_ge_torus = int(np.sum(null_torus_arr >= obs_diff))
        p_torus = float((n_ge_torus + 1) / (n_valid_torus + 1))
    else:
        n_ge_torus = 0
        p_torus = float("nan")

    group_names = np.where(labels == 1, "Group1_TargetBoth", np.where(labels == 2, "Group2_ParentBothOnly", "Group3_Other"))
    spot_assignments = df.copy()
    spot_assignments["niche_group"] = group_names

    summary = {
        "n_spots": n_spots,
        "n_group1": n_g1,
        "n_group2": n_g2,
        "n_other": n_g3,
        "mean_group1": mean_g1,
        "mean_group2": mean_g2,
        "mean_other": mean_g3,
        "obs_diff_g1_minus_g2": obs_diff,
        "n_perm_std": int(n_perm),
        "n_ge_std": n_ge_std,
        "p_std_upper": p_std,
        "grid_shape": [R, C],
        "n_candidate_torus_shifts": len(all_shifts),
        "n_valid_torus_shifts": n_valid_torus,
        "n_ge_torus": n_ge_torus,
        "p_torus_upper": p_torus,
        "inference_unit": "within_slice_spatial_sensitivity",
    }

    params_used = {
        "parent_a_col": parent_a_col,
        "parent_b_col": parent_b_col,
        "target_a_col": target_a_col,
        "target_b_col": target_b_col,
        "outcome_col": outcome_col,
        "row_col": row_col,
        "col_col": col_col,
        "n_perm": int(n_perm),
        "min_group_spots": int(min_group_spots),
        "max_torus_shifts": max_torus_shifts,
        "torus_mode": torus_mode,
        "n_valid_torus_shifts": n_valid_torus,
        "tail": "upper_ge_obs_diff",
        "other_kept_in_pool": True,
        "inference_unit": "within_slice_spatial_sensitivity",
        "seed": int(seed),
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": "two_level_parent_set_3group_label_and_masked_2d_toroidal_shift_perm",
    }

    return {
        "summary": summary,
        "spot_assignments": spot_assignments,
        "params_used": params_used,
    }
