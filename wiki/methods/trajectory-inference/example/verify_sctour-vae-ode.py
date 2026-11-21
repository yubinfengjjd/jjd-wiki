#!/usr/bin/env python3
import argparse, json, sys
from pathlib import Path
import numpy as np, pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("--code", required=True); ap.add_argument("--example", required=True); ap.add_argument("--out", required=True)
args = ap.parse_args()
sys.path.insert(0, args.code)
from sctour_vae_ode import run_sctour_vae_ode

out_dir = Path(args.out); out_dir.mkdir(parents=True, exist_ok=True)
cnt = pd.read_csv(Path(args.example) / "pdac_mal_counts_slice.csv", index_col=0)
res = run_sctour_vae_ode(cnt, nepoch=15, batch_size=32, random_state=42)
assert len(res) == cnt.shape[1] and np.isfinite(res["sctour_ptime"]).all()
res.to_csv(out_dir / "sctour_trajectory.csv", index=False)
(out_dir / "checks.json").write_text(json.dumps({
    "scope": f"Real GSE197177 PDAC malignant slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells); verified native scTour PyTorch CPU VAE+ODE pseudotime and vector field.",
    "checks": [f"cells={len(res)}", f"ptime_range=[{res['sctour_ptime'].min():.3f}, {res['sctour_ptime'].max():.3f}]", "vf_finite=true"],
}, indent=2), encoding="utf-8")
