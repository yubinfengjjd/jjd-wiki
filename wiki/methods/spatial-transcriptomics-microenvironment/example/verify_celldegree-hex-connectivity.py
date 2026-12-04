#!/usr/bin/env python3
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
from celldegree_hex_connectivity import run_celldegree_hex

out_dir = Path(args.out)
out_dir.mkdir(parents=True, exist_ok=True)
df = pd.read_csv(Path(args.example) / "pdac_visium_rctd_slice.csv")

# 1) Primary run with explicit source_col and partner_cols
res = run_celldegree_hex(df, source_col="TSPAN1_MC2", partner_cols=("Fibroblasts", "Endothelials"))
deg_df = res["degrees"]
pu = res["params_used"]

assert len(deg_df) == len(df)
assert (deg_df["TSPAN1_MC2_Fibroblasts_degree"] >= 0).all() and (deg_df["TSPAN1_MC2_Fibroblasts_degree"] <= 6).all()
assert (deg_df["TSPAN1_MC2_Endothelials_degree"] >= 0).all() and (deg_df["TSPAN1_MC2_Endothelials_degree"] <= 6).all()
assert pu["source_col"] == "TSPAN1_MC2"
assert pu["partner_cols"] == ["Fibroblasts", "Endothelials"]
assert pu["estimator"] == "cKDTree_hex_heterotypic_celldegree"

# 2) Negative guards: omitted source/partners, missing partner col, NaN coords, bad threshold bounds
def _expect_err(fn, label):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError(f"Expected ValueError for {label}")

_expect_err(lambda: run_celldegree_hex(df, partner_cols=("Fibroblasts",)), "omitted source_col")
_expect_err(lambda: run_celldegree_hex(df, source_col="TSPAN1_MC2"), "omitted partner_cols")
_expect_err(
    lambda: run_celldegree_hex(df, source_col="TSPAN1_MC2", partner_cols=("Fibroblasts", "NON_EXISTENT")),
    "missing partner col",
)
bad_df = df.copy()
bad_df.loc[0, "x"] = np.nan
_expect_err(
    lambda: run_celldegree_hex(bad_df, source_col="TSPAN1_MC2", partner_cols=("Fibroblasts",)),
    "NaN coordinate",
)
_expect_err(
    lambda: run_celldegree_hex(
        df, source_col="TSPAN1_MC2", partner_cols=("Fibroblasts",), min_threshold=0.5, max_threshold=0.2
    ),
    "min_threshold > max_threshold",
)

deg_df.to_csv(out_dir / "celldegree_6nn.csv", index=False)
(out_dir / "params_used.json").write_text(json.dumps(pu, indent=2), encoding="utf-8")
(out_dir / "checks.json").write_text(
    json.dumps(
        {
            "scope": f"Real GSM8452857 PDAC Visium RCTD slice ({len(df)} spots); verified 6-NN hexagonal heterotypic CellDegree connectivity, explicit column requirements, negative guards, and params_used.",
            "checks": [
                f"spots={len(deg_df)}",
                f"active_spots={int(deg_df['TSPAN1_MC2_active'].sum())}",
                "degree_in_0_6=true",
                "negative_guards_passed=5",
                "params_used_recorded=true",
            ],
        },
        indent=2,
    ),
    encoding="utf-8",
)
