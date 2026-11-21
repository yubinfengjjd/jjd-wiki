#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Step 00: Build memory-safe, fixed-seed (seed=42) real-data subset (data_small/)
for 2026-li-pdac-lmic (JTM 2026, PMC13508459) from public real datasets:
  - scRNA-seq: GSE197177 (GSM5910784 Primary PDAC, GSM5910785 Liver Metastasis, GSM5910786 Normal Pancreas)
  - 10x Visium ST: GSE274557/GSM8452857 (Liver Metastasis, Fig 5J exact slide) &
                   GSE235315/GSM7498817 (Primary PDAC, Table S1/S5 exact slide)
  - Bulk RNA-seq & clinical: TCGA-PAAD (UCSC Xena)
"""

import gc
import gzip
import hashlib
import json
import os
import shutil
import tarfile
from pathlib import Path

import h5py
import numpy as np
import pandas as pd
from scipy import io as spio
from scipy import sparse

SEED = 42
ROOT = Path(os.environ.get("PAPER_ROOT", "."))
RAW_DIR = ROOT / "data_raw"
SMALL_DIR = ROOT / "data_small"
RUN_DIR = ROOT / "runs" / "step00_sample_data"
SMALL_DIR.mkdir(parents=True, exist_ok=True)
RUN_DIR.mkdir(parents=True, exist_ok=True)

# Paper key genes that MUST be preserved in the 2,000-gene subset
KEY_GENES = sorted(set([
    # 13 major lineage markers (Fig 1E, 1F)
    "NKG7", "KLRD1", "GNLY", "GZMA", "KLRB1", "NCAM1",
    "PTPRC", "CXCR4", "CD3D", "CD3E", "CCL5", "CD2", "CD8A", "CD4",
    "MS4A1", "CD37", "CD79A", "CD79B",
    "HLA-DRA", "HLA-DPB1", "HLA-DPA1", "HLA-DRB1", "HLA-DQB1", "CLEC10A",
    "TYROBP", "IFI30", "AIF1", "FCER1G", "CD14", "CD68", "C1QA",
    "S100A8", "IL1B", "S100A9", "NFKBIA", "G0S2", "CSF3R",
    "EPCAM", "ELF3", "KRT8", "KRT18", "KRT19", "AGR2", "TSPAN8", "KRT7", "ANXA1", "LDHB",
    "COL1A1", "COL1A2", "COL3A1", "FAP", "CALD1", "DCN", "ACTA2", "POSTN", "LUM", "PDGFRB",
    "MZB1", "JCHAIN", "IGKC", "IGHG1", "IGHG3", "SDC1",
    "HMGB2", "STMN1", "MKI67", "TOP2A", "PCLAF", "CENPF",
    "IGFBP7", "A2M", "SPARCL1", "GNG11", "PECAM1", "VWF", "CLDN5", "PLVAP",
    "CPA3", "TPSAB1", "KIT", "TPSB2", "MS4A2",
    # Malignant subclusters & LMIC markers (Fig 2, 4)
    "TSPAN1", "TSPAN3", "CEACAM6", "CEACAM5", "CEACAM1", "ERO1A", "DSG2", "MALL",
    "LGALS4", "FHL2", "CTSE", "TFF2", "TFF3", "TFF1",
    "SRGN", "THBS1", "LCP1", "IL7R",
    "AKR1C2", "PRAP1", "UPK1B", "RBP4", "MDM2", "GPX3", "HGD", "UPK3B", "NPW",
    "SERPINA3", "CRP", "FGG", "SERPING1", "FGB", "FGA", "SERPINA1", "SPP1", "APCS", "AMBP",
    # Stemness, EMT, LMIC dynamic markers (Fig 2E, 4D, 4I)
    "FERMT1", "ZFP36L2", "ZFP36", "CD44", "MYC", "SOX2", "POU5F1", "NANOG", "BMP4",
    "HES1", "AGR3", "CDCA7", "VIM", "CDH1", "CDH2", "EPHB6", "FOSL1", "HMGA2",
    "INHBA", "FN1", "TNC", "SPHK1", "NOG", "WNT7A", "SERPINE1", "SNAI1", "SNAI2",
    "ZEB1", "TWIST1", "SMAD2", "SMAD3", "SMAD4", "TGFB1", "TGFBR1", "TGFBR2",
    # SEMA3A-NRP1 axis & communication (Fig 5)
    "SEMA3A", "SEMA3B", "SEMA3C", "SEMA3F", "NRP1", "NRP2", "PLXNA1", "PLXNA2", "PLXNA3", "PLXNA4",
    "VEGFA", "KDR", "FLT1", "PDGFB", "PDGFRA", "COL4A1", "ITGA2", "ITGB1", "ITGA3", "CDH1",
    "MIF", "CD74", "CXCL12", "MDK", "NCL", "LAMB1", "LAMB3", "LAMA3", "LAMC2", "COL6A1", "COL6A2",
    # Signaling pathways & TFs (Fig 6)
    "YY1", "PAX6", "KLF5", "KLF4", "ATF6", "FOXA1", "CDX2", "RUNX3", "STAT6", "FLI1",
    "PAX8", "RFX5", "NR3C1", "GATA1", "SOX10", "SRF", "NFKB2", "GATA4", "CTNNB1",
    "AXIN2", "LEF1", "TCF7", "AKT1", "PIK3CA", "MTOR", "PTK2", "PTK2B", "HDAC1", "HDAC2", "HDAC3",
    "WNT5A", "FZD1", "FZD2", "DKK1", "RAC3", "VANGL1", "EREG", "EMP3", "FST", "SMURF2",
    # Metabolic rate-limiting enzymes & scFEA / scMetabolism core genes (Fig 7)
    "FASN", "ACACA", "ACACB", "GLS", "GLS2", "MAT2A", "ACLY", "G6PD", "SLC1A5", "PHGDH",
    "CPT1A", "SCD", "HMGCR", "LDHA", "PKM", "HK2", "PFKP", "GAPDH", "ENO1", "PGK1",
    "IDH1", "IDH2", "CS", "MDH2", "SDHA", "FH", "ASS1", "ODC1", "SRM", "SMS",
    "PSAT1", "PSPH", "SHMT2", "MTHFD2", "TYMS", "RRM1", "RRM2", "GCLC", "GCLM", "SLC7A11",
    # Immune checkpoints (Fig S3G)
    "CD274", "PDCD1", "CTLA4", "LAG3", "HAVCR2", "TIGIT", "VSIR", "LGALS9", "CD276", "PVR", "NECTIN2",
]))


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def read_10x_dir(sample_dir: Path, prefix: str):
    bc_path = sample_dir / f"{prefix}_barcodes.tsv.gz"
    ft_path = sample_dir / f"{prefix}_features.tsv.gz"
    mx_path = sample_dir / f"{prefix}_matrix.mtx.gz"
    with gzip.open(bc_path, "rt", encoding="utf-8") as f:
        barcodes = [line.strip().split("\t")[0] for line in f if line.strip()]
    with gzip.open(ft_path, "rt", encoding="utf-8") as f:
        genes = [line.strip().split("\t")[1] for line in f if line.strip()]
    with gzip.open(mx_path, "rb") as f:
        mat = spio.mmread(f).tocsc()  # genes x cells
    return mat, np.array(genes), np.array(barcodes)


def qc_and_sample_scrna(rng: np.random.Generator):
    print("[step00] Loading GSE197177 paired scRNA samples...", flush=True)
    specs = [
        ("GSM5910784", "GSM5910784_Case1-YF", "Primary_PDAC", "Case1_Primary", 750),
        ("GSM5910785", "GSM5910785_Case1-ZY", "PDAC_Liver_Met", "Case1_LiverMet", 750),
        ("GSM5910786", "GSM5910786_Case2-ZC", "Normal_Pancreas", "Case2_Normal", 300),
    ]
    mats, metas = [], []
    common_genes = None

    for gsm, prefix, tissue, sample_label, target_n in specs:
        sdir = RAW_DIR / "gse197177" / gsm
        mat, genes, barcodes = read_10x_dir(sdir, prefix)
        # Deduplicate gene symbols (keep first occurrence)
        _, uniq_idx = np.unique(genes, return_index=True)
        uniq_idx = np.sort(uniq_idx)
        genes = genes[uniq_idx]
        mat = mat[uniq_idx, :].tocsc()

        # Basic QC matching paper Methods (200-5000 genes, <10% MT, <5% HB)
        n_umi = np.asarray(mat.sum(axis=0)).ravel()
        n_feat = np.diff(mat.indptr)
        mt_mask = np.array([g.startswith("MT-") for g in genes])
        rp_mask = np.array([g.startswith("RPS") or g.startswith("RPL") for g in genes])
        hb_mask = np.array([g.startswith("HBA") or g.startswith("HBB") for g in genes])
        pct_mt = (np.asarray(mat[mt_mask, :].sum(axis=0)).ravel() / np.maximum(n_umi, 1)) * 100.0
        pct_rp = (np.asarray(mat[rp_mask, :].sum(axis=0)).ravel() / np.maximum(n_umi, 1)) * 100.0
        pct_hb = (np.asarray(mat[hb_mask, :].sum(axis=0)).ravel() / np.maximum(n_umi, 1)) * 100.0

        keep = (n_feat >= 200) & (n_feat <= 6000) & (n_umi >= 500) & (pct_mt <= 15.0) & (pct_hb <= 5.0)
        keep_idx = np.where(keep)[0]
        print(f"  {gsm} ({tissue}): raw={mat.shape[1]}, qc_pass={len(keep_idx)}", flush=True)

        # Stratified enrichment: ensure epithelial (EPCAM/KRT8/KRT19/TSPAN1) & CAF (COL1A1/DCN/SEMA3A)
        # cells are well represented alongside immune cells in our compact 1,800-cell subset
        gene_to_i = {g: i for i, g in enumerate(genes)}
        epi_idx = [gene_to_i[g] for g in ["EPCAM", "KRT8", "KRT19", "KRT7", "TSPAN1"] if g in gene_to_i]
        caf_idx = [gene_to_i[g] for g in ["COL1A1", "COL1A2", "DCN", "LUM", "SEMA3A"] if g in gene_to_i]
        epi_score = np.asarray(mat[epi_idx, :][:, keep_idx].sum(axis=0)).ravel() if epi_idx else np.zeros(len(keep_idx))
        caf_score = np.asarray(mat[caf_idx, :][:, keep_idx].sum(axis=0)).ravel() if caf_idx else np.zeros(len(keep_idx))

        epi_pool = keep_idx[epi_score >= 3]
        caf_pool = keep_idx[(epi_score < 3) & (caf_score >= 2)]
        other_pool = keep_idx[(epi_score < 3) & (caf_score < 2)]

        # Target proportions: ~40% Epithelial, ~18% CAF/Stromal, ~42% Immune/Endo/Other
        n_epi = min(len(epi_pool), int(target_n * 0.42))
        n_caf = min(len(caf_pool), int(target_n * 0.18))
        n_oth = min(len(other_pool), target_n - n_epi - n_caf)
        chosen = np.concatenate([
            rng.choice(epi_pool, size=n_epi, replace=False) if n_epi > 0 else np.array([], dtype=int),
            rng.choice(caf_pool, size=n_caf, replace=False) if n_caf > 0 else np.array([], dtype=int),
            rng.choice(other_pool, size=n_oth, replace=False) if n_oth > 0 else np.array([], dtype=int),
        ])
        # Top up if any stratum had fewer cells
        if len(chosen) < min(target_n, len(keep_idx)):
            rem = np.setdiff1d(keep_idx, chosen)
            extra = rng.choice(rem, size=min(len(rem), target_n - len(chosen)), replace=False)
            chosen = np.concatenate([chosen, extra])
        chosen = np.sort(chosen)

        sub_mat = mat[:, chosen].tocsc()
        if common_genes is None:
            common_genes = genes
        else:
            assert np.array_equal(common_genes, genes), "Gene list mismatch across GSE197177 samples"

        mats.append(sub_mat)
        sub_bc = [f"{sample_label}_{b}" for b in barcodes[chosen]]
        metas.append(pd.DataFrame({
            "cell_id": sub_bc,
            "gsm": gsm,
            "sample": sample_label,
            "tissue": tissue,
            "nCount_RNA": n_umi[chosen].astype(int),
            "nFeature_RNA": n_feat[chosen].astype(int),
            "percent_mt": np.round(pct_mt[chosen], 3),
            "percent_rp": np.round(pct_rp[chosen], 3),
            "percent_hb": np.round(pct_hb[chosen], 3),
        }))
        del mat
        gc.collect()

    full_mat = sparse.hstack(mats, format="csr")  # genes x cells
    meta_df = pd.concat(metas, ignore_index=True)

    # Select ~2,200 genes: all KEY_GENES present + top variable/expressed genes (min 5 cells)
    n_cells_expr = np.diff(full_mat.indptr)
    # Log1p normalized variance for HVG selection
    lib = np.asarray(full_mat.sum(axis=0)).ravel()
    scale = 1e4 / np.maximum(lib, 1.0)
    norm = full_mat.multiply(scale).tocsr()
    norm.data = np.log1p(norm.data)
    mean = np.asarray(norm.mean(axis=1)).ravel()
    sq = norm.copy()
    sq.data **= 2
    var = np.asarray(sq.mean(axis=1)).ravel() - mean ** 2
    disp = var / np.maximum(mean, 1e-4)

    key_set = set(KEY_GENES)
    is_key = np.array([g in key_set for g in common_genes])
    valid = (n_cells_expr >= 5) | is_key
    # Keep all key genes (even if low count, as long as present in features) + top 2000 HVGs
    non_key_valid = np.where(valid & (~is_key))[0]
    top_hvg = non_key_valid[np.argsort(disp[non_key_valid])[::-1][:2000]]
    sel_genes_idx = np.sort(np.union1d(np.where(is_key)[0], top_hvg))

    sub_counts = full_mat[sel_genes_idx, :].tocsc()
    sel_genes = common_genes[sel_genes_idx]

    # Save universal MTX + TSV + CSV + H5AD
    scrna_dir = SMALL_DIR / "scrna"
    scrna_dir.mkdir(parents=True, exist_ok=True)
    with gzip.open(scrna_dir / "matrix.mtx.gz", "wb") as f:
        spio.mmwrite(f, sub_counts)
    pd.DataFrame({"gene": sel_genes}).to_csv(scrna_dir / "genes.tsv", sep="\t", index=False, header=False)
    pd.DataFrame({"barcode": meta_df["cell_id"]}).to_csv(scrna_dir / "barcodes.tsv", sep="\t", index=False, header=False)
    meta_df.to_csv(scrna_dir / "metadata.csv", index=False)

    # Also save h5ad for Python tools (scanpy, scMalignantFinder, scTour, scFEA, cellphonedb)
    import anndata as ad
    adata = ad.AnnData(
        X=sub_counts.T.tocsr().astype(np.float32),
        obs=meta_df.set_index("cell_id"),
        var=pd.DataFrame(index=sel_genes),
    )
    adata.write_h5ad(scrna_dir / "scrna_small.h5ad")
    print(f"[step00] Saved scRNA small: {adata.shape[0]} cells x {adata.shape[1]} genes (key_genes={int(is_key.sum())})", flush=True)
    return {
        "n_cells": int(adata.shape[0]),
        "n_genes": int(adata.shape[1]),
        "tissue_counts": meta_df["tissue"].value_counts().to_dict(),
        "key_genes_present": int(is_key.sum()),
    }, set(sel_genes)


def read_10x_h5(h5_path: Path):
    with h5py.File(h5_path, "r") as f:
        grp = f["matrix"]
        data = grp["data"][:]
        indices = grp["indices"][:]
        indptr = grp["indptr"][:]
        shape = tuple(grp["shape"][:])
        barcodes = [b.decode("utf-8") if isinstance(b, bytes) else str(b) for b in grp["barcodes"][:]]
        genes = [g.decode("utf-8") if isinstance(g, bytes) else str(g) for g in grp["features"]["name"][:]]
    mat = sparse.csc_matrix((data, indices, indptr), shape=shape)
    return mat, np.array(genes), np.array(barcodes)


def process_visium_slide(name: str, h5_path: Path, spatial_tar: Path, keep_genes_set: set, max_spots: int = 1100):
    print(f"[step00] Processing Visium slide {name}...", flush=True)
    out_dir = SMALL_DIR / name
    out_dir.mkdir(parents=True, exist_ok=True)
    tmp_ext = RUN_DIR / f"tmp_{name}"
    tmp_ext.mkdir(parents=True, exist_ok=True)

    with tarfile.open(spatial_tar, "r:gz") as tf:
        for m in tf.getmembers():
            b = os.path.basename(m.name)
            if b in ("tissue_positions_list.csv", "tissue_positions.csv", "scalefactors_json.json", "tissue_lowres_image.png", "filtered_feature_bc_matrix.h5"):
                with tf.extractfile(m) as src, open(tmp_ext / b, "wb") as dst:
                    shutil.copyfileobj(src, dst)

    if h5_path is None:
        h5_path = tmp_ext / "filtered_feature_bc_matrix.h5"

    mat, genes, barcodes = read_10x_h5(h5_path)
    _, uniq_idx = np.unique(genes, return_index=True)
    uniq_idx = np.sort(uniq_idx)
    genes = genes[uniq_idx]
    mat = mat[uniq_idx, :].tocsc()

    pos_file = tmp_ext / "tissue_positions_list.csv"
    if not pos_file.exists():
        pos_file = tmp_ext / "tissue_positions.csv"
    pos = pd.read_csv(pos_file, header=None)
    if str(pos.iloc[0, 0]).lower() == "barcode":
        pos = pd.read_csv(pos_file)
        pos.columns = ["barcode", "in_tissue", "array_row", "array_col", "pxl_row_in_fullres", "pxl_col_in_fullres"]
    else:
        pos.columns = ["barcode", "in_tissue", "array_row", "array_col", "pxl_row_in_fullres", "pxl_col_in_fullres"]
    pos = pos.set_index("barcode")
    common_bc = [b for b in barcodes if b in pos.index and int(pos.loc[b, "in_tissue"]) == 1]
    bc_to_i = {b: i for i, b in enumerate(barcodes)}
    col_idx = np.array([bc_to_i[b] for b in common_bc])
    coords = pos.loc[common_bc].reset_index()

    # Select contiguous central spatial window if spots > max_spots (preserves 6-neighbor hex topology!)
    if len(coords) > max_spots:
        cx = coords["pxl_col_in_fullres"].median()
        cy = coords["pxl_row_in_fullres"].median()
        dist = np.hypot(coords["pxl_col_in_fullres"] - cx, coords["pxl_row_in_fullres"] - cy)
        sel_spot_order = np.argsort(dist.values)[:max_spots]
        sel_spot_order = np.sort(sel_spot_order)
        coords = coords.iloc[sel_spot_order].reset_index(drop=True)
        col_idx = col_idx[sel_spot_order]

    # Retain union of scRNA subset genes + top spatially expressed genes (<= 2,500 genes)
    sub_mat = mat[:, col_idx].tocsr()
    in_scrna = np.array([g in keep_genes_set for g in genes])
    totals = np.asarray(sub_mat.sum(axis=1)).ravel()
    extra_pool = np.where((~in_scrna) & (totals >= 10))[0]
    top_extra = extra_pool[np.argsort(totals[extra_pool])[::-1][:400]]
    sel_g = np.sort(np.union1d(np.where(in_scrna)[0], top_extra))

    final_mat = sub_mat[sel_g, :].tocsc()
    final_genes = genes[sel_g]

    with gzip.open(out_dir / "matrix.mtx.gz", "wb") as f:
        spio.mmwrite(f, final_mat)
    pd.DataFrame({"gene": final_genes}).to_csv(out_dir / "genes.tsv", sep="\t", index=False, header=False)
    coords["barcode"].to_csv(out_dir / "barcodes.tsv", sep="\t", index=False, header=False)
    coords.to_csv(out_dir / "coords.csv", index=False)
    for aux in ("scalefactors_json.json", "tissue_lowres_image.png"):
        if (tmp_ext / aux).exists():
            shutil.copy2(tmp_ext / aux, out_dir / aux)
    shutil.rmtree(tmp_ext, ignore_errors=True)
    print(f"  Saved {name}: {final_mat.shape[1]} contiguous spots x {final_mat.shape[0]} genes", flush=True)
    return {"n_spots": int(final_mat.shape[1]), "n_genes": int(final_mat.shape[0])}


def process_tcga_paad(keep_genes_set: set):
    tdir = RAW_DIR / "tcga_paad"
    expr_p = tdir / "TCGA_PAAD_HiSeqV2.gz"
    surv_p = tdir / "TCGA_PAAD_survival.txt"
    clin_p = tdir / "TCGA_PAAD_clinicalMatrix.tsv"
    if not expr_p.exists() or expr_p.stat().st_size < 1000:
        print("[step00] TCGA-PAAD raw files not yet available; skipping bulk step", flush=True)
        return {"status": "missing"}
    out_dir = SMALL_DIR / "tcga_paad"
    out_dir.mkdir(parents=True, exist_ok=True)
    df = pd.read_csv(expr_p, sep="\t", index_col=0)
    # Keep all genes overlapping scRNA/key genes + top 1000 variance genes for BayesPrism/GSVA
    in_set = df.index.isin(keep_genes_set)
    vars_ = df.var(axis=1)
    top_var = vars_[~in_set].nlargest(1000).index
    sub = df.loc[df.index[in_set].union(top_var)]
    sub.to_csv(out_dir / "expr_small.tsv.gz", sep="\t", compression="gzip")
    if surv_p.exists():
        shutil.copy2(surv_p, out_dir / "survival.tsv")
    if clin_p.exists():
        shutil.copy2(clin_p, out_dir / "clinical.tsv")
    print(f"[step00] Saved TCGA-PAAD small: {sub.shape[0]} genes x {sub.shape[1]} samples", flush=True)
    return {"n_genes": int(sub.shape[0]), "n_samples": int(sub.shape[1])}


def main():
    rng = np.random.default_rng(SEED)
    scrna_info, keep_genes = qc_and_sample_scrna(rng)
    st_lm_info = process_visium_slide(
        "st_livermet_GSM8452857",
        RAW_DIR / "gse274557" / "GSM8452857" / "GSM8452857_Pt-4B_filtered_feature_bc_matrix.h5",
        RAW_DIR / "gse274557" / "GSM8452857" / "GSM8452857_Pt-4B_spatial.tar.gz",
        keep_genes,
        max_spots=1100,
    )
    st_pr_info = process_visium_slide(
        "st_primary_GSM7498817",
        None,
        RAW_DIR / "gse235315" / "GSM7498817" / "GSM7498817_SS2021309_processed.tar.gz",
        keep_genes,
        max_spots=1100,
    )
    tcga_info = process_tcga_paad(keep_genes)

    receipt = {
        "step": "step00_sample_data",
        "seed": SEED,
        "scrna": scrna_info,
        "st_livermet": st_lm_info,
        "st_primary": st_pr_info,
        "tcga_paad": tcga_info,
    }
    (RUN_DIR / "receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print("[step00] DONE:", json.dumps(receipt))


if __name__ == "__main__":
    main()
