#!/usr/bin/env python3
"""Verification script for spatial-transcriptomics-microenvironment/spottedpy-native-hotspot."""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd
from anndata import AnnData

ap = argparse.ArgumentParser()
ap.add_argument("--code", required=True)
ap.add_argument("--example", required=True)
ap.add_argument("--out", required=True)
args = ap.parse_args()

sys.path.insert(0, args.code)
from spottedpy_native_hotspot import run_spottedpy_native_hotspot

out_dir = Path(args.out)
out_dir.mkdir(parents=True, exist_ok=True)
df = pd.read_csv(Path(args.example) / "arthritis_visium_spots_slice.csv")

obs = df.copy()
obs.index = obs["spot_id"].astype(str)
obs["batch"] = "slide1"
feature_cols = ["CNBP+ macrophage", "Other myeloid", "CD56+CD16- NK", "RGS10+ T", "ANXA1_FPR3"]
adata = AnnData(X=df[feature_cols].to_numpy(dtype=float), obs=obs)
adata.var_names = [f"feature_{i}" for i in range(adata.n_vars)]
adata.obsm["spatial"] = df[["image_col", "image_row"]].to_numpy(dtype=float)

try:
    run_spottedpy_native_hotspot(
        adata,
        primary_variables=["CNBP+ macrophage"],
        comparison_variables=["Other myeloid"],
        permutation=1,
        empty_hotspot_default_to_max_distance=True,
    )
    raise AssertionError("empty_hotspot_default_to_max_distance=True did not raise ValueError")
except ValueError:
    pass

res = run_spottedpy_native_hotspot(
    adata,
    primary_variables=["CNBP+ macrophage"],
    comparison_variables=["Other myeloid", "CD56+CD16- NK"],
    neighbours_parameters=8,
    p_value=0.05,
    relative_to_batch=True,
    hotspot_number=True,
    split_by_slide_in_batch=True,
    empty_hotspot_default_to_max_distance=False,
    permutation=99,
    seed_number=100,
    batch_col="batch",
)

assert set(res) >= {"adata", "distances", "params_used"}
distances = res["distances"]
params = res["params_used"]
assert isinstance(distances, pd.DataFrame) and len(distances) > 0
assert np.isfinite(distances["min_distance"].to_numpy(dtype=float)).all()
assert (distances["min_distance"].to_numpy(dtype=float) >= 0).all()
assert params["neighbours_parameters"] == 8
assert params["p_value"] == 0.05
assert params["relative_to_batch"] is True
assert params["hotspot_number"] is True
assert params["split_by_slide_in_batch"] is True
assert params["empty_hotspot_default_to_max_distance"] is False
assert params["permutation"] == 99
assert params["seed_number"] == 100
assert params["batch_col"] == "batch"
assert params["primary_variables"] == ["CNBP+ macrophage"]
assert params["comparison_variables"] == ["Other myeloid", "CD56+CD16- NK"]
assert "CNBP+ macrophage_hot" in res["adata"].obs.columns
assert "Other myeloid_hot" in res["adata"].obs.columns

distances.to_csv(out_dir / "spottedpy_native_distances.csv", index=False)
hot_counts = {
    col: int(res["adata"].obs[col].notna().sum())
    for col in ["CNBP+ macrophage_hot", "Other myeloid_hot", "CD56+CD16- NK_hot"]
}
(out_dir / "checks.json").write_text(
    json.dumps(
        {
            "scope": f"Real GSM7146857 arthritis PsA Visium slice ({len(df)} spots); verified native spottedpy create_hotspots plus calculateDistances using generated *_hot columns, explicit permutation=99, and no empty-hotspot max-distance fallback.",
            "checks": [
                f"spots={len(df)}",
                f"distance_rows={len(distances)}",
                "distances_finite_nonnegative=true",
                f"hotspot_counts={hot_counts}",
                "params_used_complete=true",
                "empty_hotspot_max_distance_rejected=true",
            ],
        },
        indent=2,
    ),
    encoding="utf-8",
)
