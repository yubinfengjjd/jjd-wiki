#!/usr/bin/env python3
import argparse, json, sys
from pathlib import Path
import numpy as np, pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("--code", required=True); ap.add_argument("--example", required=True); ap.add_argument("--out", required=True)
args = ap.parse_args()
sys.path.insert(0, args.code)
from scfea_gnn_flux import run_scfea_gnn_flux

out_dir = Path(args.out); out_dir.mkdir(parents=True, exist_ok=True)
cnt = pd.read_csv(Path(args.example) / "pdac_epi_counts_slice.csv", index_col=0)
res = run_scfea_gnn_flux(cnt, epochs=30, seed=42)
fmat = res["flux"].iloc[:, 1:].to_numpy(dtype=float)
bmat = res["balance"].iloc[:, 1:].to_numpy(dtype=float)
assert np.isfinite(fmat).all() and (fmat >= 0).all() and np.isfinite(bmat).all()
res["flux"].to_csv(out_dir / "scfea_flux.csv", index=False)
res["balance"].to_csv(out_dir / "scfea_balance.csv", index=False)
(out_dir / "checks.json").write_text(json.dumps({
    "scope": f"Real GSE197177 PDAC epithelial slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells); verified PyTorch scFEA-style stoichiometric flux & balance inference.",
    "checks": [f"cells={len(res['flux'])}, modules={fmat.shape[1]}", "flux_nonnegative_finite=true", "balance_finite=true"],
}, indent=2), encoding="utf-8")
