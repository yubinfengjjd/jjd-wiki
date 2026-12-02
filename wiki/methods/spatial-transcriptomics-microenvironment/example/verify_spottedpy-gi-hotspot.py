#!/usr/bin/env python3
"""Verification script for spatial-transcriptomics-microenvironment/spottedpy-gi-hotspot."""
import argparse
import json
import sys
from pathlib import Path
import numpy as np
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("--code", required=True)
ap.add_argument("--example", required=True)
ap.add_argument("--out", required=True)
args = ap.parse_args()

sys.path.insert(0, args.code)
from spottedpy_gi_hotspot import run_spottedpy_gi_hotspot

out_dir = Path(args.out)
out_dir.mkdir(parents=True, exist_ok=True)
df = pd.read_csv(Path(args.example) / "arthritis_visium_spots_slice.csv")

res = run_spottedpy_gi_hotspot(
    df,
    primary_col="CNBP+ macrophage",
    comparison_cols=["ssGSEA_Glucose_metabolism", "ssGSEA_Pyruvate_metabolism", "ANXA1_FPR3"],
    coord_cols=("image_col", "image_row"),
    n_neighbors=8,
    p_thresh=0.05,
)

gi_df = res["spot_gi_stats"]
dist_df = res["hotspot_distances"]
tern_df = res["ternary_coords"]
params = res["params_used"]

assert len(gi_df) == len(df)
assert np.isfinite(gi_df["CNBP+ macrophage_gi_z"]).all()
assert len(dist_df) > 0 and (dist_df["min_distance"] >= 0).all()
pct_sum = tern_df["pct_primary_hot"] + tern_df["pct_primary_cold"] + tern_df["pct_anchor_hot"]
assert np.allclose(pct_sum, 1.0, atol=1e-6)
assert params["primary_col"] == "CNBP+ macrophage"
assert params["comparison_cols"] == ["ssGSEA_Glucose_metabolism", "ssGSEA_Pyruvate_metabolism", "ANXA1_FPR3"]
assert params["coord_cols"] == ["image_col", "image_row"]
assert params["n_neighbors"] == 8
assert params["p_thresh"] == 0.05
assert params["estimator"] == "simplified Getis-Ord Gi* reference implementation"

gi_df.to_csv(out_dir / "spottedpy_gi_stats.csv", index=False)
dist_df.to_csv(out_dir / "spottedpy_hotspot_distances.csv", index=False)
tern_df.to_csv(out_dir / "spottedpy_ternary_coords.csv", index=False)

n_hot = int((gi_df["CNBP+ macrophage_state"] == "hotspot").sum())
n_cold = int((gi_df["CNBP+ macrophage_state"] == "coldspot").sum())
(out_dir / "checks.json").write_text(
    json.dumps(
        {
            "scope": f"Real GSM7146857 arthritis PsA Visium slice ({len(df)} spots); verified simplified independent Getis-Ord Gi* reference hotspot/coldspot detection, pairwise hotspot distances, barycentric ternary coordinates, and explicit params_used.",
            "checks": [
                f"spots={len(gi_df)}",
                f"cnbp_hotspots={n_hot}, cnbp_coldspots={n_cold}",
                f"distance_rows={len(dist_df)}",
                "ternary_barycentric_sum_1=true",
                "params_used_recorded=true",
            ],
        },
        indent=2,
    ),
    encoding="utf-8",
)
