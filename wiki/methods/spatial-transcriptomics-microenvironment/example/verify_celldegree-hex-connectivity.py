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

# 1) Backward-compatible DataFrame return with params_used attached at df.attrs["params_used"]
deg_df = run_celldegree_hex(df, source_col="TSPAN1_MC2", partner_cols=("Fibroblasts", "Endothelials"))
assert isinstance(deg_df, pd.DataFrame), "Default return must remain a pandas.DataFrame for backward compatibility"
pu = deg_df.attrs["params_used"]
assert isinstance(pu, dict)
assert len(deg_df) == len(df)
assert (deg_df["TSPAN1_MC2_Fibroblasts_degree"] >= 0).all() and (deg_df["TSPAN1_MC2_Fibroblasts_degree"] <= 6).all()
assert (deg_df["TSPAN1_MC2_Endothelials_degree"] >= 0).all() and (deg_df["TSPAN1_MC2_Endothelials_degree"] <= 6).all()
assert pu["source_col"] == "TSPAN1_MC2"
assert pu["partner_cols"] == ["Fibroblasts", "Endothelials"]
assert pu["estimator"] == "cKDTree_hex_heterotypic_celldegree"

# Also check opt-in return_params=True parity
res_dict = run_celldegree_hex(
    df, source_col="TSPAN1_MC2", partner_cols=("Fibroblasts", "Endothelials"), return_params=True
)
assert isinstance(res_dict, dict) and res_dict["degrees"].equals(deg_df)

# 2) Tied-coordinate self-exclusion regression: A=(0,0), B=(0,0), C=(2,0)
# A & B are source-active; ONLY A is partner-active; k_neighbors=1.
# A's 1-NN MUST be B (never A itself!), so A degree == 0 and B degree == 1!
tied_df = pd.DataFrame({
    "barcode": ["A", "B", "C"],
    "x": [0.0, 0.0, 2.0],
    "y": [0.0, 0.0, 0.0],
    "SRC": [0.9, 0.9, 0.0],
    "PRT": [0.9, 0.0, 0.0],
})
tied_res = run_celldegree_hex(
    tied_df,
    source_col="SRC",
    partner_cols=("PRT",),
    k_neighbors=1,
    active_quantile=0.5,
    min_threshold=0.08,
    max_threshold=0.30,
)
deg_map = dict(zip(tied_res["barcode"], tied_res["SRC_PRT_degree"]))
assert deg_map["A"] == 0, f"Spot A at tied coords MUST NOT count itself as partner (got {deg_map['A']})"
assert deg_map["B"] == 1, f"Spot B at tied coords MUST count partner A (got {deg_map['B']})"
assert deg_map["C"] == 0

# 3) Negative guards: omitted source/partners, missing partner col, NaN coords, bad threshold bounds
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
            "scope": f"Real GSM8452857 PDAC Visium RCTD slice ({len(df)} spots) + tied-coordinate self-exclusion regression; verified backward-compatible DataFrame return with df.attrs['params_used'], exact index-based self-exclusion, explicit column guards, and params_used.",
            "checks": [
                f"spots={len(deg_df)}",
                f"active_spots={int(deg_df['TSPAN1_MC2_active'].sum())}",
                "backward_compatible_dataframe_return=true",
                "tied_coords_self_excluded_strictly=true (A=0, B=1)",
                "negative_guards_passed=5",
                "params_used_recorded=true",
            ],
        },
        indent=2,
    ),
    encoding="utf-8",
)
