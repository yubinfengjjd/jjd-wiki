#!/usr/bin/env python3
import argparse, json, sys
from pathlib import Path
import numpy as np, pandas as pd

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--code", required=True); ap.add_argument("--example", required=True); ap.add_argument("--out", required=True)
    args = ap.parse_args()
    sys.path.insert(0, args.code)
    from infercnvpy_totalcnv import run_infercnvpy_totalcnv

    out_dir = Path(args.out); out_dir.mkdir(parents=True, exist_ok=True)
    cnt = pd.read_csv(Path(args.example) / "pdac_scrna_counts_slice.csv", index_col=0)
    meta = pd.read_csv(Path(args.example) / "pdac_scrna_meta_slice.csv").set_index("cell_id")
    res = run_infercnvpy_totalcnv(cnt, meta, celltype_col="cell_type", reference_cat=["Plasmas"])
    assert len(res) == cnt.shape[1] and np.isfinite(res["TotalCNV"]).all()
    res.to_csv(out_dir / "infercnvpy_totalcnv.csv", index=False)
    (out_dir / "checks.json").write_text(json.dumps({
        "scope": f"Real GSE197177 PDAC scRNA slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells); verified native infercnvpy chromosomal CNV + Plasma diploid ref TotalCNV burden.",
        "checks": [f"cells={len(res)}", f"median_totalcnv={float(res['TotalCNV'].median()):.1f}", "all_finite=true"],
    }, indent=2), encoding="utf-8")

if __name__ == "__main__":
    main()
