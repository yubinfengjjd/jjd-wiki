"""Verification driver for spatial-3group-toroidal-perm."""

import argparse
import json
from pathlib import Path
import sys

import numpy as np
import pandas as pd

parser = argparse.ArgumentParser()
parser.add_argument("--code", required=True)
parser.add_argument("--example", required=True)
parser.add_argument("--out", required=True)
args = parser.parse_args()

out_dir = Path(args.out)
out_dir.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, args.code)

from spatial_3group_toroidal_perm import run_spatial_3group_toroidal_perm

rng = np.random.default_rng(2026)

# Synthetic 10x10 irregular tissue mask (remove corner cutouts to mimic real Visium tissue boundary)
records = []
for r in range(10):
    for c in range(10):
        if (r + c < 2) or (r + c > 16):
            continue
        in_parent = (2 <= r <= 7) and (2 <= c <= 7)
        in_target = (3 <= r <= 5) and (3 <= c <= 5)
        pa = (2.5 if in_parent else 0.3) + rng.normal(0, 0.15)
        pb = (2.4 if in_parent else 0.4) + rng.normal(0, 0.15)
        ta = (3.2 if in_target else (1.0 if in_parent else 0.2)) + rng.normal(0, 0.15)
        tb = (3.1 if in_target else (1.1 if in_parent else 0.2)) + rng.normal(0, 0.15)
        # Outcome elevated specifically in Group1 (target niche)
        outcome = (4.0 if in_target else (1.8 if in_parent else 0.9)) + rng.normal(0, 0.25)
        records.append({
            "spot_id": f"SPOT_{r}_{c}",
            "array_row": r,
            "array_col": c,
            "parent_myeloid": pa,
            "parent_nk": pb,
            "target_cnbp_mye": ta,
            "target_cd56_nk": tb,
            "pathway_score": outcome,
        })

spot_df = pd.DataFrame(records)

# Explicitly pass small-fixture parameters (production defaults stay n_perm=1000, min_group_spots=5)
res = run_spatial_3group_toroidal_perm(
    spot_df=spot_df,
    parent_a_col="parent_myeloid",
    parent_b_col="parent_nk",
    target_a_col="target_cnbp_mye",
    target_b_col="target_cd56_nk",
    outcome_col="pathway_score",
    row_col="array_row",
    col_col="array_col",
    n_perm=50,
    min_group_spots=3,
    seed=123,
)

s = res["summary"]
p = res["params_used"]

assert s["n_group1"] + s["n_group2"] + s["n_other"] == s["n_spots"]
assert s["n_group1"] >= 3 and s["n_group2"] >= 3 and s["n_other"] > 0
assert s["obs_diff_g1_minus_g2"] > 1.0
assert 0.0 < s["p_std_upper"] <= 1.0
assert s["n_valid_torus_shifts"] > 0
assert 0.0 < s["p_torus_upper"] <= 1.0
assert s["inference_unit"] == "within_slice_spatial_sensitivity"
assert p["inference_unit"] == "within_slice_spatial_sensitivity"
assert p["other_kept_in_pool"] is True
assert p["n_valid_torus_shifts"] == s["n_valid_torus_shifts"]

(out_dir / "summary.json").write_text(json.dumps(s, indent=2), encoding="utf-8")
(out_dir / "params_used.json").write_text(json.dumps(p, indent=2), encoding="utf-8")

checks = {
    "scope": "Synthetic 10x10 irregular-masked Visium grid (explicit n_perm=50, min_group_spots=3); verified two-level parent-set 3-group partition, upper-tailed 3-group label permutation keeping other in pool, masked 2D toroidal-shift permutation, and within_slice_spatial_sensitivity scope.",
    "checks": [
        f"n_spots={s['n_spots']} (g1={s['n_group1']}, g2={s['n_group2']}, other={s['n_other']})",
        f"obs_diff={s['obs_diff_g1_minus_g2']:.3f}, p_std_upper={s['p_std_upper']:.4f}, p_torus_upper={s['p_torus_upper']:.4f}",
        f"n_valid_torus_shifts={s['n_valid_torus_shifts']}/{s['n_candidate_torus_shifts']}",
        f"inference_unit={s['inference_unit']}",
    ],
}
(out_dir / "checks.json").write_text(json.dumps(checks, indent=2), encoding="utf-8")
print(f"VERIFY_PASS spatial_3group_toroidal_perm obs_diff={s['obs_diff_g1_minus_g2']:.3f} p_std={s['p_std_upper']:.4f} p_torus={s['p_torus_upper']:.4f} valid_torus={s['n_valid_torus_shifts']}")
