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

# 1) Invalid parameter & schema guards
for bad_kwargs in [
    {"n_neighbors": -2},
    {"n_neighbors": 0},
    {"p_thresh": -0.1},
    {"p_thresh": 0.0},
    {"p_thresh": 1.5},
    {"spot_id_col": "MISSING_SPOT_ID"},
    {"anchor_cols": ("CNBP+ macrophage", "ssGSEA_Glucose_metabolism", "NON_EXISTENT_ANCHOR")},
]:
    raised = False
    try:
        run_spottedpy_gi_hotspot(
            df,
            primary_col="CNBP+ macrophage",
            comparison_cols=["ssGSEA_Glucose_metabolism"],
            **bad_kwargs,
        )
    except ValueError:
        raised = True
    assert raised, f"Expected ValueError for {bad_kwargs}"

# Empty comparison_cols & NaN coords guards
for label, fn in [
    ("empty comparison_cols", lambda: run_spottedpy_gi_hotspot(df, primary_col="CNBP+ macrophage", comparison_cols=[])),
    ("NaN coord", lambda: run_spottedpy_gi_hotspot(df.assign(image_col=np.where(np.arange(len(df)) == 0, np.nan, df["image_col"])), primary_col="CNBP+ macrophage", comparison_cols=["ssGSEA_Glucose_metabolism"])),
]:
    raised = False
    try:
        fn()
    except ValueError:
        raised = True
    assert raised, f"Expected ValueError for {label}"

# 2) Default strict mode (allow_quantile_fallback=False): empty significant coldspot must NOT be fabricated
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
assert params["allow_quantile_fallback"] is False
assert "CNBP+ macrophage:coldspot" in params["empty_domains"]
assert "CNBP+ macrophage_cold" not in set(dist_df["primary_group"])
assert len(dist_df) > 0 and (dist_df["min_distance"] >= 0).all()
assert set(dist_df["domain_source"]) == {"significant"}
assert params["ternary_status"] == "incomplete_empty_significant_domain"
assert params["primary_col"] == "CNBP+ macrophage"
assert params["comparison_cols"] == ["ssGSEA_Glucose_metabolism", "ssGSEA_Pyruvate_metabolism", "ANXA1_FPR3"]
assert params["coord_cols"] == ["image_col", "image_row"]
assert params["spot_id_col"] == "spot_id"
assert params["n_spots"] == len(df)
assert params["n_neighbors"] == 8
assert params["p_thresh"] == 0.05
assert params["estimator"] == "simplified Getis-Ord Gi* reference implementation"

# 3) Explicit opt-in quantile fallback mode must clearly label domain_source="quantile_fallback"
res_fb = run_spottedpy_gi_hotspot(
    df,
    primary_col="CNBP+ macrophage",
    comparison_cols=["ssGSEA_Glucose_metabolism", "ssGSEA_Pyruvate_metabolism", "ANXA1_FPR3"],
    coord_cols=("image_col", "image_row"),
    n_neighbors=8,
    p_thresh=0.05,
    allow_quantile_fallback=True,
)
dist_fb = res_fb["hotspot_distances"]
tern_fb = res_fb["ternary_coords"]
params_fb = res_fb["params_used"]
assert params_fb["allow_quantile_fallback"] is True
assert params_fb["domain_source"] == "quantile_fallback"
assert "CNBP+ macrophage_cold" in set(dist_fb["primary_group"])
assert "quantile_fallback" in set(dist_fb["domain_source"])
pct_sum = tern_fb["pct_primary_hot"] + tern_fb["pct_primary_cold"] + tern_fb["pct_anchor_hot"]
assert np.allclose(pct_sum, 1.0, atol=1e-6)
assert set(tern_fb["domain_source"]) == {"quantile_fallback"}

gi_df.to_csv(out_dir / "spottedpy_gi_stats.csv", index=False)
dist_df.to_csv(out_dir / "spottedpy_hotspot_distances.csv", index=False)
tern_df.to_csv(out_dir / "spottedpy_ternary_coords.csv", index=False)
(out_dir / "params_used.json").write_text(json.dumps(params, indent=2), encoding="utf-8")

n_hot = int((gi_df["CNBP+ macrophage_state"] == "hotspot").sum())
n_cold = int((gi_df["CNBP+ macrophage_state"] == "coldspot").sum())
(out_dir / "checks.json").write_text(
    json.dumps(
        {
            "scope": f"Real GSM7146857 arthritis PsA Visium slice ({len(df)} spots); verified simplified independent Getis-Ord Gi* reference hotspot/coldspot detection, strict empty-domain non-fabrication, opt-in quantile fallback labeling, invalid parameter/schema rejection, and params_used.",
            "checks": [
                f"spots={len(gi_df)}",
                f"cnbp_hotspots={n_hot}, cnbp_coldspots={n_cold}",
                f"strict_distance_rows={len(dist_df)}",
                "empty_coldspot_not_fabricated=true",
                "opt_in_quantile_fallback_labeled=true",
                "negative_guards_passed=9",
                "params_used_recorded=true",
            ],
        },
        indent=2,
    ),
    encoding="utf-8",
)
