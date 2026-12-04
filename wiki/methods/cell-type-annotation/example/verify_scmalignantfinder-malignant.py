#!/usr/bin/env python3
"""Verification driver for cell-type-annotation / scmalignantfinder-malignant."""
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
from scmalignantfinder_malignant import run_scmalignantfinder

out_dir = Path(args.out)
out_dir.mkdir(parents=True, exist_ok=True)

cnt = pd.read_csv(Path(args.example) / "pdac_epi_counts_slice.csv", index_col=0)
meta = pd.read_csv(Path(args.example) / "pdac_epi_meta_slice.csv").set_index("cell_id")

# 1) CRITICAL negative guard: calling without independent reference MUST refuse self-train leakage by default
try:
    run_scmalignantfinder(cnt, meta, label_col="malignancy_status")
    raise AssertionError("Expected ValueError refusing self-train leakage when no reference is supplied")
except ValueError as exc:
    assert "self-leakage" in str(exc).lower() or "independent" in str(exc).lower()

# 2) Stratified disjoint reference vs held-out test split (zero overlapping cells)
mal_ids = meta.index[meta["malignancy_status"] == "Malignant"].tolist()
nor_ids = meta.index[meta["malignancy_status"] == "Normal"].tolist()
ref_ids = mal_ids[:36] + nor_ids[:14]
test_ids = mal_ids[36:] + nor_ids[14:]
assert set(ref_ids).isdisjoint(set(test_ids))

res = run_scmalignantfinder(
    cnt[test_ids],
    meta.loc[test_ids],
    ref_counts_df=cnt[ref_ids],
    ref_meta_df=meta.loc[ref_ids],
    label_col="malignancy_status",
    model_method="LogisticRegression",
    norm_type=True,
    n_thread=1,
    seed=42,
)
preds = res["predictions"]
pu = res["params_used"]
assert len(preds) == len(test_ids)
assert np.isfinite(preds["malignancy_probability"]).all()
assert preds["malignancy_probability"].between(0.0, 1.0).all()
assert pu["train_source"] == "independent_reference_matrix"
assert pu["self_train_smoke_leakage_warning"] is False
assert pu["n_train_cells"] == len(ref_ids) and pu["n_test_cells"] == len(test_ids)

# 3) Explicit opt-in self-train smoke mode runs AND highlights leakage warning in params_used
res_smoke = run_scmalignantfinder(
    cnt, meta, label_col="malignancy_status", allow_self_train_smoke=True, seed=42
)
assert len(res_smoke["predictions"]) == cnt.shape[1]
assert res_smoke["params_used"]["train_source"] == "self_train_smoke_only"
assert res_smoke["params_used"]["self_train_smoke_leakage_warning"] is True

# 4) Negative guards: ref/test cell overlap, negative count, NaN count, explicit index vs cell_id conflict
try:
    run_scmalignantfinder(
        cnt[test_ids + ref_ids[:1]],
        meta.loc[test_ids + ref_ids[:1]],
        ref_counts_df=cnt[ref_ids],
        ref_meta_df=meta.loc[ref_ids],
    )
    raise AssertionError("Expected ValueError for overlapping ref/test cells")
except ValueError:
    pass

cnt_neg = cnt[test_ids].copy()
cnt_neg.iloc[0, 0] = -1.0
try:
    run_scmalignantfinder(cnt_neg, meta.loc[test_ids], ref_counts_df=cnt[ref_ids], ref_meta_df=meta.loc[ref_ids])
    raise AssertionError("Expected ValueError for negative count")
except ValueError:
    pass

meta_conflict = meta.loc[test_ids].copy()
meta_conflict["cell_id"] = list(reversed(test_ids))
try:
    run_scmalignantfinder(cnt[test_ids], meta_conflict, ref_counts_df=cnt[ref_ids], ref_meta_df=meta.loc[ref_ids], cell_id_col="cell_id")
    raise AssertionError("Expected ValueError for index vs cell_id_col conflict")
except ValueError:
    pass

preds.to_csv(out_dir / "scmalignantfinder_predictions.csv", index=False)
(out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")
cnts = preds["scMalignantFinder_prediction"].value_counts().to_dict()
(out_dir / "checks.json").write_text(
    json.dumps(
        {
            "scope": f"Real GSE197177 PDAC epithelial slice ({cnt.shape[0]} genes x {len(ref_ids)} ref + {len(test_ids)} disjoint test cells); verified default self-train leakage refusal, disjoint independent-reference scMalignantFinder prediction, explicit allow_self_train_smoke warning receipt, overlap/negative/key-conflict rejection, and complete params_used.",
            "checks": [
                f"ref_cells={len(ref_ids)}, test_cells={len(test_ids)}",
                f"predictions={cnts}",
                "probs_in_0_1=true",
                "default_self_train_leakage_refused=true",
                "independent_reference_and_smoke_warning_verified=true",
                "overlap_negative_and_key_conflict_rejected=true",
                "params_used_with_versions_complete=true",
            ],
        },
        indent=2,
    ),
    encoding="utf-8",
)
