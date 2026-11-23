#!/usr/bin/env python3
"""Paper #4 (pmc13169754) — Step 09b: Independent Human Synovial Myeloid snRNA-seq Validation
(GSE243917, 1,500 cells x 5,000 genes) for Fig 6L-O & Fig S10E-F.
"""
from __future__ import annotations

import json
import time
from pathlib import Path

import numpy as np
import pandas as pd
import scanpy as sc

SEED = 42
BASE = Path("E:/research-wiki-env/sources/papers/pmc13169754")
DATA_SMALL = BASE / "data_small"
S4_DIR = BASE / "runs/step04_aucell_gsea_roc"
OUT_DIR = BASE / "runs/step09_bulk_clinical_glm"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def main() -> None:
    t0 = time.time()
    p = DATA_SMALL / "gse243917_myeloid.h5ad"
    if not p.is_file():
        print("GSE243917 h5ad not found; skipping.")
        return
    adata = sc.read_h5ad(p)
    sigs = json.loads((DATA_SMALL / "supp_tables/cnbp_signatures.json").read_text(encoding="utf-8"))
    p_sets = json.loads((S4_DIR / "pathway_gene_sets.json").read_text(encoding="utf-8"))

    # Standard scanpy UMAP + Leiden (resolution 0.2 per Paper #4 Methods) if not already computed
    if "X_umap" not in adata.obsm:
        sc.pp.normalize_total(adata, target_sum=1e4)
        sc.pp.log1p(adata)
        sc.pp.highly_variable_genes(adata, n_top_genes=min(2000, adata.n_vars))
        sc.tl.pca(adata, n_comps=20, random_state=SEED)
        sc.pp.neighbors(adata, n_neighbors=15, n_pcs=20, random_state=SEED)
        sc.tl.umap(adata, random_state=SEED)
    sc.tl.leiden(adata, resolution=0.3, key_added="leiden_sub", random_state=SEED)

    # Score CNBP+ macrophage & T cell differentiation signatures
    syno_sig = [g for g in sigs["synovium_cnbp_macrophage_sig"] if g in adata.var_names]
    tcell_sig = [g for g in p_sets["T_cell_diff_immune"] if g in adata.var_names]
    if len(syno_sig) >= 3:
        sc.tl.score_genes(adata, gene_list=syno_sig, score_name="CNBP_macrophage_score", random_state=SEED)
    else:
        adata.obs["CNBP_macrophage_score"] = 0.0
    if len(tcell_sig) >= 3:
        sc.tl.score_genes(adata, gene_list=tcell_sig, score_name="T_cell_diff_score", random_state=SEED)
    else:
        adata.obs["T_cell_diff_score"] = 0.0

    # Export table for Fig 6L-O & S10E-F
    obs_cols = [c for c in adata.obs.columns if any(k in c.lower() for k in ("sample", "donor", "disease", "status", "cluster", "leiden", "cell", "score"))]
    df = adata.obs[obs_cols].copy()
    df["cell_id"] = adata.obs_names
    df["UMAP_1"] = adata.obsm["X_umap"][:, 0]
    df["UMAP_2"] = adata.obsm["X_umap"][:, 1]
    df.to_csv(OUT_DIR / "gse243917_myeloid_validation.csv", index=False)

    rec = {
        "step": "09b_gse243917_snrna_validation",
        "n_cells": int(adata.n_obs),
        "n_genes": int(adata.n_vars),
        "n_clusters": int(adata.obs["leiden_sub"].nunique()),
        "n_cnbp_sig_genes_matched": len(syno_sig),
        "n_tcell_sig_genes_matched": len(tcell_sig),
        "obs_columns": list(adata.obs.columns),
        "elapsed_sec": round(time.time() - t0, 1),
    }
    (OUT_DIR / "step09b_receipt.json").write_text(json.dumps(rec, indent=2), encoding="utf-8")
    print(f"=== Step 09b (GSE243917 validation) complete in {rec['elapsed_sec']}s | cells={rec['n_cells']} ===")


if __name__ == "__main__":
    main()
