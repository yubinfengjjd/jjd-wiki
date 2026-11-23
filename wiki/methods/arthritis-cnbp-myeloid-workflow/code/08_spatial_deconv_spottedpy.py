#!/usr/bin/env python3
"""Paper #4 (pmc13169754) — Step 08b (Python): Native SpottedPy Getis-Ord Gi* Hotspot/Coldspot
Detection (neighbours_parameters = 8) & Proximity Distance Statistics on RCTD-deconvolved
open GEO PsA Visium slides GSM7146857 and GSM7146858 (GSE228972).
Outputs for: Fig 4B-C, Fig S7H, Fig S11O, Fig S13B.
"""
from __future__ import annotations

import json
import time
import warnings
from pathlib import Path

import anndata as ad
import numpy as np
import pandas as pd
import spottedpy
from sklearn.preprocessing import MinMaxScaler

warnings.filterwarnings("ignore")

SEED = 42
np.random.seed(SEED)
BASE = Path("E:/research-wiki-env/sources/papers/pmc13169754")
OUT_DIR = BASE / "runs/step08_spatial_spottedpy"


def run_spottedpy_slide(sample_name: str) -> tuple[pd.DataFrame, dict]:
    df = pd.read_csv(OUT_DIR / f"{sample_name}_spatial_enriched.csv", index_col="spot_id")
    mye_cols = [c for c in df.columns if any(k in c for k in ("macrophage", "monocyte", "dendritic", "Other myeloid")) and not c.endswith("_class")]
    cnbp_col = "CNBP+ macrophage" if "CNBP+ macrophage" in df.columns else mye_cols[0]

    obs = pd.DataFrame(index=df.index)
    obs["batch"] = "1"
    obs["array_row"] = df["array_row"].values
    obs["array_col"] = df["array_col"].values
    obs["image_row"] = df["image_row"].values
    obs["image_col"] = df["image_col"].values

    feat_map = {
        "CNBP_macrophage": df[cnbp_col].to_numpy(dtype=float),
        "Myeloid_total": df[mye_cols].sum(axis=1).to_numpy(dtype=float),
        "T_cell_diff_immune": df["ssGSEA_T_cell_diff_immune"].to_numpy(dtype=float),
        "Acute_inflam_antigen": df["ssGSEA_Acute_inflam_antigen"].to_numpy(dtype=float),
        "MHC_class_II": df["ssGSEA_MHC_class_II"].to_numpy(dtype=float),
        "Glucose_metabolism": df["ssGSEA_Glucose_metabolism"].to_numpy(dtype=float),
        "Pyruvate_metabolism": df["ssGSEA_Pyruvate_metabolism"].to_numpy(dtype=float),
        "ANXA1_FPR3": df["ANXA1_FPR3"].to_numpy(dtype=float),
    }
    if "CD56+CD16- NK" in df.columns:
        feat_map["CD56pos_NK"] = df["CD56+CD16- NK"].to_numpy(dtype=float)
    if "RGS10+ T" in df.columns:
        feat_map["RGS10_T"] = df["RGS10+ T"].to_numpy(dtype=float)

    scaler = MinMaxScaler()
    for col, vals in feat_map.items():
        if np.std(vals) > 1e-10:
            obs[col] = scaler.fit_transform(vals.reshape(-1, 1)).ravel()
        else:
            obs[col] = 0.0

    # Dummy 2-gene AnnData carrying exact Visium coordinates & MinMax-scaled features for SpottedPy
    adata = ad.AnnData(X=np.zeros((len(obs), 2), dtype=np.float32), obs=obs)
    adata.obsm["spatial"] = obs[["image_col", "image_row"]].to_numpy(dtype=float)

    all_cols = list(feat_map.keys())
    for col in all_cols:
        adata = spottedpy.create_hotspots(adata, column_name=col, neighbours_parameters=8, relative_to_batch=True)

    hot_cols = [c for c in adata.obs.columns if c.endswith("_hot") or c.endswith("_cold")]
    # Append SpottedPy hotspot/coldspot flags back into *_spatial_enriched.csv
    df_out = df.copy()
    for hc in hot_cols:
        df_out[hc] = adata.obs[hc].values
    df_out.to_csv(OUT_DIR / f"{sample_name}_spatial_enriched.csv")

    primary_vars = [c for c in ["CNBP_macrophage_hot", "CNBP_macrophage_cold", "Myeloid_total_hot"] if c in adata.obs.columns]
    comp_vars = [f"{c}_hot" for c in all_cols if c not in ("CNBP_macrophage", "Myeloid_total") and f"{c}_hot" in adata.obs.columns]

    dist_df = spottedpy.calculateDistances(
        adata,
        primary_variables=primary_vars,
        comparison_variables=comp_vars,
        empty_hotspot_default_to_max_distance=False,
        split_by_slide_in_batch=False,
        hotspot_number=True,
    )
    dist_df["sample"] = sample_name
    dist_df.to_csv(OUT_DIR / f"{sample_name}_spottedpy_distances.csv", index=False)

    # Also compute exact spot-to-hotspot distances for ternary plot (Fig 4B)
    coords = adata.obsm["spatial"]
    from scipy.spatial.distance import cdist

    def min_dist_to_mask(mask_col: str) -> np.ndarray:
        idx = np.where(~pd.isna(adata.obs[mask_col].to_numpy()))[0]
        if len(idx) == 0:
            return np.full(len(coords), np.nan)
        return cdist(coords, coords[idx]).min(axis=1)

    tern_rows = []
    d_hot = min_dist_to_mask("CNBP_macrophage_hot")
    d_cold = min_dist_to_mask("CNBP_macrophage_cold")
    d_mye = min_dist_to_mask("Myeloid_total_hot")
    for sig_col in ["MHC_class_II_hot", "Acute_inflam_antigen_hot", "T_cell_diff_immune_hot"]:
        if sig_col not in adata.obs.columns:
            continue
        s_idx = np.where(~pd.isna(adata.obs[sig_col].to_numpy()))[0]
        for i in s_idx:
            dh, dc, dm = d_hot[i], d_cold[i], d_mye[i]
            tot = dh + dc + dm
            if np.isfinite(tot) and tot > 0:
                tern_rows.append({
                    "sample": sample_name,
                    "spot_id": adata.obs_names[i],
                    "signature": sig_col,
                    "dist_cnbp_hot": float(dh),
                    "dist_cnbp_cold": float(dc),
                    "dist_myeloid_hot": float(dm),
                    "pct_cnbp_hot": 100.0 * float(dh / tot),
                    "pct_cnbp_cold": 100.0 * float(dc / tot),
                    "pct_myeloid_hot": 100.0 * float(dm / tot),
                })
    tern_df = pd.DataFrame(tern_rows)
    tern_df.to_csv(OUT_DIR / f"{sample_name}_ternary_hotspot_coords.csv", index=False)

    info = {
        "n_spots": int(adata.n_obs),
        "cnbp_hotspots": int((~pd.isna(adata.obs["CNBP_macrophage_hot"])).sum()),
        "cnbp_coldspots": int((~pd.isna(adata.obs["CNBP_macrophage_cold"])).sum()),
        "distance_rows": int(len(dist_df)),
        "ternary_points": int(len(tern_df)),
    }
    print(f"  [SpottedPy OK] {sample_name}: {info}")
    return dist_df, info


def main() -> None:
    t0 = time.time()
    all_dists = []
    slide_info = {}
    for gsm in ("GSM7146857", "GSM7146858"):
        ddf, info = run_spottedpy_slide(gsm)
        all_dists.append(ddf)
        slide_info[gsm] = info
    pd.concat(all_dists, ignore_index=True).to_csv(OUT_DIR / "all_slides_spottedpy_distances.csv", index=False)

    receipt = {
        "step": "08b_spottedpy_gi_star",
        "package": "spottedpy (native Getis-Ord Gi*, neighbours_parameters=8)",
        "slides": slide_info,
        "elapsed_sec": round(time.time() - t0, 1),
    }
    (OUT_DIR / "step08b_receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print(f"=== Step 08b (SpottedPy) complete in {receipt['elapsed_sec']}s ===")


if __name__ == "__main__":
    main()
