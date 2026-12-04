#!/usr/bin/env python3
"""
Preprocess GSE243917_myeloid_RNA_processed.h5ad.gz (validation snRNA myeloid cohort, 11 RA + 1 OA)
using scanpy/anndata on big-ram. Exports slimmed metadata + UMAP + key marker expression TSV.gz + summary JSON.
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import gzip
import json
import os
import shutil
import time
from pathlib import Path

import anndata as ad
import numpy as np
import pandas as pd
import scanpy as sc

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))
GZ_PATH = WORK_ROOT / "data" / "GSE243917" / "GSE243917_myeloid_RNA_processed.h5ad.gz"
H5AD_PATH = WORK_ROOT / "tmp" / "unpacked_val" / "GSE243917_myeloid_RNA_processed.h5ad"
OUT_DIR = WORK_ROOT / "transfer_wave1"
OUT_DIR.mkdir(parents=True, exist_ok=True)
H5AD_PATH.parent.mkdir(parents=True, exist_ok=True)


def main():
    if not GZ_PATH.exists():
        print("[WAIT] GSE243917_myeloid_RNA_processed.h5ad.gz not found")
        return
    if not H5AD_PATH.exists():
        with gzip.open(GZ_PATH, "rb") as fin, open(H5AD_PATH, "wb") as fout:
            shutil.copyfileobj(fin, fout)
    adata = ad.read_h5ad(H5AD_PATH)
    key_genes = ["CNBP", "CD68", "CD14", "CD163", "LYZ", "S100A8", "S100A9", "MYC", "ENO1", "PKM", "LDHA", "LDHB", "ANXA1", "FPR3", "CD86"]
    present = [g for g in key_genes if g in adata.var_names]
    df = adata.obs.copy()
    if "X_umap" in adata.obsm:
        df["UMAP_1"] = adata.obsm["X_umap"][:, 0]
        df["UMAP_2"] = adata.obsm["X_umap"][:, 1]
    for g in present:
        x = adata[:, g].X
        arr = x.toarray().ravel() if hasattr(x, "toarray") else np.asarray(x).ravel()
        df[f"expr_{g}"] = np.round(arr.astype(float), 4)
    thin_path = OUT_DIR / "val_gse243917_thin.tsv.gz"
    df.to_csv(thin_path, sep="\t", compression="gzip")

    cnbp_pct = round(100.0 * float((df["expr_CNBP"] > 0).mean()), 2) if "expr_CNBP" in df.columns else None
    obs_summary = {}
    for c in adata.obs.columns:
        if adata.obs[c].nunique(dropna=False) <= 30:
            obs_summary[c] = {str(k): int(v) for k, v in adata.obs[c].value_counts(dropna=False).items()}
    summary = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "dataset": "GSE243917",
        "species": "Homo",
        "n_cells": int(adata.n_obs),
        "n_genes": int(adata.n_vars),
        "obs_columns": list(adata.obs.columns),
        "obs_value_counts": obs_summary,
        "key_genes_present": present,
        "cnbp_pct_pos": cnbp_pct,
        "has_umap": "X_umap" in adata.obsm,
        "thin_file": thin_path.name,
    }
    (OUT_DIR / "val_gse243917_summary.json").write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[OK] GSE243917: n_cells={adata.n_obs}, n_genes={adata.n_vars}, CNBP+={cnbp_pct}%")


if __name__ == "__main__":
    main()
