#!/usr/bin/env python3
"""
Item #133 Plan A Incremental Backfill (B6 / Fig 4B-C):
Runs native SpottedPy 0.1.3 on the 3 Fig 4A-C full-gene spatial ssGSEA pathways
(MHC_CLASS_II_REACTOME, ACUTE_INFLAMMATION, T_CELL_DIFF) against
(c2l_CNBP_pos_Mac_hot, c2l_CNBP_pos_Mac_cold, c2l_Myeloid_hot) + reverse distances,
preserving common primary_index key!
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import json
import os
import sys
import time
import types
from pathlib import Path

os.environ["MPLBACKEND"] = "Agg"
import matplotlib
matplotlib.use("Agg")

import anndata as ad
import numpy as np
import pandas as pd
import scipy.stats
from sklearn.preprocessing import MinMaxScaler

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))
OUT_DIR = WORK_ROOT / ("transfer_wave2" if (WORK_ROOT / "transfer_wave2").exists() else "data_small")


def load_spottedpy_clean():
    for submod in [
        "spottedpy.sensitivity_analysis",
        "sensitivity_analysis",
        "spottedpy.access_individual_hotspots",
        "access_individual_hotspots",
        "sp_plotting",
    ]:
        if submod not in sys.modules:
            sys.modules[submod] = types.ModuleType(submod)
    import spottedpy.main as sp_main
    return sp_main


def main():
    p = OUT_DIR / "s13_visium_spots_spatial_ssgsea.tsv.gz"
    df = pd.read_csv(p, sep="\t")
    print(f"[12b SpottedPy ssGSEA] Loaded {len(df)} spots across {df['sample'].nunique()} slides", flush=True)
    sp_main = load_spottedpy_clean()

    if "array_row" not in df.columns or "array_col" not in df.columns:
        df["array_row"] = np.round(df["spatial_y"].values / 100.0).astype(int)
        df["array_col"] = np.round(df["spatial_x"].values / 100.0).astype(int)

    df["c2l_Myeloid_total"] = df["c2l_CNBP_pos_Mac"].values + df["c2l_Other_Myeloid"].values

    expr_cols = [c for c in df.columns if c.startswith("expr_")]
    obs = df.drop(columns=expr_cols).copy()
    obs.index = (df["sample"].astype(str) + "_" + df["barcode"].astype(str)).values
    obs["batch"] = obs["sample"].astype(str)

    feats = [
        "c2l_CNBP_pos_Mac",
        "c2l_Myeloid_total",
        "ssgsea_MHC_CLASS_II_REACTOME",
        "ssgsea_ACUTE_INFLAMMATION",
        "ssgsea_T_CELL_DIFF",
    ]
    for b, idx in obs.groupby("batch").groups.items():
        scaler = MinMaxScaler()
        obs.loc[idx, feats] = scaler.fit_transform(obs.loc[idx, feats].fillna(0.0).values)

    adata = ad.AnnData(X=df[expr_cols].values.astype(np.float32), obs=obs)
    adata.var_names = [c.replace("expr_", "") for c in expr_cols]
    adata.obsm["spatial"] = df[["spatial_x", "spatial_y"]].values.astype(np.float32)

    for feat in feats:
        adata = sp_main.create_hotspots(
            adata,
            column_name=feat,
            neighbours_parameters=6,
            relative_to_batch=True,
            p_value=0.05,
            number_hotspots=True,
        )

    # Forward (CNBP_pos_Mac hot/cold & Myeloid_total hot -> 3 ssGSEA pathway hotspots)
    # AND Reverse (3 ssGSEA pathway hotspots -> CNBP_pos_Mac hot/cold & Myeloid_total hot), preserving primary_index!
    targets_cell = ["c2l_CNBP_pos_Mac_hot", "c2l_CNBP_pos_Mac_cold", "c2l_Myeloid_total_hot"]
    targets_path = [
        "ssgsea_MHC_CLASS_II_REACTOME_hot",
        "ssgsea_ACUTE_INFLAMMATION_hot",
        "ssgsea_T_CELL_DIFF_hot",
    ]

    raw_frames = []
    # Forward: primary = celltype hot/cold, comparison = pathway hot
    d_fwd = sp_main.calculateDistances(
        adata,
        primary_variables=targets_cell,
        comparison_variables=targets_path,
        split_by_slide_in_batch=False,
        empty_hotspot_default_to_max_distance=False,
        hotspot_number=True,
    )
    if isinstance(d_fwd, pd.DataFrame) and len(d_fwd) > 0:
        d_fwd = d_fwd.reset_index().rename(columns={"index": "primary_index"})
        d_fwd["direction"] = "celltype_to_pathway"
        raw_frames.append(d_fwd)

    # Reverse: primary = pathway hot, comparison = celltype hot/cold
    d_rev = sp_main.calculateDistances(
        adata,
        primary_variables=targets_path,
        comparison_variables=targets_cell,
        split_by_slide_in_batch=False,
        empty_hotspot_default_to_max_distance=False,
        hotspot_number=True,
    )
    if isinstance(d_rev, pd.DataFrame) and len(d_rev) > 0:
        d_rev = d_rev.reset_index().rename(columns={"index": "primary_index"})
        d_rev["direction"] = "pathway_to_celltype"
        raw_frames.append(d_rev)

    raw_df = pd.concat(raw_frames, ignore_index=True) if raw_frames else pd.DataFrame()
    raw_df.to_csv(OUT_DIR / "s14_spottedpy_ssgsea_distances_raw.tsv", sep="\t", index=False)

    # Summary statistics (slide x direction x primary x comparison)
    dist_col = next((c for c in ["min_distance", "distances", "distance"] if c in raw_df.columns), None)
    b_col = "batch" if "batch" in raw_df.columns else "slide"
    sum_rows = []
    if dist_col and len(raw_df) > 0:
        for (slide_id, direction, pvar, cvar), sub in raw_df.groupby([b_col, "direction", "primary_variable", "comparison_variable"]):
            vals = sub[dist_col].dropna().values
            sum_rows.append({
                "slide": slide_id,
                "direction": direction,
                "primary_variable": pvar,
                "comparison_variable": cvar,
                "n_spots": int(len(vals)),
                "mean_min_distance": round(float(np.mean(vals)), 4) if len(vals) > 0 else np.nan,
                "median_min_distance": round(float(np.median(vals)), 4) if len(vals) > 0 else np.nan,
                "sd_min_distance": round(float(np.std(vals)), 4) if len(vals) > 1 else np.nan,
                "method": "native_SpottedPy_0.1.3_ssgsea_no_padding",
            })
    sum_df = pd.DataFrame(sum_rows)
    sum_df.to_csv(OUT_DIR / "s14_spottedpy_ssgsea_summary.tsv", sep="\t", index=False)
    print(f"[12b SpottedPy ssGSEA DONE] raw_rows={len(raw_df)}, summary_rows={len(sum_df)}", flush=True)


if __name__ == "__main__":
    main()
