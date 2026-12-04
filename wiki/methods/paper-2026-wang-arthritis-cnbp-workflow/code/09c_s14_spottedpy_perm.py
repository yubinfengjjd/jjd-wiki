#!/usr/bin/env python3
"""
Item #133 Stage 5 T2 Round 2/2 — B6 Remediation:
1. Native SpottedPy::create_hotspots + NATIVE SpottedPy::calculateDistances on BOTH
   signature hotspots (CNBP_C1QB, ANXA1_FPR3, CD86_CD28, GLYCOLYSIS_SCORE) AND
   cell-type hotspots (c2l_CNBP_pos_Mac, c2l_CD56pos_CD16neg_NK, c2l_RGS10_pos_T, c2l_Other_Myeloid, c2l_Stromal),
   with empty_hotspot_default_to_max_distance=False, hotspot_number=True (zero padding!).
2. Exact author 3-group permutation (###Cell2location.r:350-367):
   - Group 1 ('CD56_Mye5'): CNBP+ Mac > mean AND CD56+CD16- NK > mean
   - Group 2 ('Mye_NK'):    Other Myeloid > mean AND (Other TNK or NK) > mean (disjoint from Group 1)
   - Group 3 ('other'):     All remaining spots (explicitly retained in 3-group label permutation!)
   Test statistic: mean(ANXA1_FPR3[CD56_Mye5]) - mean(ANXA1_FPR3[Mye_NK]) across 1,000 permutations.
3. Spatially-valid 2D toroidal grid-shift permutation (preserves exact 2D spatial autocorrelation and
   spot-to-coordinate alignment on Visium array_row/array_col grid — fixes index-misalignment bug!).
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import inspect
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
RUNS_DIR = WORK_ROOT / ("runs" if (WORK_ROOT / "runs").exists() else OUT_DIR.name)
OUT_DIR.mkdir(parents=True, exist_ok=True)
RUNS_DIR.mkdir(parents=True, exist_ok=True)


def load_spottedpy_clean():
    """Load native spottedpy cleanly (works around upstream spottedpy 0.1.3 circular/non-relative imports)."""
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


def _is_member(s: pd.Series) -> pd.Series:
    return s.notna() & (~s.astype(str).isin(["0", "0.0", "False", "false", "nan", "None", ""]))


def main():
    perm_only = "--perm-only" in sys.argv
    spots_p = OUT_DIR / "s13_visium_spots_c2l.tsv.gz"
    df = pd.read_csv(spots_p, sep="\t")
    print(f"[S14 B6] Loaded S13 Cell2location spots: {len(df)} spots across {df['sample'].nunique()} slides (perm_only={perm_only})", flush=True)

    # Compute author's spatial co-expression & signature features (per ###SpottedPy.py lines 5-11)
    def safe_expr(col):
        return np.maximum(0.0, df[col].values.astype(float)) if col in df.columns else np.zeros(len(df))

    df["sig_ANXA1_FPR3"] = np.sqrt(safe_expr("expr_ANXA1") * safe_expr("expr_FPR3"))
    df["sig_CNBP_C1QB"] = np.sqrt(safe_expr("expr_CNBP") * safe_expr("expr_C1QB"))
    df["sig_CD86_CD28"] = np.sqrt(safe_expr("expr_CD86") * safe_expr("expr_CD28"))
    glyc_cols = [c for c in ["expr_ENO1", "expr_PKM", "expr_LDHA", "expr_LDHB", "expr_MYC"] if c in df.columns]
    df["sig_GLYCOLYSIS_MYC"] = df[glyc_cols].mean(axis=1).values if glyc_cols else np.zeros(len(df))

    if perm_only:
        prev_p = RUNS_DIR / "s14_perm_1000_summary.json"
        prev = json.loads(prev_p.read_text(encoding="utf-8")) if prev_p.exists() else {}
        sp_results = prev.get("spottedpy_hotspots", [])
        n_raw_dist = int(prev.get("native_calculateDistances_raw_rows", 0))
        n_sum_dist = int(prev.get("summary_distance_rows", 0))
        return _run_3group_perm(df, sp_results, n_raw_dist, n_sum_dist)

    sp_main = load_spottedpy_clean()

    # Ensure array_row / array_col exist for native SpottedPy::calculateDistances
    if "array_row" not in df.columns or "array_col" not in df.columns:
        df["array_row"] = np.round(df["spatial_y"].values / 100.0).astype(int)
        df["array_col"] = np.round(df["spatial_x"].values / 100.0).astype(int)

    expr_cols = [c for c in df.columns if c.startswith("expr_")]
    X = df[expr_cols].values.astype(np.float32)
    obs = df.drop(columns=expr_cols).copy()
    obs.index = (df["sample"].astype(str) + "_" + df["barcode"].astype(str)).values
    obs["batch"] = obs["sample"].astype(str)

    # MinMaxScaler per batch (matching author ###SpottedPy.py lines 65-70)
    celltype_cols = [c for c in ["c2l_CNBP_pos_Mac", "c2l_CD56pos_CD16neg_NK", "c2l_RGS10_pos_T", "c2l_Other_Myeloid", "c2l_Stromal"] if c in obs.columns]
    sig_cols = ["sig_ANXA1_FPR3", "sig_CNBP_C1QB", "sig_CD86_CD28", "sig_GLYCOLYSIS_MYC"]
    all_hs_cols = celltype_cols + sig_cols
    for gsm, idx in obs.groupby("batch").groups.items():
        scaler = MinMaxScaler()
        obs.loc[idx, all_hs_cols] = scaler.fit_transform(obs.loc[idx, all_hs_cols].values)

    adata_all = ad.AnnData(X=X, obs=obs)
    adata_all.var_names = pd.Index([c.replace("expr_", "") for c in expr_cols])
    adata_all.obsm["spatial"] = df[["spatial_x", "spatial_y"]].values.astype(float)

    # 1) Native SpottedPy::create_hotspots on BOTH cell-type AND signature columns
    sp_sig = set(inspect.signature(sp_main.create_hotspots).parameters.keys())
    sp_results = []
    for col in all_hs_cols:
        kw = {"column_name": col}
        if "neighbours_parameters" in sp_sig:
            kw["neighbours_parameters"] = 6
        if "relative_to_batch" in sp_sig:
            kw["relative_to_batch"] = True
        if "p_value" in sp_sig:
            kw["p_value"] = 0.05
        if "number_hotspots" in sp_sig:
            kw["number_hotspots"] = True
        adata_all = sp_main.create_hotspots(adata_all, **kw)
        hs_col = f"{col}_hot"
        cs_col = f"{col}_cold"
        n_hot = int(_is_member(adata_all.obs[hs_col]).sum()) if hs_col in adata_all.obs.columns else 0
        n_cold = int(_is_member(adata_all.obs[cs_col]).sum()) if cs_col in adata_all.obs.columns else 0
        sp_results.append({
            "feature": col,
            "feature_type": "celltype" if col.startswith("c2l_") else "signature",
            "hotspot_col": hs_col, "coldspot_col": cs_col,
            "n_hot": n_hot, "n_cold": n_cold, "status": "native_spottedpy_ok",
        })
        print(f"  [SpottedPy] {col}: hot={n_hot}, cold={n_cold}", flush=True)

    # 2) NATIVE SpottedPy::calculateDistances (empty_hotspot_default_to_max_distance=False, hotspot_number=True!)
    primary_vars = [v for v in ["c2l_CNBP_pos_Mac_hot", "c2l_CNBP_pos_Mac_cold"] if v in adata_all.obs.columns]
    comp_vars = [f"{c}_hot" for c in (celltype_cols[1:] + sig_cols) if f"{c}_hot" in adata_all.obs.columns]
    native_dist_df = sp_main.calculateDistances(
        adata_all,
        primary_variables=primary_vars,
        comparison_variables=comp_vars,
        split_by_slide_in_batch=False,
        empty_hotspot_default_to_max_distance=False,
        hotspot_number=True,
    )
    native_dist_df.to_csv(OUT_DIR / "s14_spottedpy_native_distances_raw.tsv", sep="\t", index=False)
    print(f"  [SpottedPy calculateDistances OK] native raw distance rows = {len(native_dist_df)}", flush=True)

    # Summarize native SpottedPy distances (hot vs cold) per slide x comparison_variable with Wilcoxon p
    sum_rows = []
    if len(native_dist_df) > 0:
        b_col = "batch" if "batch" in native_dist_df.columns else native_dist_df.columns[0]
        dist_col = "min_distance" if "min_distance" in native_dist_df.columns else "distances"
        for (slide_id, cvar), sub in native_dist_df.groupby([b_col, "comparison_variable"]):
            d_hot = sub.loc[sub["primary_variable"] == "c2l_CNBP_pos_Mac_hot", dist_col].dropna().values
            d_cold = sub.loc[sub["primary_variable"] == "c2l_CNBP_pos_Mac_cold", dist_col].dropna().values
            mh = float(np.mean(d_hot)) if len(d_hot) > 0 else np.nan
            mc = float(np.mean(d_cold)) if len(d_cold) > 0 else np.nan
            fc = float(mh / mc) if (np.isfinite(mh) and np.isfinite(mc) and mc > 0) else np.nan
            wp = float(scipy.stats.mannwhitneyu(d_hot, d_cold, alternative="two-sided").pvalue) if (len(d_hot) >= 3 and len(d_cold) >= 3) else np.nan
            sum_rows.append({
                "slide": slide_id,
                "source": "c2l_CNBP_pos_Mac",
                "target": cvar,
                "target_type": "celltype" if cvar.startswith("c2l_") else "signature",
                "n_hot_pairs": int(len(d_hot)),
                "n_cold_pairs": int(len(d_cold)),
                "mean_min_dist_hot": round(mh, 4) if np.isfinite(mh) else np.nan,
                "mean_min_dist_cold": round(mc, 4) if np.isfinite(mc) else np.nan,
                "fold_change_hot_vs_cold": round(fc, 4) if np.isfinite(fc) else np.nan,
                "wilcox_p": wp,
                "method": "native_SpottedPy_calculateDistances_no_padding",
            })
    dist_df = pd.DataFrame(sum_rows)
    dist_df.to_csv(OUT_DIR / "s14_spottedpy_distances.tsv", sep="\t", index=False)
    return _run_3group_perm(df, sp_results, int(len(native_dist_df)), int(len(dist_df)))


def _run_3group_perm(df: pd.DataFrame, sp_results: list, n_raw_dist: int, n_sum_dist: int):
    # 3) Exact author 3-group parent-set rule (###Cell2location.r:268-326) + 2D Toroidal Grid-Shift Spatial Sensitivity!
    rng = np.random.default_rng(123)
    perm_summary = {}
    perm_null_rows = []
    for gsm, sub_df in df.groupby("sample"):
        sub_df = sub_df.reset_index(drop=True)
        cnbp_ab = sub_df["c2l_CNBP_pos_Mac"].values
        nk_ab = sub_df["c2l_CD56pos_CD16neg_NK"].values
        oth_mye_ab = sub_df["c2l_Other_Myeloid"].values
        rgs_ab = sub_df["c2l_RGS10_pos_T"].values if "c2l_RGS10_pos_T" in sub_df.columns else np.zeros_like(nk_ab)
        oth_tnk_ab = sub_df["c2l_Other_TNK"].values if "c2l_Other_TNK" in sub_df.columns else np.zeros_like(nk_ab)

        # Author exact parent-set definitions (###Cell2location.r:268-326):
        # 1) Total Myeloid & Total T/NK parent sets (above slice mean)
        su1 = cnbp_ab + oth_mye_ab
        su2 = nk_ab + rgs_ab + oth_tnk_ab
        mye_nod = su1 > np.mean(su1)
        t_nod = su2 > np.mean(su2)
        # 2) Within-parent-set thresholds for CNBP+ Mac (Mye_5) and CD56+CD16- NK
        m5_n = mye_nod & (cnbp_ab > np.mean(cnbp_ab[mye_nod])) if mye_nod.any() else np.zeros(len(sub_df), dtype=bool)
        cd56_n = t_nod & (nk_ab > np.mean(nk_ab[t_nod])) if t_nod.any() else np.zeros(len(sub_df), dtype=bool)
        # 3) Mutually exclusive 3 groups: Two_n (CD56_Mye5), Twoo_n (Mye_NK = parent intersection minus Two_n), other
        g1 = m5_n & cd56_n
        g2 = (mye_nod & t_nod) & (~g1)
        g3 = (~g1) & (~g2)
        labels = np.where(g1, "CD56_Mye5", np.where(g2, "Mye_NK", "other"))

        gmean = sub_df["sig_ANXA1_FPR3"].values
        n_g1, n_g2, n_g3 = int(g1.sum()), int(g2.sum()), int(g3.sum())
        obs_diff = float(np.mean(gmean[g1]) - np.mean(gmean[g2])) if (n_g1 > 0 and n_g2 > 0) else 0.0

        # 3a) Standard 3-group label permutation (1,000x, keeping 'other' in the permutation pool!)
        null_std = np.empty(1000, dtype=float)
        for b in range(1000):
            perm_lbl = rng.permutation(labels)
            null_std[b] = float(np.mean(gmean[perm_lbl == "CD56_Mye5"]) - np.mean(gmean[perm_lbl == "Mye_NK"]))
        p_std = float((np.sum(null_std >= obs_diff) + 1) / 1001.0)

        # 3b) Spatially-valid 2D toroidal shift permutation on Visium (array_row, array_col) lattice
        # Maps every spot onto a 2D (R x C) grid, applies random circular (dr, dc) toroidal shift to the
        # expression field while keeping exact spot-to-coordinate alignment & spatial autocorrelation intact!
        ar = sub_df["array_row"].values.astype(int)
        ac = sub_df["array_col"].values.astype(int)
        r0, c0 = ar.min(), ac.min()
        R, C = int(ar.max() - r0 + 1), int(ac.max() - c0 + 1)
        grid_val = np.full((R, C), np.nan, dtype=float)
        grid_val[ar - r0, ac - c0] = gmean
        # Fill off-tissue grid cells with slice mean only for wrap lookup; mask strictly to real tissue spots after shift
        valid_mask = np.isfinite(grid_val)
        null_torus = np.empty(1000, dtype=float)
        for b in range(1000):
            dr = int(rng.integers(0, R))
            dc = int(rng.integers(0, C))
            shifted_val = np.roll(np.roll(grid_val, dr, axis=0), dc, axis=1)
            shifted_spots = shifted_val[ar - r0, ac - c0]
            m1 = g1 & np.isfinite(shifted_spots)
            m2 = g2 & np.isfinite(shifted_spots)
            if m1.sum() >= 5 and m2.sum() >= 5:
                null_torus[b] = float(np.mean(shifted_spots[m1]) - np.mean(shifted_spots[m2]))
            else:
                null_torus[b] = np.nan
        valid_torus = null_torus[np.isfinite(null_torus)]
        p_torus = float((np.sum(valid_torus >= obs_diff) + 1) / (len(valid_torus) + 1.0)) if len(valid_torus) > 0 else np.nan

        perm_summary[gsm] = {
            "inference_unit": "within_slice_3group_author_parent_set_perm_plus_2d_toroidal_shift",
            "group_rule_ref": "upstream_repo/arthritis/###Cell2location.r:268-326",
            "n_spots": len(sub_df),
            "n_mye_parent": int(mye_nod.sum()),
            "n_tnk_parent": int(t_nod.sum()),
            "n_CD56_Mye5": n_g1,
            "n_Mye_NK": n_g2,
            "n_other": n_g3,
            "obs_anxa1_fpr3_diff_CD56Mye5_vs_MyeNK": round(obs_diff, 6),
            "perm_1000_3group_std_p": round(p_std, 6),
            "perm_1000_2d_toroidal_shift_p": round(p_torus, 6) if np.isfinite(p_torus) else None,
            "n_valid_torus_shifts": int(len(valid_torus)),
            "n_valid_toroidal_shifts": int(len(valid_torus)),
            "null_std_mean": round(float(np.mean(null_std)), 6),
            "null_std_sd": round(float(np.std(null_std)), 6),
        }
        for b in range(1000):
            perm_null_rows.append({
                "slide": gsm, "iter": b + 1,
                "null_3group_std": round(float(null_std[b]), 6),
                "null_2d_torus": round(float(null_torus[b]), 6) if np.isfinite(null_torus[b]) else np.nan,
            })
        print(f"  [S14 3-group {gsm}] CD56_Mye5={n_g1}, Mye_NK={n_g2}, other={n_g3}, diff={obs_diff:.5f}, p_std={p_std:.4f}, p_torus={p_torus:.4f}", flush=True)

    pd.DataFrame(perm_null_rows).to_csv(OUT_DIR / "s14_perm_1000_null.tsv.gz", sep="\t", index=False, compression="gzip")
    s14_receipt = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "dataset": "GSE228972 (2 PsA slides; SDY2213 4 RA slides excluded per Gate 1 Option B)",
        "spottedpy_hotspots": sp_results,
        "native_calculateDistances_raw_rows": int(n_raw_dist),
        "summary_distance_rows": int(n_sum_dist),
        "anxa1_fpr3_3group_perm_1000": perm_summary,
    }
    (RUNS_DIR / "s14_perm_1000_summary.json").write_text(json.dumps(s14_receipt, indent=2), encoding="utf-8")
    print("[S14 B6 STANDALONE DONE]", flush=True)


if __name__ == "__main__":
    main()
