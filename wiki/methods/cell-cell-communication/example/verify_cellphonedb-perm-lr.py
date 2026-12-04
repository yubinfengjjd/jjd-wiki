#!/usr/bin/env python3
"""Verification driver for cell-cell-communication / cellphonedb-perm-lr."""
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
from cellphonedb_perm_lr import run_cellphonedb_perm_lr

out_dir = Path(args.out)
out_dir.mkdir(parents=True, exist_ok=True)
cnt = pd.read_csv(Path(args.example) / "pdac_scrna_counts_slice.csv", index_col=0)
meta = pd.read_csv(Path(args.example) / "pdac_scrna_meta_slice.csv").set_index("cell_id")

EXAMPLE_LR_PAIRS = [
    ("SEMA3A", "NRP1"), ("SEMA3A", "NRP2"), ("SEMA3A", "PLXNA1"), ("VEGFA", "NRP1"),
    ("VEGFA", "KDR"), ("TGFB1", "TGFBR1"), ("TGFB1", "TGFBR2"), ("COL1A1", "CD44"),
    ("COL1A2", "CD44"), ("COL1A1", "ITGB1"), ("COL4A1", "ITGA2"), ("FN1", "CD44"),
    ("FN1", "ITGB1"), ("MIF", "CD74"), ("MIF", "CXCR4"), ("SPP1", "CD44"), ("MDK", "NCL"),
]

# Explicitly pass lr_pairs and small-fixture n_perm=100 (production default stays 1000)
out = run_cellphonedb_perm_lr(cnt, meta, group_col="cell_type", lr_pairs=EXAMPLE_LR_PAIRS, n_perm=100, alpha=0.05, seed=42)
res = out["results"]
pu = out["params_used"]
assert len(res) >= 10
assert (res["pval"] > 0).all() and (res["pval"] <= 1).all()
assert (res["padj_bh"] >= res["pval"] - 1e-9).all() and (res["padj_bh"] <= 1).all()
assert pu["n_perm"] == 100 and pu["n_pairs_input"] == len(EXAMPLE_LR_PAIRS)
assert pu["estimator"] == "simplified_mean_expr_perm_lr_surrogate"
assert pu["numpy_version"] and pu["pandas_version"]

# Shuffled metadata must produce identical results after cell_id alignment
out_shuf = run_cellphonedb_perm_lr(cnt, meta.iloc[::-1], group_col="cell_type", lr_pairs=EXAMPLE_LR_PAIRS, n_perm=100, alpha=0.05, seed=42)
pd.testing.assert_frame_equal(res, out_shuf["results"])

# Negative guards: omitted lr_pairs, negative counts, NA group label, index/cell_id conflict, missing cell_id_col
for bad_call in [
    lambda: run_cellphonedb_perm_lr(cnt, meta, group_col="cell_type", n_perm=100),
    lambda: run_cellphonedb_perm_lr(cnt.assign(**{cnt.columns[0]: -1.0}), meta, lr_pairs=EXAMPLE_LR_PAIRS, n_perm=100),
    lambda: run_cellphonedb_perm_lr(cnt, meta.assign(cell_type=meta["cell_type"].where(meta.index != meta.index[0], np.nan)), lr_pairs=EXAMPLE_LR_PAIRS, n_perm=100),
    lambda: run_cellphonedb_perm_lr(cnt, meta.assign(cell_id=list(reversed(meta.index.tolist()))), lr_pairs=EXAMPLE_LR_PAIRS, n_perm=100, cell_id_col="cell_id"),
    lambda: run_cellphonedb_perm_lr(cnt, meta, lr_pairs=EXAMPLE_LR_PAIRS, n_perm=100, cell_id_col="nonexistent_col"),
]:
    try:
        bad_call()
        raise AssertionError("Expected ValueError for invalid input")
    except ValueError:
        pass

res.to_csv(out_dir / "cellphonedb_perm_lr.csv", index=False)
(out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")
(out_dir / "checks.json").write_text(json.dumps({
    "scope": f"Real GSE197177 PDAC scRNA slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells); verified explicit lr_pairs requirement, cell_id alignment parity, BH-FDR, negative guards, and complete params_used (n_perm=100 override; prod default=1000).",
    "checks": [
        f"tested_dyads={len(res)}, pairs_matched={pu['n_pairs_matched']}/{pu['n_pairs_input']}",
        f"sig_nominal={pu['n_sig_nominal']}, sig_bh={pu['n_sig_bh']}",
        "shuffled_meta_exact_parity=true",
        "omitted_lr_neg_na_keyconflict_rejected=true",
        "params_used_with_versions_complete=true",
    ],
}, indent=2), encoding="utf-8")
