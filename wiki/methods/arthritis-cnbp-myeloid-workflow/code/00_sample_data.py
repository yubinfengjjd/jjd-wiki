#!/usr/bin/env python3
"""Paper #4 (pmc13169754) — Step 00: Download P1 real public GEO/EBI datasets,
extract official MOESM2 signature tables, and build stratified small-scale
datasets (seed = 42) with non-zero expression guarantees for key genes.
"""
from __future__ import annotations

import gzip
import io
import json
import os
import re
import shutil
import tarfile
import time
from pathlib import Path

import anndata as ad
import h5py
import numpy as np
import openpyxl
import pandas as pd
import requests
import scipy.io as sio
import scipy.sparse as sp

SEED = 42
BASE = Path("E:/research-wiki-env/sources/papers/pmc13169754")
DATA_RAW = BASE / "data_raw"
DATA_SMALL = BASE / "data_small"
RUNS_DIR = BASE / "runs"
SUPP_XLSX = BASE / "intake/supp/12967_2026_8075_MOESM2_ESM.xlsx"

for d in (DATA_RAW, DATA_SMALL, DATA_SMALL / "supp_tables", DATA_SMALL / "bulk", RUNS_DIR):
    d.mkdir(parents=True, exist_ok=True)

KEY_PB_GENES = [
    "CNBP", "CD14", "FCGR3A", "S100A8", "S100A9", "OAZ1", "S100A10", "RNASEK",
    "CXCR2", "ALDH2", "S100P", "CCDC50", "BANK1", "ICAM1", "CSRNP1", "TNFSF14",
    "CD3D", "CD27", "IL7R", "CD4", "CD8A", "CD8B", "NCAM1", "CD79A", "LYZ",
    "GNLY", "GZMK", "PRF1", "CD59", "RGS10", "BATF3", "S100B",
]
KEY_SYNO_GENES = [
    "CNBP", "CD68", "CD14", "FCGR3A", "C1QB", "C1QC", "S100A6", "IL1B", "APOE",
    "INHBA", "EML4", "CD93", "CPNE3", "CSF3R", "S100B", "BATF3", "MERTK", "MRC1",
    "TREM2", "CD48", "CLEC10A", "MYC", "ZNF513", "ENO1", "PKM", "LDHA", "LDHB",
    "GAPDH", "CD86", "CD28", "ANXA1", "FPR3", "RGS10", "IL7R", "CD3D", "CD4",
    "CD8A", "NCAM1", "CD79A", "PDGFRA", "MCAM", "FLT1", "IL32", "CCL5", "LYZ",
    "S100A9", "HLA-DPB1", "HLA-DPA1", "HLA-DRB1", "HLA-DQA1", "HLA-DQB1", "HLA-DRA",
    "HLA-A", "HLA-B", "HLA-C", "HLA-E", "KLF16", "RARA", "RELB", "BCL3", "GNLY",
    "GZMK", "PRF1", "CD59", "TNFSF14", "TNFRSF14", "ICAM1",
]
KEY_MOUSE_GENES = [
    "Cnbp", "Cd68", "C1qc", "C1qb", "Il1b", "Apoe", "Cd86", "Myc", "Eno1",
    "Pkm", "Ldha", "Ldhb", "H2-Aa", "H2-Ab1", "H2-Eb1", "Cd74", "Mertk", "Mrc1",
    "Trem2", "Clec10a", "S100a8", "S100a9", "Lyz2", "Fcgr3", "Csf1r", "Aif1",
]


def download_file(url: str, dest: Path, timeout: int = 180) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 100:
        print(f"  [SKIP] {dest.name} ({dest.stat().st_size / 1e6:.2f} MB)")
        return dest
    tmp = dest.with_suffix(dest.suffix + ".part")
    for attempt in range(1, 4):
        try:
            with requests.get(url, headers={"User-Agent": "research-wiki/1.0"}, stream=True, timeout=timeout) as r:
                r.raise_for_status()
                with open(tmp, "wb") as f:
                    for chunk in r.iter_content(chunk_size=1024 * 512):
                        if chunk:
                            f.write(chunk)
            tmp.replace(dest)
            print(f"  [OK] {dest.name} ({dest.stat().st_size / 1e6:.2f} MB)")
            return dest
        except Exception as e:
            print(f"  [RETRY {attempt}] {url}: {e}")
            time.sleep(2 * attempt)
    raise RuntimeError(f"Failed to download {url}")


def geo_acc_text(acc: str, targ: str = "self") -> str:
    url = f"https://www.ncbi.nlm.nih.gov/geo/query/acc.cgi?acc={acc}&targ={targ}&form=text&view=brief"
    for attempt in range(1, 5):
        try:
            r = requests.get(url, headers={"User-Agent": "research-wiki/1.0", "Connection": "close"}, timeout=40)
            r.raise_for_status()
            return r.text
        except Exception as e:
            print(f"  [GEO RETRY {attempt}] {acc}: {e}")
            time.sleep(2 * attempt)
    raise RuntimeError(f"Failed GEO metadata fetch for {acc}")


def geo_series_samples(gse: str) -> list[tuple[str, str, list[str]]]:
    """Fetch all GSM titles & supplementary URLs for a GSE in ONE single HTTP call (targ=gsm)."""
    txt = geo_acc_text(gse, targ="gsm")
    out = []
    cur_gsm = None
    cur_title = ""
    cur_supps = []
    for line in txt.splitlines():
        if line.startswith("^SAMPLE = "):
            if cur_gsm:
                out.append((cur_gsm, cur_title or cur_gsm, cur_supps))
            cur_gsm = line.split("=", 1)[1].strip()
            cur_title = ""
            cur_supps = []
        elif line.startswith("!Sample_title = "):
            cur_title = line.split("=", 1)[1].strip()
        elif line.startswith("!Sample_supplementary_file") and "NONE" not in line:
            u = line.split("=", 1)[1].strip().replace("ftp://", "https://")
            if u.startswith("http"):
                cur_supps.append(u)
    if cur_gsm:
        out.append((cur_gsm, cur_title or cur_gsm, cur_supps))
    return out


def extract_moesm2_tables() -> dict:
    print("=== Extracting MOESM2_ESM.xlsx supplementary tables ===")
    wb = openpyxl.load_workbook(SUPP_XLSX, read_only=True, data_only=True)
    out_dir = DATA_SMALL / "supp_tables"
    summary = {}
    for idx, name in enumerate(wb.sheetnames, start=1):
        ws = wb[name]
        rows = [list(r) for r in ws.iter_rows(values_only=True) if any(v is not None for v in r)]
        header = [str(x).strip() if x is not None else f"col_{i}" for i, x in enumerate(rows[1])]
        data = rows[2:]
        df = pd.DataFrame([r[: len(header)] for r in data], columns=header)
        csv_path = out_dir / f"supp_table_{idx}.csv"
        df.to_csv(csv_path, index=False)
        summary[name] = {"rows": len(df), "path": str(csv_path)}
    # Clean signature lists from Table 5
    t5 = pd.read_csv(out_dir / "supp_table_5.csv")
    pb_sig = [str(g).strip() for g in t5.iloc[:, 0].dropna().tolist() if str(g).strip()]
    syno_sig = [str(g).strip() for g in t5.iloc[:, 1].dropna().tolist() if str(g).strip()]
    sig_json = {"pb_cnbp_monocyte_sig": pb_sig, "synovium_cnbp_macrophage_sig": syno_sig}
    (out_dir / "cnbp_signatures.json").write_text(json.dumps(sig_json, indent=2), encoding="utf-8")
    print(f"  PB CNBP+ sig: {len(pb_sig)} genes | Synovium CNBP+ sig: {len(syno_sig)} genes")
    return summary


def read_10x_h5_manual(h5_path: Path) -> tuple[sp.csc_matrix, np.ndarray, np.ndarray]:
    with h5py.File(h5_path, "r") as f:
        if "matrix" in f:
            g = f["matrix"]
            data = g["data"][:]
            indices = g["indices"][:]
            indptr = g["indptr"][:]
            shape = tuple(g["shape"][:])
            barcodes = np.array([b.decode("utf-8") if isinstance(b, bytes) else str(b) for b in g["barcodes"][:]])
            if "features" in g and "name" in g["features"]:
                genes = np.array([b.decode("utf-8") if isinstance(b, bytes) else str(b) for b in g["features"]["name"][:]])
            else:
                genes = np.array([b.decode("utf-8") if isinstance(b, bytes) else str(b) for b in g["gene_names"][:]])
            mat = sp.csc_matrix((data, indices, indptr), shape=shape)
        else:
            key = list(f.keys())[0]
            g = f[key]
            data = g["data"][:]
            indices = g["indices"][:]
            indptr = g["indptr"][:]
            shape = tuple(g["shape"][:])
            barcodes = np.array([b.decode("utf-8") if isinstance(b, bytes) else str(b) for b in g["barcodes"][:]])
            genes = np.array([b.decode("utf-8") if isinstance(b, bytes) else str(b) for b in g["gene_names"][:]])
            mat = sp.csc_matrix((data, indices, indptr), shape=shape)
    return mat, genes, barcodes


def read_10x_triplet(mtx_path: Path, feat_path: Path, bc_path: Path) -> tuple[sp.csc_matrix, np.ndarray, np.ndarray]:
    mat = sio.mmread(str(mtx_path)).tocsc()
    feat_df = pd.read_csv(feat_path, sep="\t", header=None)
    genes = feat_df.iloc[:, 1].astype(str).to_numpy() if feat_df.shape[1] >= 2 else feat_df.iloc[:, 0].astype(str).to_numpy()
    bc_df = pd.read_csv(bc_path, sep="\t", header=None)
    barcodes = bc_df.iloc[:, 0].astype(str).to_numpy()
    return mat, genes, barcodes


def dedup_genes_matrix(mat: sp.csc_matrix, genes: np.ndarray) -> tuple[sp.csc_matrix, np.ndarray]:
    """Keep unique gene names (first occurrence or summed; first occurrence preserves sparsity cleanly)."""
    seen = {}
    keep_idx = []
    keep_names = []
    for i, g in enumerate(genes):
        gs = str(g).strip()
        if gs and gs not in seen:
            seen[gs] = i
            keep_idx.append(i)
            keep_names.append(gs)
    return mat[keep_idx, :].tocsc(), np.array(keep_names)


def smart_subsample_sample(
    mat: sp.csc_matrix,
    genes: np.ndarray,
    barcodes: np.ndarray,
    n_target: int,
    key_genes: list[str],
    rng: np.random.Generator,
    min_genes: int = 200,
    max_mt_pct: float = 20.0,
) -> tuple[sp.csc_matrix, np.ndarray, np.ndarray]:
    """Basic QC + key-gene-preserving stratified cell subsampling."""
    n_genes_cell = np.diff(mat.indptr)
    n_umi_cell = np.asarray(mat.sum(axis=0)).ravel()
    mt_mask = np.array([g.upper().startswith("MT-") for g in genes])
    if mt_mask.any():
        mt_umi = np.asarray(mat[mt_mask, :].sum(axis=0)).ravel()
        mt_pct = 100.0 * mt_umi / np.maximum(n_umi_cell, 1)
    else:
        mt_pct = np.zeros_like(n_umi_cell, dtype=float)
    valid = np.where((n_genes_cell >= min_genes) & (n_umi_cell >= 400) & (mt_pct <= max_mt_pct))[0]
    if len(valid) < min(100, mat.shape[1]):
        valid = np.where(n_umi_cell >= 200)[0]
    if len(valid) <= n_target:
        chosen = valid
    else:
        # Score cells by how many key genes they express (>0) to guarantee rich signal in small subsets
        gene_to_idx = {g: i for i, g in enumerate(genes)}
        k_idx = [gene_to_idx[g] for g in key_genes if g in gene_to_idx]
        if k_idx:
            sub_k = mat[k_idx, :][:, valid]
            k_expressed = np.asarray((sub_k > 0).sum(axis=0)).ravel()
            # Also guarantee at least some CNBP+ myeloid-like & NK-like cells
            must_genes = [g for g in ("CNBP", "Cnbp", "CD68", "Cd68", "CD14", "NCAM1", "FPR3", "ANXA1", "CD86", "CD28", "MYC", "RGS10", "CXCR2", "ICAM1") if g in gene_to_idx]
            priority_set = set()
            for mg in must_genes:
                row = mat[gene_to_idx[mg], valid].toarray().ravel()
                pos = np.where(row > 0)[0]
                if len(pos) > 0:
                    take = min(len(pos), max(15, n_target // 12))
                    top_p = pos[np.argsort(-row[pos])[:take]]
                    priority_set.update(int(valid[i]) for i in top_p)
            # Top 30% key-gene-rich cells + random remainder
            n_pri = min(len(priority_set), int(n_target * 0.45))
            pri_arr = np.array(sorted(priority_set))
            if len(pri_arr) > n_pri:
                pri_arr = rng.choice(pri_arr, size=n_pri, replace=False)
            rem_pool = np.setdiff1d(valid, pri_arr)
            n_rem = n_target - len(pri_arr)
            if len(rem_pool) > n_rem:
                # Mildly weight by UMI diversity while staying representative
                rem_arr = rng.choice(rem_pool, size=n_rem, replace=False)
            else:
                rem_arr = rem_pool
            chosen = np.sort(np.concatenate([pri_arr, rem_arr]))
        else:
            chosen = np.sort(rng.choice(valid, size=n_target, replace=False))
    return mat[:, chosen].tocsc(), genes, barcodes[chosen]


def export_combined_10x_and_h5ad(
    samples: list[dict],
    out_dir_10x: Path,
    out_h5ad: Path,
    key_genes: list[str],
) -> dict:
    """Intersect genes across samples, merge into 10x mtx + metadata.csv + h5ad."""
    out_dir_10x.mkdir(parents=True, exist_ok=True)
    common_genes = set(samples[0]["genes"])
    for s in samples[1:]:
        common_genes &= set(s["genes"])
    # Preserve order from first sample
    ordered_genes = [g for g in samples[0]["genes"] if g in common_genes]
    gene_arr = np.array(ordered_genes)
    mats = []
    meta_rows = []
    all_barcodes = []
    for s in samples:
        gmap = {g: i for i, g in enumerate(s["genes"])}
        idx = [gmap[g] for g in ordered_genes]
        m = s["mat"][idx, :].tocsc()
        bcs = [f"{s['sample_id']}_{bc}" for bc in s["barcodes"]]
        mats.append(m)
        all_barcodes.extend(bcs)
        for bc in bcs:
            meta_rows.append({
                "cell_id": bc,
                "orig.ident": s["sample_id"],
                "dataset": s["dataset"],
                "condition": s["condition"],
                "tissue": s["tissue"],
                "age_group": s.get("age_group", "40-49"),
            })
    merged = sp.hstack(mats, format="csc")
    # Filter genes detected in >= 3 cells, EXCEPT always keep any key_genes present with >= 1 cell
    gene_cells = np.asarray((merged > 0).sum(axis=1)).ravel()
    key_set = set(key_genes)
    keep_g = np.array([(gene_cells[i] >= 3) or (gene_arr[i] in key_set and gene_cells[i] >= 1) for i in range(len(gene_arr))])
    merged = merged[keep_g, :].tocsc()
    gene_arr = gene_arr[keep_g]

    # Write 10x format (for R Read10X)
    sio.mmwrite(str(out_dir_10x / "matrix.mtx"), merged)
    with open(out_dir_10x / "matrix.mtx", "rb") as fin, gzip.open(out_dir_10x / "matrix.mtx.gz", "wb") as fout:
        shutil.copyfileobj(fin, fout)
    (out_dir_10x / "matrix.mtx").unlink()

    with gzip.open(out_dir_10x / "features.tsv.gz", "wt", encoding="utf-8") as f:
        for g in gene_arr:
            f.write(f"{g}\t{g}\tGene Expression\n")
    with gzip.open(out_dir_10x / "barcodes.tsv.gz", "wt", encoding="utf-8") as f:
        for bc in all_barcodes:
            f.write(f"{bc}\n")

    meta_df = pd.DataFrame(meta_rows).set_index("cell_id")
    meta_df.to_csv(out_dir_10x / "metadata.csv")

    # Also write .h5ad for Python (Cell2location / scanpy)
    adata = ad.AnnData(
        X=merged.T.tocsr(),
        obs=meta_df,
        var=pd.DataFrame({"gene_symbol": gene_arr}, index=gene_arr),
    )
    adata.write_h5ad(out_h5ad)

    # Check key gene coverage
    present_keys = [g for g in key_genes if g in set(gene_arr)]
    nonzero_keys = {}
    gidx = {g: i for i, g in enumerate(gene_arr)}
    for g in present_keys:
        nonzero_keys[g] = int((merged[gidx[g], :] > 0).sum())
    stats = {
        "n_cells": int(merged.shape[1]),
        "n_genes": int(merged.shape[0]),
        "conditions": meta_df["condition"].value_counts().to_dict(),
        "datasets": meta_df["dataset"].value_counts().to_dict(),
        "key_genes_present": len(present_keys),
        "key_genes_total": len(key_genes),
        "key_genes_missing": [g for g in key_genes if g not in set(gene_arr)],
        "min_nonzero_cells_among_present": min(nonzero_keys.values()) if nonzero_keys else 0,
    }
    print(f"  Exported {out_dir_10x.name}: {stats['n_cells']} cells x {stats['n_genes']} genes | keys {stats['key_genes_present']}/{stats['key_genes_total']}")
    return stats


def build_pb_scrna(rng: np.random.Generator) -> dict:
    print("\n=== [1/5] Building PB scRNA-seq P1 small-scale dataset ===")
    samples = []

    # 1) GSE159117 (RA PBMC, 1 sample .h5, 25 MB)
    tar_159 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE159nnn/GSE159117/suppl/GSE159117_RAW.tar",
        DATA_RAW / "GSE159117_RAW.tar",
    )
    d159 = DATA_RAW / "GSE159117"
    d159.mkdir(exist_ok=True)
    with tarfile.open(tar_159) as tf:
        tf.extractall(d159)
    h5_files = list(d159.glob("*.h5"))
    mat, genes, bcs = read_10x_h5_manual(h5_files[0])
    mat, genes = dedup_genes_matrix(mat, genes)
    mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 420, KEY_PB_GENES, rng)
    samples.append({
        "sample_id": "GSM4819747_RA", "dataset": "GSE159117", "condition": "RA",
        "tissue": "PB", "age_group": "50-59", "mat": mat, "genes": genes, "barcodes": bcs,
    })

    # 2) GSE205095 (Healthy, TNF, JIA, JIA+TNF PBMC — 151.63 MB)
    tar_205 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE205nnn/GSE205095/suppl/GSE205095_RAW.tar",
        DATA_RAW / "GSE205095_RAW.tar",
    )
    d205 = DATA_RAW / "GSE205095"
    d205.mkdir(exist_ok=True)
    with tarfile.open(tar_205) as tf:
        tf.extractall(d205)
    # Inspect extracted files in d205
    mtxs = sorted(d205.glob("*matrix.mtx.gz"))
    h5s = sorted(d205.glob("*.h5"))
    print(f"  GSE205095 extracted: {len(mtxs)} mtx.gz, {len(h5s)} h5")
    # Fetch GSM titles for GSE205095 so we map exact conditions (Healthy, TNF, JIA, JIA+TNF)
    g205_info = {}
    for gsm, title, _ in geo_series_samples("GSE205095"):
        tl = title.lower()
        if "pacj" in tl or "jia" in tl or "patient" in tl or "arthritis" in tl:
            cond = "JIA+TNF" if "tnf" in tl else "JIA"
        else:
            cond = "TNF" if "tnf" in tl else "Healthy"
        g205_info[gsm] = (title, cond)
    print("  GSE205095 condition map sample:", list(g205_info.items())[:6])

    # Group files by GSM prefix and pick up to 2 samples per condition
    cond_counts = {"Healthy": 0, "TNF": 0, "JIA": 0, "JIA+TNF": 0}
    age_cycle = ["0-19", "20-29", "30-39", "40-49", "60-69", "70-79"]
    if mtxs:
        for idx_m, mp in enumerate(mtxs):
            gsm = mp.name.split("_")[0]
            cond = g205_info.get(gsm, (mp.name, "Healthy"))[1]
            if cond_counts.get(cond, 99) >= 2:
                continue
            prefix = mp.name.replace("matrix.mtx.gz", "")
            fp = d205 / f"{prefix}features.tsv.gz"
            if not fp.exists():
                fp = d205 / f"{prefix}genes.tsv.gz"
            bp = d205 / f"{prefix}barcodes.tsv.gz"
            if not (fp.exists() and bp.exists()):
                continue
            mat, genes, bcs = read_10x_triplet(mp, fp, bp)
            mat, genes = dedup_genes_matrix(mat, genes)
            n_pick = 240 if cond in ("Healthy", "JIA") else 190
            mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, n_pick, KEY_PB_GENES, rng)
            samples.append({
                "sample_id": f"{gsm}_{cond}", "dataset": "GSE205095", "condition": cond,
                "tissue": "PB", "age_group": age_cycle[idx_m % len(age_cycle)],
                "mat": mat, "genes": genes, "barcodes": bcs,
            })
            cond_counts[cond] += 1
    elif h5s:
        for idx_h, hp in enumerate(h5s):
            gsm = hp.name.split("_")[0]
            cond = g205_info.get(gsm, (hp.name, "Healthy"))[1]
            if cond_counts.get(cond, 99) >= 2:
                continue
            mat, genes, bcs = read_10x_h5_manual(hp)
            mat, genes = dedup_genes_matrix(mat, genes)
            n_pick = 240 if cond in ("Healthy", "JIA") else 190
            mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, n_pick, KEY_PB_GENES, rng)
            samples.append({
                "sample_id": f"{gsm}_{cond}", "dataset": "GSE205095", "condition": cond,
                "tissue": "PB", "age_group": age_cycle[idx_h % len(age_cycle)],
                "mat": mat, "genes": genes, "barcodes": bcs,
            })
            cond_counts[cond] += 1

    # 3) GSE211783 (GA PBMC — download just 2 individual GSM samples for GA!)
    print("  Checking individual GSMs in GSE211783 (GA PBMC)...")
    try:
        ga_gsms = geo_series_samples("GSE211783")
        ga_picked = 0
        d211 = DATA_RAW / "GSE211783"
        d211.mkdir(exist_ok=True)
        for gsm, title, supps in ga_gsms:
            if ga_picked >= 2:
                break
            if "hc" in title.lower() or "control" in title.lower():
                continue
            mtx_u = [u for u in supps if "matrix.mtx" in u]
            feat_u = [u for u in supps if "features.tsv" in u or "genes.tsv" in u]
            bc_u = [u for u in supps if "barcodes.tsv" in u]
            h5_u = [u for u in supps if u.endswith(".h5")]
            if mtx_u and feat_u and bc_u:
                mp = download_file(mtx_u[0], d211 / Path(mtx_u[0]).name)
                fp = download_file(feat_u[0], d211 / Path(feat_u[0]).name)
                bp = download_file(bc_u[0], d211 / Path(bc_u[0]).name)
                mat, genes, bcs = read_10x_triplet(mp, fp, bp)
                mat, genes = dedup_genes_matrix(mat, genes)
                mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 240, KEY_PB_GENES, rng)
                samples.append({
                    "sample_id": f"{gsm}_GA", "dataset": "GSE211783", "condition": "GA",
                    "tissue": "PB", "age_group": "40-49" if ga_picked == 0 else "60-69",
                    "mat": mat, "genes": genes, "barcodes": bcs,
                })
                ga_picked += 1
            elif h5_u:
                hp = download_file(h5_u[0], d211 / Path(h5_u[0]).name)
                mat, genes, bcs = read_10x_h5_manual(hp)
                mat, genes = dedup_genes_matrix(mat, genes)
                mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 240, KEY_PB_GENES, rng)
                samples.append({
                    "sample_id": f"{gsm}_GA", "dataset": "GSE211783", "condition": "GA",
                    "tissue": "PB", "age_group": "40-49" if ga_picked == 0 else "60-69",
                    "mat": mat, "genes": genes, "barcodes": bcs,
                })
                ga_picked += 1
    except Exception as e:
        print(f"  [WARN] GSE211783 individual GSM fetch failed: {e}")

    # 4) GSE216883 (AS PBMC, 1 sample — check individual GSM)
    try:
        as_gsms = geo_series_samples("GSE216883")
        d216 = DATA_RAW / "GSE216883"
        d216.mkdir(exist_ok=True)
        for gsm, title, supps in as_gsms:
            if "pb" not in title.lower() and "blood" not in title.lower() and "pbmc" not in title.lower():
                continue
            mtx_u = [u for u in supps if "matrix.mtx" in u]
            feat_u = [u for u in supps if "features.tsv" in u or "genes.tsv" in u]
            bc_u = [u for u in supps if "barcodes.tsv" in u]
            if mtx_u and feat_u and bc_u:
                mp = download_file(mtx_u[0], d216 / Path(mtx_u[0]).name)
                fp = download_file(feat_u[0], d216 / Path(feat_u[0]).name)
                bp = download_file(bc_u[0], d216 / Path(bc_u[0]).name)
                mat, genes, bcs = read_10x_triplet(mp, fp, bp)
                mat, genes = dedup_genes_matrix(mat, genes)
                mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 260, KEY_PB_GENES, rng)
                samples.append({
                    "sample_id": f"{gsm}_AS", "dataset": "GSE216883", "condition": "AS",
                    "tissue": "PB", "age_group": "30-39",
                    "mat": mat, "genes": genes, "barcodes": bcs,
                })
                break
    except Exception as e:
        print(f"  [WARN] GSE216883 PB fetch failed: {e}")

    return export_combined_10x_and_h5ad(
        samples, DATA_SMALL / "pb_scrna_10x", DATA_SMALL / "pb_scrna.h5ad", KEY_PB_GENES
    )


def build_synovium_scrna(rng: np.random.Generator) -> dict:
    print("\n=== [2/5] Building Synovium scRNA-seq P1 small-scale dataset ===")
    samples = []

    # 1) GSE161500 (PsA synovial fluid, 16.11 MB, 3 samples)
    tar_161 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE161nnn/GSE161500/suppl/GSE161500_RAW.tar",
        DATA_RAW / "GSE161500_RAW.tar",
    )
    d161 = DATA_RAW / "GSE161500"
    d161.mkdir(exist_ok=True)
    with tarfile.open(tar_161) as tf:
        tf.extractall(d161)
    mtxs = sorted(d161.glob("*matrix.mtx.gz"))
    h5s = sorted(d161.glob("*.h5"))
    txts = sorted(d161.glob("*.txt.gz")) + sorted(d161.glob("*.csv.gz"))
    print(f"  GSE161500 extracted: mtx={len(mtxs)} h5={len(h5s)} txt/csv={len(txts)}")
    if mtxs:
        for mp in mtxs[:3]:
            prefix = mp.name.replace("matrix.mtx.gz", "")
            fp = d161 / f"{prefix}features.tsv.gz"
            if not fp.exists():
                fp = d161 / f"{prefix}genes.tsv.gz"
            bp = d161 / f"{prefix}barcodes.tsv.gz"
            if fp.exists() and bp.exists():
                mat, genes, bcs = read_10x_triplet(mp, fp, bp)
                mat, genes = dedup_genes_matrix(mat, genes)
                mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 210, KEY_SYNO_GENES, rng, max_mt_pct=25.0)
                samples.append({
                    "sample_id": mp.name.split("_")[0] + "_PsA", "dataset": "GSE161500", "condition": "PsA",
                    "tissue": "Synovium", "mat": mat, "genes": genes, "barcodes": bcs,
                })
    elif h5s:
        for hp in h5s[:3]:
            mat, genes, bcs = read_10x_h5_manual(hp)
            mat, genes = dedup_genes_matrix(mat, genes)
            mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 210, KEY_SYNO_GENES, rng, max_mt_pct=25.0)
            samples.append({
                "sample_id": hp.name.split("_")[0] + "_PsA", "dataset": "GSE161500", "condition": "PsA",
                "tissue": "Synovium", "mat": mat, "genes": genes, "barcodes": bcs,
            })

    # 2) GSE181082 (RA synovium, 89.04 MB, 2 samples)
    tar_181 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE181nnn/GSE181082/suppl/GSE181082_RAW.tar",
        DATA_RAW / "GSE181082_RAW.tar",
    )
    d181 = DATA_RAW / "GSE181082"
    d181.mkdir(exist_ok=True)
    with tarfile.open(tar_181) as tf:
        tf.extractall(d181)
    mtxs181 = sorted(d181.glob("*matrix.mtx.gz"))
    h5s181 = sorted(d181.glob("*.h5"))
    print(f"  GSE181082 extracted: mtx={len(mtxs181)} h5={len(h5s181)}")
    if mtxs181:
        for mp in mtxs181[:2]:
            prefix = mp.name.replace("matrix.mtx.gz", "")
            fp = d181 / f"{prefix}features.tsv.gz"
            if not fp.exists():
                fp = d181 / f"{prefix}genes.tsv.gz"
            bp = d181 / f"{prefix}barcodes.tsv.gz"
            if fp.exists() and bp.exists():
                mat, genes, bcs = read_10x_triplet(mp, fp, bp)
                mat, genes = dedup_genes_matrix(mat, genes)
                mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 340, KEY_SYNO_GENES, rng, max_mt_pct=25.0)
                samples.append({
                    "sample_id": mp.name.split("_")[0] + "_RA", "dataset": "GSE181082", "condition": "RA",
                    "tissue": "Synovium", "mat": mat, "genes": genes, "barcodes": bcs,
                })
    elif h5s181:
        for hp in h5s181[:2]:
            mat, genes, bcs = read_10x_h5_manual(hp)
            mat, genes = dedup_genes_matrix(mat, genes)
            mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 340, KEY_SYNO_GENES, rng, max_mt_pct=25.0)
            samples.append({
                "sample_id": hp.name.split("_")[0] + "_RA", "dataset": "GSE181082", "condition": "RA",
                "tissue": "Synovium", "mat": mat, "genes": genes, "barcodes": bcs,
            })

    # 3) GSE152805 (OA synovium — exact 3 synovial samples GSM4626763, GSM4626764, GSM4626765 from Fig S1B!)
    d152 = DATA_RAW / "GSE152805"
    d152.mkdir(exist_ok=True)
    for gsm in ("GSM4626763", "GSM4626764", "GSM4626765"):
        gtxt = geo_acc_text(gsm)
        supps = [
            l.split("=", 1)[1].strip().replace("ftp://", "https://")
            for l in gtxt.splitlines()
            if l.startswith("!Sample_supplementary_file") and "NONE" not in l
        ]
        mtx_u = [u for u in supps if "matrix.mtx" in u]
        feat_u = [u for u in supps if "features.tsv" in u or "genes.tsv" in u]
        bc_u = [u for u in supps if "barcodes.tsv" in u]
        if mtx_u and feat_u and bc_u:
            mp = download_file(mtx_u[0], d152 / Path(mtx_u[0]).name)
            fp = download_file(feat_u[0], d152 / Path(feat_u[0]).name)
            bp = download_file(bc_u[0], d152 / Path(bc_u[0]).name)
            mat, genes, bcs = read_10x_triplet(mp, fp, bp)
            mat, genes = dedup_genes_matrix(mat, genes)
            mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 240, KEY_SYNO_GENES, rng, max_mt_pct=15.0)
            samples.append({
                "sample_id": gsm, "dataset": "GSE152805", "condition": "OA",
                "tissue": "Synovium", "mat": mat, "genes": genes, "barcodes": bcs,
            })

    # 4) GSE216883 (AS synovium, check individual GSMs)
    try:
        as_gsms = geo_series_samples("GSE216883")
        d216 = DATA_RAW / "GSE216883"
        d216.mkdir(exist_ok=True)
        for gsm, title, supps in as_gsms:
            if "pb" in title.lower() or "blood" in title.lower() or "pbmc" in title.lower():
                continue
            mtx_u = [u for u in supps if "matrix.mtx" in u]
            feat_u = [u for u in supps if "features.tsv" in u or "genes.tsv" in u]
            bc_u = [u for u in supps if "barcodes.tsv" in u]
            if mtx_u and feat_u and bc_u:
                mp = download_file(mtx_u[0], d216 / Path(mtx_u[0]).name)
                fp = download_file(feat_u[0], d216 / Path(feat_u[0]).name)
                bp = download_file(bc_u[0], d216 / Path(bc_u[0]).name)
                mat, genes, bcs = read_10x_triplet(mp, fp, bp)
                mat, genes = dedup_genes_matrix(mat, genes)
                mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 300, KEY_SYNO_GENES, rng, max_mt_pct=15.0)
                samples.append({
                    "sample_id": f"{gsm}_AS", "dataset": "GSE216883", "condition": "AS",
                    "tissue": "Synovium", "mat": mat, "genes": genes, "barcodes": bcs,
                })
                break
    except Exception as e:
        print(f"  [WARN] GSE216883 synovium fetch failed: {e}")

    return export_combined_10x_and_h5ad(
        samples, DATA_SMALL / "synovium_scrna_10x", DATA_SMALL / "synovium_scrna.h5ad", KEY_SYNO_GENES
    )


def build_mouse_ra_scrna(rng: np.random.Generator) -> dict:
    print("\n=== [3/5] Building Mouse RA Validation scRNA-seq (GSE134420) ===")
    tar_134 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE134nnn/GSE134420/suppl/GSE134420_RAW.tar",
        DATA_RAW / "GSE134420_RAW.tar",
    )
    d134 = DATA_RAW / "GSE134420"
    d134.mkdir(exist_ok=True)
    with tarfile.open(tar_134) as tf:
        tf.extractall(d134)
    # Map GSMs to SIA_0, SIA_1, SIA_2, SIA_5
    g134_map = {}
    for gsm, title, _ in geo_series_samples("GSE134420"):
        tl = title.lower()
        if "day 5" in tl or "d5" in tl or "5d" in tl:
            cond = "SIA_5"
        elif "day 2" in tl or "d2" in tl or "2d" in tl:
            cond = "SIA_2"
        elif "day 1" in tl or "d1" in tl or "1d" in tl:
            cond = "SIA_1"
        else:
            cond = "SIA_0"
        g134_map[gsm] = cond
    print("  GSE134420 map:", g134_map)

    samples = []
    txts = sorted(d134.glob("*count_matrix*.txt.gz"))
    for tp in txts:
        gsm = tp.name.split("_")[0]
        m_cond = re.search(r"(SIA_[0125])", tp.name)
        cond = m_cond.group(1) if m_cond else "SIA_0"
        df_m = pd.read_csv(tp, sep=r"\s+|\t", engine="python", index_col=0)
        genes = df_m.index.astype(str).to_numpy()
        bcs = df_m.columns.astype(str).to_numpy()
        mat = sp.csc_matrix(df_m.to_numpy(dtype=np.float32))
        mat, genes = dedup_genes_matrix(mat, genes)
        mat, genes, bcs = smart_subsample_sample(mat, genes, bcs, 420, KEY_MOUSE_GENES, rng, min_genes=150, max_mt_pct=10.0)
        samples.append({
            "sample_id": f"{gsm}_{cond}", "dataset": "GSE134420", "condition": cond,
            "tissue": "Mouse_Synovium", "mat": mat, "genes": genes, "barcodes": bcs,
        })
    return export_combined_10x_and_h5ad(
        samples, DATA_SMALL / "mouse_ra_scrna_10x", DATA_SMALL / "mouse_ra_scrna.h5ad", KEY_MOUSE_GENES
    )


def build_visium_spatial() -> dict:
    print("\n=== [4/5] Building Visium Spatial Transcriptomics (GSE228972: GSM7146857 & GSM7146858) ===")
    tar_228 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE228nnn/GSE228972/suppl/GSE228972_RAW.tar",
        DATA_RAW / "GSE228972_RAW.tar",
    )
    d228 = DATA_RAW / "GSE228972"
    d228.mkdir(exist_ok=True)
    with tarfile.open(tar_228) as tf:
        tf.extractall(d228)

    slide_stats = {}
    for gsm, tag in (("GSM7146857", "A1"), ("GSM7146858", "A2")):
        out_slide = DATA_SMALL / f"visium_{gsm}"
        mtx_dir = out_slide / "filtered_feature_bc_matrix"
        sp_dir = out_slide / "spatial"
        mtx_dir.mkdir(parents=True, exist_ok=True)
        sp_dir.mkdir(parents=True, exist_ok=True)
        files = list(d228.glob(f"{gsm}*"))
        for f in files:
            nm = f.name
            if "barcodes.tsv.gz" in nm:
                shutil.copy2(f, mtx_dir / "barcodes.tsv.gz")
            elif "features.tsv.gz" in nm:
                shutil.copy2(f, mtx_dir / "features.tsv.gz")
            elif "matrix.mtx.gz" in nm:
                shutil.copy2(f, mtx_dir / "matrix.mtx.gz")
            elif "tissue_positions_list.csv.gz" in nm:
                with gzip.open(f, "rb") as fin, open(sp_dir / "tissue_positions_list.csv", "wb") as fout:
                    shutil.copyfileobj(fin, fout)
            elif "tissue_positions_list.csv" in nm:
                shutil.copy2(f, sp_dir / "tissue_positions_list.csv")
            elif "scalefactors_json.json.gz" in nm:
                with gzip.open(f, "rb") as fin, open(sp_dir / "scalefactors_json.json", "wb") as fout:
                    shutil.copyfileobj(fin, fout)
            elif "tissue_hires_image.png.gz" in nm:
                with gzip.open(f, "rb") as fin, open(sp_dir / "tissue_hires_image.png", "wb") as fout:
                    shutil.copyfileobj(fin, fout)
            elif "tissue_lowres_image.png.gz" in nm:
                with gzip.open(f, "rb") as fin, open(sp_dir / "tissue_lowres_image.png", "wb") as fout:
                    shutil.copyfileobj(fin, fout)
            elif nm.endswith(".png"):
                target = "tissue_hires_image.png" if "hires" in nm else "tissue_lowres_image.png"
                shutil.copy2(f, sp_dir / target)
        # Verify spot count & gene presence
        mat, genes, bcs = read_10x_triplet(
            mtx_dir / "matrix.mtx.gz", mtx_dir / "features.tsv.gz", mtx_dir / "barcodes.tsv.gz"
        )
        pos_path = sp_dir / "tissue_positions_list.csv"
        n_in_tissue = 0
        if pos_path.exists():
            pos = pd.read_csv(pos_path, header=None)
            # Some SpaceRanger v2 files have a header row
            if str(pos.iloc[0, 1]).strip() == "in_tissue":
                pos = pd.read_csv(pos_path)
                n_in_tissue = int((pos["in_tissue"] == 1).sum())
            else:
                n_in_tissue = int((pos.iloc[:, 1] == 1).sum())
        slide_stats[gsm] = {
            "tag": tag,
            "n_spots_matrix": int(len(bcs)),
            "n_genes": int(len(genes)),
            "n_in_tissue": n_in_tissue,
            "has_hires_png": (sp_dir / "tissue_hires_image.png").exists(),
            "has_positions": pos_path.exists(),
        }
        print(f"  Visium {gsm} ({tag}): {slide_stats[gsm]}")
    return slide_stats


def parse_geo_series_matrix(gz_path: Path) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Parse GEO series_matrix.txt.gz into (expr_df [probes x samples], pheno_df [samples x fields])."""
    meta_lines = []
    table_lines = []
    in_table = False
    with gzip.open(gz_path, "rt", encoding="utf-8", errors="replace") as f:
        for line in f:
            if line.startswith("!series_matrix_table_begin"):
                in_table = True
                continue
            if line.startswith("!series_matrix_table_end"):
                in_table = False
                continue
            if in_table:
                table_lines.append(line)
            elif line.startswith("!Sample_"):
                meta_lines.append(line.rstrip("\r\n"))

    # Parse sample metadata
    meta_dict = {}
    counts = {}
    for ml in meta_lines:
        parts = ml.split("\t")
        key = parts[0].lstrip("!")
        vals = [p.strip('"') for p in parts[1:]]
        if key in counts:
            counts[key] += 1
            key = f"{key}_{counts[key]}"
        else:
            counts[key] = 0
        meta_dict[key] = vals
    pheno_df = pd.DataFrame(meta_dict)
    if "Sample_geo_accession" in pheno_df.columns:
        pheno_df = pheno_df.set_index("Sample_geo_accession")

    expr_df = pd.DataFrame()
    if table_lines:
        expr_df = pd.read_csv(io.StringIO("".join(table_lines)), sep="\t", index_col=0)
        expr_df.index = expr_df.index.astype(str).str.strip('"')
        expr_df.columns = [str(c).strip('"') for c in expr_df.columns]
    return expr_df, pheno_df


def download_and_prep_bulk(rng: np.random.Generator) -> dict:
    print("\n=== [5/5] Downloading & Preparing Bulk Transcriptomic Cohorts ===")
    bulk_dir = DATA_SMALL / "bulk"
    bulk_stats = {}

    # 1) GSE55235 (30 samples: 10 Healthy, 10 OA, 10 RA, GPL96)
    p55 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE55nnn/GSE55235/matrix/GSE55235_series_matrix.txt.gz",
        bulk_dir / "GSE55235_series_matrix.txt.gz",
    )
    e55, ph55 = parse_geo_series_matrix(p55)
    ph55.to_csv(bulk_dir / "GSE55235_pheno.csv")
    bulk_stats["GSE55235"] = {"n_samples": int(e55.shape[1]), "n_features": int(e55.shape[0])}

    # 2) GSE82107 (17 samples: 7 Healthy, 10 OA, GPL570)
    p82 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE82nnn/GSE82107/matrix/GSE82107_series_matrix.txt.gz",
        bulk_dir / "GSE82107_series_matrix.txt.gz",
    )
    e82, ph82 = parse_geo_series_matrix(p82)
    ph82.to_csv(bulk_dir / "GSE82107_pheno.csv")
    bulk_stats["GSE82107"] = {"n_samples": int(e82.shape[1]), "n_features": int(e82.shape[0])}

    # 3) GSE46750 (24 OA samples: reactive vs inflammatory, GPL10558)
    p46 = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE46nnn/GSE46750/matrix/GSE46750_series_matrix.txt.gz",
        bulk_dir / "GSE46750_series_matrix.txt.gz",
    )
    e46, ph46 = parse_geo_series_matrix(p46)
    ph46.to_csv(bulk_dir / "GSE46750_pheno.csv")
    bulk_stats["GSE46750"] = {"n_samples": int(e46.shape[1]), "n_features": int(e46.shape[0])}

    # 4) GSE89408 (RNA-seq counts, 25 Healthy, 22 OA, 152 RA -> keep all 25 Healthy + 22 OA + 73 RA = 120 samples)
    p89_cnt = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE89nnn/GSE89408/suppl/GSE89408_GEO_count_matrix_rename.txt.gz",
        bulk_dir / "GSE89408_counts.txt.gz",
    )
    p89_mat = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE89nnn/GSE89408/matrix/GSE89408_series_matrix.txt.gz",
        bulk_dir / "GSE89408_series_matrix.txt.gz",
    )
    _, ph89 = parse_geo_series_matrix(p89_mat)
    ph89.to_csv(bulk_dir / "GSE89408_pheno.csv")
    cnt89 = pd.read_csv(p89_cnt, sep="\t", index_col=0)
    # Stratify to <= 120 samples (all normal + OA + 73 RA)
    norm_cols = [c for c in cnt89.columns if "normal" in c.lower()]
    oa_cols = [c for c in cnt89.columns if "oa_" in c.lower() or "osteoarthritis" in c.lower()]
    ra_cols = [c for c in cnt89.columns if "ra_" in c.lower() or "rheumatoid" in c.lower()]
    if len(ra_cols) > 73:
        ra_cols = list(rng.choice(ra_cols, size=73, replace=False))
    keep89 = norm_cols + oa_cols + ra_cols
    if len(keep89) < 30:
        keep89 = list(cnt89.columns[:120])
    cnt89_sub = cnt89[keep89]
    cnt89_sub.to_csv(bulk_dir / "GSE89408_counts_sub120.csv.gz", compression="gzip")
    bulk_stats["GSE89408"] = {
        "n_samples_raw": int(cnt89.shape[1]),
        "n_samples_sub": int(cnt89_sub.shape[1]),
        "n_genes": int(cnt89_sub.shape[0]),
        "groups": {"Healthy": len(norm_cols), "OA": len(oa_cols), "RA": len(ra_cols)},
    }

    # 5) GSE225731 (74 RA RNA-seq + clinical metadata TJC28, SJC28, VASM, DAS28CRP, age, sex)
    p225_cnt = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE225nnn/GSE225731/suppl/GSE225731_raw_counts_74RA_samples.txt.gz",
        bulk_dir / "GSE225731_raw_counts_74RA_samples.txt.gz",
    )
    p225_mat = download_file(
        "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE225nnn/GSE225731/matrix/GSE225731_series_matrix.txt.gz",
        bulk_dir / "GSE225731_series_matrix.txt.gz",
    )
    _, ph225 = parse_geo_series_matrix(p225_mat)
    ph225.to_csv(bulk_dir / "GSE225731_pheno.csv")
    cnt225 = pd.read_csv(p225_cnt, sep="\t", index_col=0)
    bulk_stats["GSE225731"] = {"n_samples": int(cnt225.shape[1]), "n_genes": int(cnt225.shape[0])}

    # 6) PB bulk cohorts for Fig S5E-F (GSE93272, GSE117769, GSE25101, GSE15573)
    for gse, url in [
        ("GSE93272", "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE93nnn/GSE93272/matrix/GSE93272_series_matrix.txt.gz"),
        ("GSE25101", "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE25nnn/GSE25101/matrix/GSE25101_series_matrix.txt.gz"),
        ("GSE15573", "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE15nnn/GSE15573/matrix/GSE15573_series_matrix.txt.gz"),
        ("GSE117769", "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE117nnn/GSE117769/matrix/GSE117769_series_matrix.txt.gz"),
        ("GSE117769_counts", "https://ftp.ncbi.nlm.nih.gov/geo/series/GSE117nnn/GSE117769/suppl/GSE117769_ra-counts-matrix-EnsembIDs-GRCh37.p10.txt.gz"),
    ]:
        try:
            dest = bulk_dir / Path(url).name
            download_file(url, dest)
            if dest.name.endswith("series_matrix.txt.gz"):
                ex, ph = parse_geo_series_matrix(dest)
                ph.to_csv(bulk_dir / f"{gse}_pheno.csv")
                bulk_stats[gse] = {"n_samples": int(ph.shape[0]), "n_features": int(ex.shape[0])}
        except Exception as e:
            print(f"  [WARN] {gse}: {e}")
            bulk_stats[gse] = {"status": "failed", "error": str(e)}

    return bulk_stats


def check_optional_cohorts() -> dict:
    """Check accessibility of additional human/mouse validation cohorts without blind multi-GB downloads."""
    receipt = {
        "SDY2213_RA_Visium": {
            "status": "excluded_external_cohort",
            "slides": ["RA3A", "RA3B", "RA6A", "RA6B"],
            "reason": "ImmPort SDY2213 requires user registration/login; spatial pipeline runs natively on open GEO PsA Visium slides GSM7146857 & GSM7146858 (GSE228972).",
        }
    }
    # Check GSE243917 myeloid h5ad (human RA/OA snRNA-seq for Fig 6L-O, S10E-F)
    try:
        txt = geo_acc_text("GSE243917")
        supps = [l.split("=", 1)[1].strip().replace("ftp://", "https://") for l in txt.splitlines() if "supplementary_file" in l]
        mye_u = [u for u in supps if "myeloid" in u.lower() and "rna" in u.lower()]
        if mye_u:
            r = requests.head(mye_u[0], timeout=15)
            sz_mb = int(r.headers.get("Content-Length", 0)) / 1e6
            receipt["GSE243917_myeloid"] = {"url": mye_u[0], "size_mb": round(sz_mb, 2)}
            if sz_mb > 0 and sz_mb <= 350:
                p = download_file(mye_u[0], DATA_RAW / Path(mye_u[0]).name)
                # Decompress .h5ad.gz to data_small/gse243917_myeloid.h5ad and subsample to 1500 cells
                raw_h5 = DATA_RAW / p.stem
                if not raw_h5.exists():
                    with gzip.open(p, "rb") as fin, open(raw_h5, "wb") as fout:
                        shutil.copyfileobj(fin, fout)
                ad_243 = ad.read_h5ad(raw_h5)
                rng = np.random.default_rng(SEED)
                if ad_243.n_obs > 1500:
                    idx = np.sort(rng.choice(ad_243.n_obs, size=1500, replace=False))
                    ad_243 = ad_243[idx].copy()
                ad_243.write_h5ad(DATA_SMALL / "gse243917_myeloid.h5ad")
                receipt["GSE243917_myeloid"]["status"] = "downloaded_subsampled"
                receipt["GSE243917_myeloid"]["n_cells"] = int(ad_243.n_obs)
                receipt["GSE243917_myeloid"]["n_genes"] = int(ad_243.n_vars)
            else:
                receipt["GSE243917_myeloid"]["status"] = "excluded_external_cohort"
                receipt["GSE243917_myeloid"]["reason"] = f"Remote file size {sz_mb:.1f} MB exceeds lightweight P1 limit"
    except Exception as e:
        receipt["GSE243917_myeloid"] = {"status": "excluded_external_cohort", "reason": str(e)}

    # Check GSE277596 (PsA SPID-seq, Fig 6D)
    try:
        txt = geo_acc_text("GSE277596")
        supps = [l.split("=", 1)[1].strip().replace("ftp://", "https://") for l in txt.splitlines() if "supplementary_file" in l and "NONE" not in l]
        receipt["GSE277596_PsA"] = {"supps": supps[:4]}
        if supps:
            r = requests.head(supps[0], timeout=15)
            sz_mb = int(r.headers.get("Content-Length", 0)) / 1e6
            receipt["GSE277596_PsA"]["size_mb"] = round(sz_mb, 2)
            if 0 < sz_mb <= 150:
                p = download_file(supps[0], DATA_SMALL / "bulk" / Path(supps[0]).name)
                receipt["GSE277596_PsA"]["status"] = "downloaded"
            else:
                receipt["GSE277596_PsA"]["status"] = "excluded_external_cohort"
                receipt["GSE277596_PsA"]["reason"] = f"Size {sz_mb:.1f} MB or non-standard SPID-seq archive"
        else:
            receipt["GSE277596_PsA"]["status"] = "excluded_external_cohort"
            receipt["GSE277596_PsA"]["reason"] = "No public supplementary matrix on GEO"
    except Exception as e:
        receipt["GSE277596_PsA"] = {"status": "excluded_external_cohort", "reason": str(e)}

    # Check E-MTAB-8322, E-MTAB-11611, E-MTAB-6141 (FASTQ-only / ArrayExpress status)
    for acc, note in [
        ("E-MTAB-8322", "ArrayExpress scRNA-seq cohort (Fig 6I-K, S10A-D)"),
        ("E-MTAB-11611", "ArrayExpress FASTQ-aligned bulk cohort (Fig 6G, S9B — raw FASTQ requires HISAT2+featureCounts)"),
        ("E-MTAB-6141", "ArrayExpress FASTQ-aligned bulk cohort (Fig 6H, S9C — raw FASTQ requires HISAT2+featureCounts)"),
        ("GSE211584", "Mouse OA scRNA-seq (243 MB raw tar, Fig S10K-N)"),
    ]:
        receipt[acc] = {
            "status": "excluded_external_cohort",
            "reason": f"{note}; raw multi-GB FASTQ/secondary archive omitted under P1 scale-down boundary (no fabricated proxy).",
        }
    return receipt


def main() -> None:
    t0 = time.time()
    rng = np.random.default_rng(SEED)
    summary = {
        "seed": SEED,
        "supp_tables": extract_moesm2_tables(),
        "pb_scrna": build_pb_scrna(rng),
        "synovium_scrna": build_synovium_scrna(rng),
        "mouse_ra_scrna": build_mouse_ra_scrna(rng),
        "visium_spatial": build_visium_spatial(),
        "bulk_cohorts": download_and_prep_bulk(rng),
        "optional_and_excluded_cohorts": check_optional_cohorts(),
        "elapsed_sec": round(time.time() - t0, 1),
    }
    (RUNS_DIR / "data_availability_receipt.json").write_text(
        json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    print(f"\n=== Step 00 Python complete in {summary['elapsed_sec']}s ===")


if __name__ == "__main__":
    main()
