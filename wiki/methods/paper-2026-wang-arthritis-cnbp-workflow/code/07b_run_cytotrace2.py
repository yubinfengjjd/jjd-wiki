#!/usr/bin/env python3
"""
Item #133 Stage 5 T2 Round 2/2 — B5 Native CytoTRACE2 Runner (100% full genes, pretrained models 1-19).
Reads MatrixMarket exports from tmp/cytotrace2_in/ produced by 07_s10_s11_traj_cellchat.R,
runs native cytotrace2_py.cytotrace2() on PB_Myeloid and Synovium_Myeloid, and writes:
  transfer_wave2/s10_cytotrace2_pb_mye.tsv
  transfer_wave2/s10_cytotrace2_syn_mye.tsv
  transfer_wave2/s10_cytotrace2_receipt.json
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import json
import os
import time
from pathlib import Path

import numpy as np
import pandas as pd
import scipy.io

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))
CT2_DIR = WORK_ROOT / "tmp" / "cytotrace2_in"
OUT_DIR = WORK_ROOT / "transfer_wave2"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def run_one_compartment(tag: str):
    t0 = time.time()
    mtx_p = CT2_DIR / f"{tag}_counts.mtx"
    genes_p = CT2_DIR / f"{tag}_genes.txt"
    anno_p = CT2_DIR / f"{tag}_anno.tsv"
    if not mtx_p.exists():
        raise FileNotFoundError(f"Missing {mtx_p}")

    genes = [g.strip() for g in genes_p.read_text(encoding="utf-8").splitlines() if g.strip()]
    anno = pd.read_csv(anno_p, sep="\t")
    mat = scipy.io.mmread(str(mtx_p)).tocsr()  # genes x cells
    n_genes, n_cells = mat.shape
    print(f"[CytoTRACE2 {tag}] Loaded {n_genes} genes x {n_cells} cells (full gene universe)", flush=True)

    from cytotrace2_py.cytotrace2_py import cytotrace2

    # Reuse already-written full txt if present from prior run, otherwise export full genes x cells
    in_txt = CT2_DIR / f"{tag}_full_input.txt"
    if not (in_txt.exists() and in_txt.stat().st_size > 1_000_000):
        df_exp = pd.DataFrame(mat.toarray().astype(np.float32), index=genes, columns=anno["cell"].tolist())
        df_exp.to_csv(in_txt, sep="\t")
        del df_exp

    out_ct2_dir = CT2_DIR / f"out_{tag}"
    out_ct2_dir.mkdir(parents=True, exist_ok=True)
    res_df = cytotrace2(
        input_path=str(in_txt),
        species="human",
        batch_size=10000,
        smooth_batch_size=1000,
        max_cores=8,
        seed=42,
        output_dir=str(out_ct2_dir),
        disable_plotting=True,
    )
    # Clean temporary huge txt
    try:
        in_txt.unlink()
    except Exception:
        pass

    res_df = res_df.reset_index().rename(columns={"index": "cell"})
    merged = anno.merge(res_df, on="cell", how="left")
    out_tsv = OUT_DIR / f"s10_cytotrace2_{tag}.tsv"
    merged.to_csv(out_tsv, sep="\t", index=False)

    by_cl = merged.groupby("subcluster")["CytoTRACE2_Score"].agg(["count", "mean", "median"]).reset_index()
    dt = round(time.time() - t0, 2)
    print(f"  [CytoTRACE2 {tag} DONE] {len(merged)} cells in {dt}s, non-null={merged['CytoTRACE2_Score'].notna().sum()}", flush=True)
    return {
        "n_genes_input": int(n_genes),
        "n_cells_input": int(n_cells),
        "n_cells_scored": int(merged["CytoTRACE2_Score"].notna().sum()),
        "elapsed_sec": dt,
        "score_min": float(merged["CytoTRACE2_Score"].min()),
        "score_max": float(merged["CytoTRACE2_Score"].max()),
        "cluster_summary": by_cl.to_dict(orient="records"),
    }


def main():
    receipt = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "species": "human",
        "full_model": True,
        "compartments": {},
    }
    for tag in ["pb_mye", "syn_mye"]:
        receipt["compartments"][tag] = run_one_compartment(tag)
    (OUT_DIR / "s10_cytotrace2_receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print("[CYTOTRACE2_ALL_DONE]", flush=True)


if __name__ == "__main__":
    main()
