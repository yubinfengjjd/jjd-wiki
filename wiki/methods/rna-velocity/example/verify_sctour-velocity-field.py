#!/usr/bin/env python3
"""Verification driver for rna-velocity / sctour-velocity-field."""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ap = argparse.ArgumentParser()
ap.add_argument("--code", required=True)
ap.add_argument("--example", required=True)
ap.add_argument("--out", required=True)
args = ap.parse_args()
sys.path.insert(0, args.code)
from sctour_velocity_field import run_sctour_velocity_field

out_dir = Path(args.out)
out_dir.mkdir(parents=True, exist_ok=True)
cnt = pd.read_csv(Path(args.example) / "pdac_mal_counts_slice.csv", index_col=0)

# Explicitly pass small-fixture nepoch=15, batch_size=32 (production defaults stay 400 / 1024)
out = run_sctour_velocity_field(
    cnt, nepoch=15, batch_size=32, random_state=42,
    loss_mode="mse", min_cells=3, use_gpu=False, alpha_z=0.5, alpha_predz=0.5,
)
res = out["velocity"]
pu = out["params_used"]
assert len(res) == cnt.shape[1]
assert np.isfinite(res["vf_1"]).all() and np.isfinite(res["velocity_speed"]).all()
assert pu["nepoch"] == 15 and pu["batch_size"] == 32 and pu["loss_mode"] == "mse"
assert pu["sctour_version"] and pu["torch_version"] and pu["scanpy_version"]

# Negative guards: negative counts, over-strict min_cells emptying genes, invalid loss_mode, nepoch=0
cnt_neg = cnt.copy()
cnt_neg.iloc[0, 0] = -1.0
for fn in [
    lambda: run_sctour_velocity_field(cnt_neg, nepoch=5, batch_size=32),
    lambda: run_sctour_velocity_field(cnt, nepoch=5, batch_size=32, min_cells=cnt.shape[1] + 5),
    lambda: run_sctour_velocity_field(cnt, nepoch=5, batch_size=32, loss_mode="bad_loss"),
    lambda: run_sctour_velocity_field(cnt, nepoch=0, batch_size=32),
]:
    try:
        fn()
        raise AssertionError("Expected ValueError for invalid input")
    except ValueError:
        pass

res.to_csv(out_dir / "sctour_velocity_field.csv", index=False)
(out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")
(out_dir / "checks.json").write_text(json.dumps({
    "scope": f"Real GSE197177 PDAC malignant slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells; explicit nepoch=15/batch_size=32 override, prod defaults=400/1024); verified native scTour PyTorch VAE+Neural ODE velocity field, post-filter empty-gene & negative guards, and complete params_used.",
    "checks": [
        f"cells={len(res)}, genes_used={pu['n_genes_used']}",
        f"latent_time_range=[{res['latent_time'].min():.3f}, {res['latent_time'].max():.3f}]",
        f"mean_speed={res['velocity_speed'].mean():.4f}",
        "vf_finite=true, empty_gene_and_negative_guards_verified=true",
        "params_used_with_versions_complete=true",
    ],
}, indent=2), encoding="utf-8")
