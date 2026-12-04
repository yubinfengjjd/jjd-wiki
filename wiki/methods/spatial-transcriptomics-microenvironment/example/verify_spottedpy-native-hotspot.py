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

# Negative guards: empty_hotspot_default_to_max_distance=True and missing score column must raise ValueError
for bad_kwargs in [
    dict(primary_variables=["CNBP+ macrophage"], comparison_variables=["Other myeloid"], permutation=1, empty_hotspot_default_to_max_distance=True),
    dict(primary_variables=["NONEXISTENT_SCORE"], comparison_variables=["Other myeloid"], permutation=1),
]:
    try:
        run_spottedpy_native_hotspot(adata, **bad_kwargs)
        raise AssertionError(f"Expected ValueError for {bad_kwargs}")
    except ValueError:
        pass

# 1) Default hot-only unidirectional run (explicit small permutation=99; production default stays 999)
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
assert "primary_index" in distances.columns
assert set(distances["primary_index"]).issubset(set(obs.index))
assert np.isfinite(distances["min_distance"].to_numpy(dtype=float)).all()
assert (distances["min_distance"].to_numpy(dtype=float) >= 0).all()
assert params["neighbours_parameters"] == 8
assert params["p_value"] == 0.05
assert params["relative_to_batch"] is True
assert params["hotspot_number"] is True
assert params["split_by_slide_in_batch"] is True
assert params["empty_hotspot_default_to_max_distance"] is False
assert params["include_coldspots"] is False
assert params["bidirectional"] is False
assert params["permutation"] == 99
assert params["seed_number"] == 100
assert params["batch_col"] == "batch"
assert params["primary_variables"] == ["CNBP+ macrophage"]
assert params["comparison_variables"] == ["Other myeloid", "CD56+CD16- NK"]
assert params["primary_index_preserved"] is True
assert params["spottedpy_version"] and params["spottedpy_version"] != "unknown"
assert "CNBP+ macrophage_hot" in res["adata"].obs.columns
assert "Other myeloid_hot" in res["adata"].obs.columns

# 2) Coldspots + bidirectional hot/cold distance verification with primary_index preserved
res_bi = run_spottedpy_native_hotspot(
    adata,
    primary_variables=["CNBP+ macrophage"],
    comparison_variables=["Other myeloid"],
    neighbours_parameters=8,
    p_value=0.05,
    permutation=49,
    seed_number=100,
    batch_col="batch",
    include_coldspots=True,
    bidirectional=True,
)
dist_bi = res_bi["distances"]
params_bi = res_bi["params_used"]
assert "primary_index" in dist_bi.columns and "direction" in dist_bi.columns
assert set(dist_bi["direction"]) == {"primary_to_comparison", "comparison_to_primary"}
assert any(str(v).endswith("_cold") for v in dist_bi["primary_variable"].unique()) or any(str(v).endswith("_cold") for v in dist_bi["comparison_variable"].unique())
assert params_bi["include_coldspots"] is True and params_bi["bidirectional"] is True

distances.to_csv(out_dir / "spottedpy_native_distances.csv", index=False)
dist_bi.to_csv(out_dir / "spottedpy_native_bidirectional_hot_cold_distances.csv", index=False)
(out_dir / "params_used.json").write_text(json.dumps(params, indent=2), encoding="utf-8")

hot_counts = params["hotspot_counts"]
(out_dir / "checks.json").write_text(
    json.dumps(
        {
            "scope": f"Real GSM7146857 arthritis PsA Visium slice ({len(df)} spots); verified native spottedpy create_hotspots + calculateDistances (unidirectional & bidirectional hot/coldspot modes), primary_index spot-key preservation, explicit permutation=99, no empty-hotspot max-distance fallback, and complete params_used with spottedpy_version.",
            "checks": [
                f"spots={len(df)}",
                f"distance_rows={len(distances)}, bidirectional_hot_cold_rows={len(dist_bi)}",
                "distances_finite_nonnegative=true",
                "primary_index_key_preserved=true",
                "include_coldspots_and_bidirectional_verified=true",
                f"hotspot_counts={hot_counts}",
                f"spottedpy_version={params['spottedpy_version']}",
                "params_used_complete=true",
                "empty_hotspot_max_distance_rejected=true",
            ],
        },
        indent=2,
    ),
    encoding="utf-8",
)
