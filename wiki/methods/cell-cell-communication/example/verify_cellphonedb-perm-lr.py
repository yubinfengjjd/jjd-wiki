#!/usr/bin/env python3
import argparse, json, sys
from pathlib import Path
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("--code", required=True); ap.add_argument("--example", required=True); ap.add_argument("--out", required=True)
args = ap.parse_args()
sys.path.insert(0, args.code)
from cellphonedb_perm_lr import run_cellphonedb_perm_lr

out_dir = Path(args.out); out_dir.mkdir(parents=True, exist_ok=True)
cnt = pd.read_csv(Path(args.example) / "pdac_scrna_counts_slice.csv", index_col=0)
meta = pd.read_csv(Path(args.example) / "pdac_scrna_meta_slice.csv").set_index("cell_id")
res = run_cellphonedb_perm_lr(cnt, meta, group_col="cell_type", n_perm=100, seed=42)
assert len(res) >= 10 and (res["pval"] > 0).all() and (res["pval"] <= 1).all()
res.to_csv(out_dir / "cellphonedb_perm_lr.csv", index=False)
(out_dir / "checks.json").write_text(json.dumps({
    "scope": f"Real GSE197177 PDAC scRNA slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells); verified CellPhoneDB-style 100-perm L-R statistical test.",
    "checks": [f"tested_dyads={len(res)}", f"sig_p_lt_0.05={int(res['significant'].sum())}", "pvals_valid=true"],
}, indent=2), encoding="utf-8")
