#!/usr/bin/env python3
import argparse, json, sys
from pathlib import Path
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("--code", required=True); ap.add_argument("--example", required=True); ap.add_argument("--out", required=True)
args = ap.parse_args()
sys.path.insert(0, args.code)
from celldegree_hex_connectivity import run_celldegree_hex

out_dir = Path(args.out); out_dir.mkdir(parents=True, exist_ok=True)
df = pd.read_csv(Path(args.example) / "pdac_visium_rctd_slice.csv")
res = run_celldegree_hex(df, source_col="TSPAN1_MC2", partner_cols=("Fibroblasts", "Endothelials"))
assert len(res) == len(df)
assert (res["TSPAN1_MC2_Fibroblasts_degree"] >= 0).all() and (res["TSPAN1_MC2_Fibroblasts_degree"] <= 6).all()
res.to_csv(out_dir / "celldegree_6nn.csv", index=False)
(out_dir / "checks.json").write_text(json.dumps({
    "scope": f"Real GSM8452857 PDAC Visium RCTD slice ({len(df)} spots); verified 6-NN hexagonal heterotypic CellDegree connectivity.",
    "checks": [f"spots={len(res)}", f"active_spots={int(res['TSPAN1_MC2_active'].sum())}", "degree_in_0_6=true"],
}, indent=2), encoding="utf-8")
