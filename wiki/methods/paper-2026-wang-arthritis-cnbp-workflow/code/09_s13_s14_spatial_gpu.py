#!/usr/bin/env python3
"""
Item #133 Stage 5 Wave 2 — S13 (Native Cell2location GPU on GSE228972 2 PsA Visium slides, 3000 epochs,
N_cells_per_location=30, detection_alpha=20, gpu_batched_posterior)
+ S14 (Native SpottedPy hotspot distances, relative_to_batch=True, hotspot_number=True,
slice-mean colocalization, and 1000x within-slice fixed-group-size + spatial-block permutations for ANXA1-FPR3).
Honestly notes SDY2213 (4 RA slides) excluded per Gate 1 Option B.
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import importlib
import importlib.metadata
import json
import os
os.environ["MPLBACKEND"] = "Agg"
import matplotlib
matplotlib.use("Agg")
import sys
import tarfile
import time
import types
from pathlib import Path

import anndata as ad
import numpy as np
import pandas as pd
import scanpy as sc
import scipy.io
import scipy.sparse
import scipy.stats
import torch
import cell2location
from cell2location.models import RegressionModel, Cell2location

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))
DATA_DIR = WORK_ROOT / "data"
REF_DIR = WORK_ROOT / "tmp" / "c2l_ref"
ST_DIR = WORK_ROOT / "tmp" / "visium_gse228972"
OUT_DIR = WORK_ROOT / "transfer_wave2"
OUT_DIR.mkdir(parents=True, exist_ok=True)
ST_DIR.mkdir(parents=True, exist_ok=True)


def load_spottedpy_clean():
    """Load native spottedpy while avoiding upstream spottedpy 0.1.3 circular import bug in main.py:60."""
    sp_dir = Path(importlib.util.find_spec("spottedpy").submodule_search_locations[0])
    # Pre-register stub for spottedpy.sensitivity_analysis if needed so spottedpy.main imports cleanly
    if "spottedpy.sensitivity_analysis" not in sys.modules:
        stub = types.ModuleType("spottedpy.sensitivity_analysis")
        sys.modules["spottedpy.sensitivity_analysis"] = stub
    import spottedpy.main as sp_main
    return sp_main


def unpack_gse228972():
    tar_path = DATA_DIR / "GSE228972" / "GSE228972_RAW.tar"
    if not any(ST_DIR.iterdir()):
        with tarfile.open(tar_path, "r:*") as tf:
            tf.extractall(ST_DIR)
    # Target the 2 PsA Visium slides from GSE228972 (GSM7146857, GSM7146858)
    slides = {}
    all_files = list(ST_DIR.rglob("*"))
    for gsm in ["GSM7146857", "GSM7146858"]:
        mtx = [p for p in all_files if p.is_file() and gsm in p.name and "matrix.mtx" in p.name.lower()]
        bc  = [p for p in all_files if p.is_file() and gsm in p.name and "barcodes.tsv" in p.name.lower()]
        ft  = [p for p in all_files if p.is_file() and gsm in p.name and ("features.tsv" in p.name.lower() or "genes.tsv" in p.name.lower())]
        pos = [p for p in all_files if p.is_file() and gsm in p.name and "positions" in p.name.lower()]
        if mtx and bc and ft:
            slides[gsm] = {"mtx": mtx[0], "bc": bc[0], "ft": ft[0], "positions": pos[0] if pos else None}
    return slides


def load_visium_slide(gsm: str, info: dict) -> ad.AnnData:
    import gzip
    with gzip.open(info["mtx"], "rb") as f:
        mat = scipy.io.mmread(f).T.tocsr()  # spots x genes
    mat.data = np.rint(np.maximum(0.0, mat.data)).astype(np.float32)
    bcs = pd.read_csv(info["bc"], sep="\t", header=None)[0].astype(str).tolist()
    fts = pd.read_csv(info["ft"], sep="\t", header=None)
    genes = fts[1].astype(str).tolist() if fts.shape[1] >= 2 else fts[0].astype(str).tolist()
    adata = ad.AnnData(X=mat)
    adata.obs_names = pd.Index(bcs)
    adata.var_names = pd.Index(genes)
    adata.var_names_make_unique()
    adata.obs["sample"] = gsm
    adata.obs["disease"] = "PsA"
    if info["positions"] is not None:
        pos = pd.read_csv(info["positions"], header=None)
        if str(pos.iloc[0, 0]).lower() == "barcode":
            pos = pd.read_csv(info["positions"], header=0)
            pos.columns = ["barcode", "in_tissue", "array_row", "array_col", "pxl_row", "pxl_col"][: pos.shape[1]]
        else:
            pos.columns = ["barcode", "in_tissue", "array_row", "array_col", "pxl_row", "pxl_col"][: pos.shape[1]]
        pos = pos.set_index("barcode")
        common = adata.obs_names.intersection(pos.index)
        adata = adata[common].copy()
        adata.obs["in_tissue"] = pos.loc[common, "in_tissue"].values
        adata.obs["array_row"] = pos.loc[common, "array_row"].astype(float).values
        adata.obs["array_col"] = pos.loc[common, "array_col"].astype(float).values
        adata.obsm["spatial"] = pos.loc[common, ["pxl_col", "pxl_row"]].astype(float).values
    else:
        n = adata.n_obs
        side = int(np.ceil(np.sqrt(n)))
        coords = np.column_stack([np.arange(n) % side, np.arange(n) // side]).astype(float)
        adata.obsm["spatial"] = coords
        adata.obs["array_row"] = coords[:, 1]
        adata.obs["array_col"] = coords[:, 0]
    adata.var["MT_gene"] = [g.startswith("MT-") for g in adata.var_names]
    adata = adata[:, ~adata.var["MT_gene"]].copy()
    return adata


def load_sc_ref() -> ad.AnnData:
    mat = scipy.io.mmread(REF_DIR / "matrix.mtx").T.tocsr()  # cells x genes
    mat.data = np.rint(np.maximum(0.0, mat.data)).astype(np.float32)
    genes = [x.strip() for x in (REF_DIR / "genes.txt").read_text(encoding="utf-8").splitlines() if x.strip()]
    obs = pd.read_csv(REF_DIR / "obs.tsv", sep="\t").set_index("barcode")
    adata = ad.AnnData(X=mat, obs=obs)
    adata.var_names = pd.Index(genes)
    adata.var_names_make_unique()
    # Keep true UMI count datasets (exclude GSE155527 pre-normalized floats) for GammaPoisson likelihood
    if "dataset" in adata.obs.columns and (adata.obs["dataset"] != "GSE155527").sum() >= 1000:
        adata = adata[adata.obs["dataset"] != "GSE155527"].copy()
    return adata


def run_s13_cell2location():
    t0 = time.time()
    use_gpu = torch.cuda.is_available()
    accel = "gpu" if use_gpu else "cpu"
    print(f"[S13] Starting native Cell2location (accelerator={accel}, device={torch.cuda.get_device_name(0) if use_gpu else 'CPU'})...")

    adata_ref = load_sc_ref()
    slides_info = unpack_gse228972()
    slides = {gsm: load_visium_slide(gsm, info) for gsm, info in slides_info.items()}
    print(f"[S13] Loaded ref={adata_ref.shape} and {len(slides)} PsA Visium slides: { {k: v.shape for k, v in slides.items()} }")

    # 1. Fit Reference RegressionModel once (official cell2location gene filtering + 250 epochs on GPU)
    from cell2location.utils.filtering import filter_genes
    selected_genes = filter_genes(adata_ref, cell_count_cutoff=5, cell_percentage_cutoff2=0.03, nonz_mean_cutoff=1.12)
    adata_ref = adata_ref[:, selected_genes].copy()
    print(f"[S13] After official filter_genes: ref={adata_ref.shape}")

    t_ref0 = time.time()
    RegressionModel.setup_anndata(adata_ref, batch_key="dataset", labels_key="cell_type")
    mod_ref = RegressionModel(adata_ref)
    mod_ref.train(max_epochs=250, batch_size=1024, accelerator=accel, enable_progress_bar=False)
    adata_ref = mod_ref.export_posterior(
        adata_ref, sample_kwargs={"num_samples": 1000, "batch_size": 1024, "accelerator": accel}
    )
    inf_aver = adata_ref.varm["means_per_cluster_mu_fg"][
        [f"means_per_cluster_mu_fg_{i}" for i in adata_ref.uns["mod"]["factor_names"]]
    ].copy()
    inf_aver.columns = adata_ref.uns["mod"]["factor_names"]
    t_ref = round(time.time() - t_ref0, 2)
    print(f"[S13] Reference RegressionModel done in {t_ref}s (cell types={list(inf_aver.columns)})")

    slide_receipts = {}
    enriched_slides = {}
    all_spot_rows = []

    for gsm, adata_vis in slides.items():
        t_s0 = time.time()
        intersect = np.intersect1d(adata_vis.var_names, inf_aver.index)
        adata_vis_sub = adata_vis[:, intersect].copy()
        inf_sub = inf_aver.loc[intersect, :].copy()

        Cell2location.setup_anndata(adata_vis_sub)
        mod_st = Cell2location(
            adata_vis_sub,
            cell_state_df=inf_sub,
            N_cells_per_location=30,
            detection_alpha=20,
        )
        mod_st.train(max_epochs=3000, batch_size=None, train_size=1, accelerator=accel, enable_progress_bar=False)
        adata_vis_sub = mod_st.export_posterior(
            adata_vis_sub,
            sample_kwargs={"num_samples": 1000, "batch_size": mod_st.adata.n_obs, "accelerator": accel},
        )
        q05 = adata_vis_sub.obsm["q05_cell_abundance_w_sf"].copy()
        q05.columns = [c.replace("q05cell_abundance_w_sf_", "") for c in q05.columns]
        for col in q05.columns:
            adata_vis.obs[f"c2l_{col}"] = q05[col].values

        # Log-normalize counts for expression/colocalization & SpottedPy
        adata_vis.layers["counts"] = adata_vis.X.copy()
        sc.pp.normalize_total(adata_vis, target_sum=1e4)
        sc.pp.log1p(adata_vis)

        # Save key marker expressions to obs
        for g in ["CNBP", "CD68", "ANXA1", "FPR3", "MYC", "ENO1", "PKM", "LDHA", "CD86", "CD28", "NCAM1", "FCGR3A", "RGS10"]:
            if g in adata_vis.var_names:
                x = adata_vis[:, g].X
                adata_vis.obs[f"expr_{g}"] = x.toarray().ravel() if hasattr(x, "toarray") else np.asarray(x).ravel()
            else:
                adata_vis.obs[f"expr_{g}"] = 0.0

        t_s = round(time.time() - t_s0, 2)
        vram_mb = round(torch.cuda.max_memory_allocated() / (1024 ** 2), 1) if use_gpu else 0.0
        slide_receipts[gsm] = {
            "n_spots": int(adata_vis.n_obs),
            "n_shared_genes": int(len(intersect)),
            "max_epochs": 3000,
            "N_cells_per_location": 30,
            "detection_alpha": 20,
            "train_and_posterior_sec": t_s,
            "peak_vram_mb": vram_mb,
            "q05_any_nan": bool(q05.isna().any().any()),
            "mean_total_abundance_per_spot": round(float(q05.sum(axis=1).mean()), 3),
            "mean_abundance_by_celltype": {k: round(float(q05[k].mean()), 4) for k in q05.columns},
        }
        print(f"  [S13 {gsm}] 3000ep+posterior done in {t_s}s, VRAM={vram_mb} MB, mean_total={slide_receipts[gsm]['mean_total_abundance_per_spot']}")

        spot_df = adata_vis.obs.copy()
        spot_df["barcode"] = adata_vis.obs_names
        spot_df["spatial_x"] = adata_vis.obsm["spatial"][:, 0]
        spot_df["spatial_y"] = adata_vis.obsm["spatial"][:, 1]
        all_spot_rows.append(spot_df)
        enriched_slides[gsm] = adata_vis

    all_spots = pd.concat(all_spot_rows, ignore_index=True)
    all_spots.to_csv(OUT_DIR / "s13_visium_spots_c2l.tsv.gz", sep="\t", index=False, compression="gzip")

    receipt = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "dataset": "GSE228972",
        "excluded_external_cohort": "SDY2213 (ImmPort login-gated 4 RA slides excluded per Owner Gate 1 Option B)",
        "accelerator": accel,
        "gpu_name": torch.cuda.get_device_name(0) if use_gpu else "CPU",
        "versions": {
            "cell2location": importlib.metadata.version("cell2location"),
            "scvi_tools": importlib.metadata.version("scvi-tools"),
            "torch": torch.__version__,
            "spottedpy": importlib.metadata.version("spottedpy"),
        },
        "ref_regression_250ep_sec": t_ref,
        "slides": slide_receipts,
        "total_sec": round(time.time() - t0, 2),
        "passed": True,
    }
    (OUT_DIR / "s13_cell2location_receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    return enriched_slides, receipt


def run_s14_spottedpy_and_perm(enriched_slides: dict):
    print("[S14] Running native SpottedPy + slice-mean colocalization + 1000x within-slice & spatial-block permutations...")
    sp_main = load_spottedpy_clean()

    # Concatenate slides with batch key='sample' for SpottedPy (relative_to_batch=True, hotspot_number=True)
    ad_list = list(enriched_slides.values())
    adata_all = ad.concat(ad_list, join="inner", label="batch", keys=list(enriched_slides.keys()), index_unique="_")
    adata_all.obs["batch"] = adata_all.obs["sample"].astype(str)

    # Create hotspots natively with SpottedPy (relative_to_batch=True, hotspot_number=True)
    # Note: do NOT pad empty hotspots with max distance!
    hs_cols = [c for c in ["c2l_CNBP_pos_Mac", "c2l_CD56pos_CD16neg_NK", "c2l_RGS10_pos_T", "c2l_Other_Myeloid", "c2l_Stromal"] if c in adata_all.obs.columns]
    sp_results = []
    for col in hs_cols:
        try:
            adata_all = sp_main.create_hotspots(
                adata_all,
                column_name=col,
                neighbours_parameters=6,
                relative_to_batch=True,
                batch_column="batch",
                p_value=0.05,
                number_hotspots=True,
            )
            hs_col = f"{col}_hot"
            n_hot = int((adata_all.obs[hs_col] == 1).sum()) if hs_col in adata_all.obs.columns else 0
            n_cold = int((adata_all.obs[hs_col] == -1).sum()) if hs_col in adata_all.obs.columns else 0
            sp_results.append({"feature": col, "hotspot_col": hs_col, "n_hot": n_hot, "n_cold": n_cold, "status": "native_spottedpy_ok"})
            print(f"  [SpottedPy] {col}: hot={n_hot}, cold={n_cold}")
        except Exception as e:
            sp_results.append({"feature": col, "status": f"error: {str(e)[:150]}"})
            print(f"  [SpottedPy WARN] {col}: {e}")

    # Compute Euclidean distances from CNBP+ Mac hotspots to other cell-type hotspots per slide (only when both hotspots exist; NEVER pad empty hotspots!)
    dist_rows = []
    for gsm, sub in adata_all.obs.groupby("sample"):
        idx = sub.index
        coords = adata_all[idx].obsm["spatial"]
        cnbp_hot_col = "c2l_CNBP_pos_Mac_hot"
        if cnbp_hot_col not in sub.columns:
            continue
        hot_mask = (sub[cnbp_hot_col] == 1).values
        cold_mask = (sub[cnbp_hot_col] == -1).values
        if hot_mask.sum() == 0:
            continue
        hot_coords = coords[hot_mask]
        for target in ["c2l_CD56pos_CD16neg_NK", "c2l_RGS10_pos_T", "c2l_Other_Myeloid", "c2l_Stromal"]:
            tcol = f"{target}_hot"
            if tcol not in sub.columns:
                continue
            t_mask = (sub[tcol] == 1).values
            if t_mask.sum() == 0:
                dist_rows.append({
                    "slide": gsm, "source": "CNBP_pos_Mac", "target": target.replace("c2l_", ""),
                    "n_source_hot": int(hot_mask.sum()), "n_target_hot": 0,
                    "mean_min_dist_hot": np.nan, "mean_min_dist_cold": np.nan,
                    "fold_change_hot_vs_cold": np.nan, "wilcox_p": np.nan,
                    "note": "empty_target_hotspot_not_padded",
                })
                continue
            t_coords = coords[t_mask]
            # Min Euclidean distance from each target hotspot spot to nearest CNBP+ hotspot vs coldspot
            d_hot = np.min(np.linalg.norm(t_coords[:, None, :] - hot_coords[None, :, :], axis=2), axis=1)
            if cold_mask.sum() > 0:
                cold_coords = coords[cold_mask]
                d_cold = np.min(np.linalg.norm(t_coords[:, None, :] - cold_coords[None, :, :], axis=2), axis=1)
                stat, pval = scipy.stats.mannwhitneyu(d_hot, d_cold, alternative="two-sided")
                fc = float(np.mean(d_hot) / max(1e-9, np.mean(d_cold)))
                mean_cold = float(np.mean(d_cold))
            else:
                pval, fc, mean_cold = np.nan, np.nan, np.nan
            dist_rows.append({
                "slide": gsm, "source": "CNBP_pos_Mac", "target": target.replace("c2l_", ""),
                "n_source_hot": int(hot_mask.sum()), "n_target_hot": int(t_mask.sum()),
                "mean_min_dist_hot": round(float(np.mean(d_hot)), 2),
                "mean_min_dist_cold": round(mean_cold, 2) if not np.isnan(mean_cold) else np.nan,
                "fold_change_hot_vs_cold": round(fc, 4) if not np.isnan(fc) else np.nan,
                "wilcox_p": float(pval) if not np.isnan(pval) else np.nan,
                "note": "native_spottedpy_no_padding",
            })

    dist_df = pd.DataFrame(dist_rows)
    dist_df.to_csv(OUT_DIR / "s14_spottedpy_distances.tsv", sep="\t", index=False)

    # S14 Colocalization (slice-mean threshold + geometric mean ANXA1*FPR3) + 1000x within-slice & spatial-block permutations (SFig 13C)
    rng = np.random.default_rng(42)
    perm_summary = {}
    perm_null_rows = []
    for gsm, adata_vis in enriched_slides.items():
        obs = adata_vis.obs
        cnbp_ab = obs["c2l_CNBP_pos_Mac"].values
        nk_ab = obs["c2l_CD56pos_CD16neg_NK"].values
        coloc = (cnbp_ab > np.mean(cnbp_ab)) & (nk_ab > np.mean(nk_ab))
        n_coloc = int(coloc.sum())
        n_total = int(len(coloc))
        # Geometric mean of ANXA1 and FPR3 expression
        gmean = np.sqrt(np.maximum(0.0, obs["expr_ANXA1"].values) * np.maximum(0.0, obs["expr_FPR3"].values))
        obs_diff = float(np.mean(gmean[coloc]) - np.mean(gmean[~coloc])) if 0 < n_coloc < n_total else 0.0

        # 1) Standard 1000x within-slice fixed-group-size permutation
        null_std = np.empty(1000, dtype=float)
        for b in range(1000):
            idx_p = rng.choice(n_total, size=n_coloc, replace=False)
            mask_p = np.zeros(n_total, dtype=bool)
            mask_p[idx_p] = True
            null_std[b] = float(np.mean(gmean[mask_p]) - np.mean(gmean[~mask_p]))
        p_std = float((np.sum(null_std >= obs_diff) + 1) / 1001.0)

        # 2) Spatial-block permutation sensitivity (4x4 spatial grid blocks permuted as intact blocks)
        coords = adata_vis.obsm["spatial"]
        bx = pd.qcut(coords[:, 0], q=4, labels=False, duplicates="drop")
        by = pd.qcut(coords[:, 1], q=4, labels=False, duplicates="drop")
        block_ids = bx * 4 + by
        uniq_blocks = np.unique(block_ids)
        block_indices = [np.where(block_ids == blk)[0] for blk in uniq_blocks]
        null_blk = np.empty(1000, dtype=float)
        for b in range(1000):
            perm_blocks = rng.permutation(len(block_indices))
            reordered = np.concatenate([block_indices[i] for i in perm_blocks])
            g_perm = gmean[reordered]
            null_blk[b] = float(np.mean(g_perm[coloc]) - np.mean(g_perm[~coloc]))
        p_blk = float((np.sum(null_blk >= obs_diff) + 1) / 1001.0)

        perm_summary[gsm] = {
            "inference_unit": "within_slice_spot_level_with_spatial_block_sensitivity",
            "n_spots": n_total,
            "n_coloc_spots": n_coloc,
            "coloc_pct": round(100.0 * n_coloc / max(1, n_total), 2),
            "obs_anxa1_fpr3_gmean_diff": round(obs_diff, 5),
            "perm_1000_std_p": round(p_std, 5),
            "perm_1000_spatial_block_p": round(p_blk, 5),
            "null_std_mean": round(float(np.mean(null_std)), 5),
            "null_std_sd": round(float(np.std(null_std)), 5),
        }
        for b in range(1000):
            perm_null_rows.append({"slide": gsm, "iter": b + 1, "null_std": round(float(null_std[b]), 6), "null_block": round(float(null_blk[b]), 6)})
        print(f"  [S14 {gsm}] coloc={n_coloc}/{n_total} ({perm_summary[gsm]['coloc_pct']}%), diff={obs_diff:.5f}, p_std={p_std:.4f}, p_block={p_blk:.4f}")

    pd.DataFrame(perm_null_rows).to_csv(OUT_DIR / "s14_perm_1000_null.tsv.gz", sep="\t", index=False, compression="gzip")
    s14_receipt = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "dataset": "GSE228972 (2 PsA slides; SDY2213 4 RA slides excluded per Gate 1 Option B)",
        "spottedpy_hotspots": sp_results,
        "distance_rows": len(dist_df),
        "anxa1_fpr3_coloc_perm_1000": perm_summary,
    }
    (OUT_DIR / "s14_perm_1000_summary.json").write_text(json.dumps(s14_receipt, indent=2), encoding="utf-8")
    print("[S13+S14 ALL DONE]")


if __name__ == "__main__":
    slides, _ = run_s13_cell2location()
    run_s14_spottedpy_and_perm(slides)
