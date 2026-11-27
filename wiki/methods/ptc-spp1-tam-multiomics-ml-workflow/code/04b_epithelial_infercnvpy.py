#!/usr/bin/env python
# 04b_epithelial_infercnvpy.py — pmc13788201
# inferCNV on epithelial cells with T/B reference (Fig. 2G input matrices).
# Called from src/04_epithelial_infercnv_trajectory.R:
#   python.exe -X utf8 src/04b_epithelial_infercnvpy.py <infercnv_input_dir> <fig02_out_dir>

import json
import os
import sys

os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"
os.environ["MKL_NUM_THREADS"] = "1"

import numpy as np
import pandas as pd
import scipy.sparse as sp
import scipy.io as scipy_io
import anndata as ad
import scanpy as sc
import infercnvpy

ROOT = os.environ.get("PAPER_ROOT") or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF_CATS = ["T cell", "B cell"]
MAX_HEATMAP_CELLS = 2000


def main():
    in_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "data_small/fig02/infercnv_input")
    out_dir = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "data_small/fig02")
    os.makedirs(out_dir, exist_ok=True)

    cells = pd.read_csv(os.path.join(in_dir, "cells.tsv"), sep="\t", dtype=str)
    genes = pd.read_csv(
        os.path.join(in_dir, "genes_chr.tsv"),
        sep="\t",
        dtype={"gene": str, "chromosome": str, "start": np.int64, "end": np.int64},
    )
    counts = sp.csr_matrix(scipy_io.mmread(os.path.join(in_dir, "counts.mtx")))

    X = counts.T.tocsr()
    assert X.shape[0] == cells.shape[0], f"cells {cells.shape[0]} != counts rows {X.shape[0]}"
    assert X.shape[1] == genes.shape[0], f"genes {genes.shape[0]} != counts cols {X.shape[1]}"

    adata = ad.AnnData(X=X, obs=cells.set_index("cell_id"), var=genes.set_index("gene"))
    present = sorted(adata.var["chromosome"].unique(), key=lambda c: int(c.replace("chr", "")))
    adata.var["chromosome"] = pd.Categorical(adata.var["chromosome"], categories=present, ordered=True)
    order = np.lexsort((adata.var["start"].values, adata.var["chromosome"].cat.codes.values))
    adata = adata[:, order].copy()
    adata.var["chromosome"] = adata.var["chromosome"].cat.reorder_categories(present, ordered=True)
    adata.var["chr_order"] = adata.var["chromosome"].cat.codes

    assert set(REF_CATS) <= set(adata.obs["group"].unique()), "missing T/B reference groups"

    sc.pp.normalize_total(adata, target_sum=1e4)
    sc.pp.log1p(adata)

    infercnvpy.tl.infercnv(
        adata,
        reference_key="group",
        reference_cat=REF_CATS,
        window_size=100,
        step=10,
        n_jobs=1,
        key_added="cnv",
    )

    cnv = adata.obsm["X_cnv"] if "X_cnv" in adata.obsm else adata.obsm["cnv"]
    if sp.issparse(cnv):
        cnv = cnv.tocsr()
        sq = cnv.copy()
        sq.data = sq.data ** 2
        cnv_score = np.asarray(sq.sum(axis=1)).ravel()
    else:
        cnv_score = np.sum(np.asarray(cnv) ** 2, axis=1)
    n_loci = cnv.shape[1]
    adata.obs["CNVscore"] = cnv_score
    adata.obs["CNVscore_msq"] = cnv_score / n_loci

    scores = adata.obs.reset_index()[["cell_id", "group", "CNVscore", "CNVscore_msq"]]
    scores.to_csv(os.path.join(out_dir, "infercnv_cell_scores.tsv"), sep="\t", index=False)

    obs = adata.obs.copy()
    is_ref = obs["group"].isin(REF_CATS)
    ref_idx = np.where(is_ref.values)[0]
    epi_idx = np.where(~is_ref.values)[0]
    n_epi_keep = max(0, MAX_HEATMAP_CELLS - len(ref_idx))
    if len(epi_idx) > n_epi_keep and n_epi_keep > 0:
        rng = np.random.default_rng(42)
        groups = obs.iloc[epi_idx]["group"].values
        uniq, cnt = np.unique(groups, return_counts=True)
        quota = np.floor(cnt / cnt.sum() * n_epi_keep).astype(int)
        quota = np.clip(quota, 1, None)
        rem = n_epi_keep - quota.sum()
        if rem > 0:
            frac = cnt / cnt.sum() * n_epi_keep - np.floor(cnt / cnt.sum() * n_epi_keep)
            for g in uniq[np.argsort(-frac)][:rem]:
                quota[list(uniq).index(g)] += 1
        keep_epi = []
        for g, q in zip(uniq, quota):
            pool = epi_idx[groups == g]
            keep_epi.append(rng.choice(pool, size=min(len(pool), int(q)), replace=False))
        keep = np.concatenate([ref_idx] + keep_epi)
    else:
        keep = np.concatenate([ref_idx, epi_idx])

    sub = obs.iloc[keep][["group", "CNVscore"]].reset_index()
    sub["pos"] = np.arange(len(keep))
    grp_order = {g: i for i, g in enumerate(sorted(sub["group"].unique()))}
    sub["gorder"] = sub["group"].map(grp_order)
    sub = sub.sort_values(["gorder", "CNVscore"], ascending=[True, False], kind="stable")
    keep = keep[sub["pos"].values]

    mat_sub = cnv[keep]
    mat_sub = mat_sub.toarray() if sp.issparse(mat_sub) else np.asarray(mat_sub)
    win_cols = [f"win_{i}" for i in range(n_loci)]
    hm = pd.DataFrame(mat_sub, columns=win_cols)
    hm.insert(0, "group", obs["group"].values[keep])
    hm.insert(0, "cell_id", obs.index.values[keep])
    hm.to_csv(os.path.join(out_dir, "fig02_infercnv_matrix.tsv"), sep="\t", index=False)

    chr_pos = adata.uns.get("cnv", {}).get("chr_pos", {})
    sorted_chrs = sorted(chr_pos.items(), key=lambda kv: kv[1])
    win_chr = ["chrNA"] * n_loci
    for idx_c, (cname, start_pos) in enumerate(sorted_chrs):
        end_pos = sorted_chrs[idx_c + 1][1] if idx_c + 1 < len(sorted_chrs) else n_loci
        for j in range(start_pos, min(end_pos, n_loci)):
            win_chr[j] = str(cname)
    col_chr = pd.DataFrame({"col_idx": np.arange(n_loci), "window": win_cols, "chromosome": win_chr})
    col_chr.to_csv(os.path.join(out_dir, "fig02_infercnv_col_chr.tsv"), sep="\t", index=False)

    done = {
        "n_cells": int(adata.n_obs),
        "n_genes": int(adata.n_vars),
        "n_cnv_windows": int(n_loci),
        "n_ref_cells": int(is_ref.sum()),
        "chromosomes": [str(c) for c in present],
        "window_size": 100,
        "step": 10,
        "reference_cat": REF_CATS,
        "cnvscore_formula": "sum(X_cnv^2) on infercnvpy reference-centered log-CNV deviations (neutral=0; equivalent to inferCNV sum((CNVi-1)^2) around neutral=1)",
        "heatmap_cells": int(len(keep)),
    }
    with open(os.path.join(in_dir, "infercnv_done.json"), "w", encoding="utf-8") as fh:
        json.dump(done, fh, indent=1)
    print(json.dumps(done))


if __name__ == "__main__":
    main()
