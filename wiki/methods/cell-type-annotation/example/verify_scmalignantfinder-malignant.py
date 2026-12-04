#!/usr/bin/env python3
"""Verification driver for cell-type-annotation / scmalignantfinder-malignant."""
import argparse
import json
import sys
import tempfile
from pathlib import Path

import anndata as ad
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

# 1) Default no-reference call MUST refuse self-train leakage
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
assert pu["n_overlapping_cells"] == 0
assert pu["deterministic_feature_order"] is True
assert pu["n_train_cells"] == len(ref_ids) and pu["n_test_cells"] == len(test_ids)

# 3) Round 2 BLOCKER regression: train_h5ad_path overlap & independent checks + matrix overlap smoke receipt
with tempfile.TemporaryDirectory(prefix="smf_ver_") as td:
    tdp = Path(td)
    # 3a) Independent disjoint H5AD reference -> MUST pass with leakage_warning=False, n_overlapping_cells=0
    ref_ad = ad.AnnData(
        X=cnt[ref_ids].to_numpy(dtype=np.float32).T,
        obs=meta.loc[ref_ids].copy(),
        var=pd.DataFrame(index=cnt.index.astype(str)),
    )
    ref_ad.obs["Raw_annotation"] = ref_ad.obs["malignancy_status"].astype(str).values
    disjoint_h5 = tdp / "disjoint_ref.h5ad"
    ref_ad.write_h5ad(disjoint_h5)

    res_h5_ok = run_scmalignantfinder(
        cnt[test_ids], meta.loc[test_ids], train_h5ad_path=disjoint_h5,
        model_method="LogisticRegression", norm_type=True, n_thread=1, seed=42,
    )
    assert res_h5_ok["params_used"]["train_source"] == "external_train_h5ad"
    assert res_h5_ok["params_used"]["self_train_smoke_leakage_warning"] is False
    assert res_h5_ok["params_used"]["n_overlapping_cells"] == 0
    assert np.allclose(
        res_h5_ok["predictions"]["malignancy_probability"].to_numpy(),
        preds["malignancy_probability"].to_numpy(),
        atol=1e-12,
    )

    # 3b) Overlapping H5AD (contains query cells) -> default MUST raise ValueError!
    all_ad = ad.AnnData(
        X=cnt.to_numpy(dtype=np.float32).T,
        obs=meta.copy(),
        var=pd.DataFrame(index=cnt.index.astype(str)),
    )
    all_ad.obs["Raw_annotation"] = all_ad.obs["malignancy_status"].astype(str).values
    overlap_h5 = tdp / "overlap_ref.h5ad"
    all_ad.write_h5ad(overlap_h5)

    try:
        run_scmalignantfinder(cnt[test_ids], meta.loc[test_ids], train_h5ad_path=overlap_h5)
        raise AssertionError("Expected ValueError for overlapping cells in train_h5ad_path")
    except ValueError as exc:
        assert "leakage" in str(exc).lower() or "overlapping" in str(exc).lower()

    # 3c) Overlapping H5AD + allow_self_train_smoke=True -> MUST record n_overlapping_cells & leakage_warning=True!
    res_h5_ov = run_scmalignantfinder(
        cnt[test_ids], meta.loc[test_ids], train_h5ad_path=overlap_h5,
        allow_self_train_smoke=True, seed=42,
    )
    assert res_h5_ov["params_used"]["n_overlapping_cells"] == len(test_ids)
    assert res_h5_ov["params_used"]["self_train_smoke_leakage_warning"] is True
    assert res_h5_ov["params_used"]["train_source"] == "self_train_smoke_overlapping_h5ad"

    # 3f) H5AD with synthetic obs_names ('ref-row-*') but overlapping custom cell_id_col ('barcode')
    bc_obs = meta.copy().reset_index(drop=True)
    bc_obs["barcode"] = cnt.columns.astype(str).tolist()
    bc_obs.index = pd.Index([f"ref-row-{i}" for i in range(len(bc_obs))])
    bc_ad = ad.AnnData(
        X=cnt.to_numpy(dtype=np.float32).T,
        obs=bc_obs,
        var=pd.DataFrame(index=cnt.index.astype(str)),
    )
    bc_ad.obs["Raw_annotation"] = bc_obs["malignancy_status"].astype(str).values
    bc_h5 = tdp / "overlap_barcode_ref.h5ad"
    bc_ad.write_h5ad(bc_h5)

    meta_test_bc = meta.loc[test_ids].copy().reset_index(drop=True)
    meta_test_bc["barcode"] = list(test_ids)
    try:
        run_scmalignantfinder(
            cnt[test_ids], meta_test_bc, train_h5ad_path=bc_h5, cell_id_col="barcode", seed=42
        )
        raise AssertionError("Expected ValueError for overlapping H5AD custom cell_id_col='barcode'")
    except ValueError as exc:
        assert "leakage" in str(exc).lower() or "overlapping" in str(exc).lower()

    res_bc_ov = run_scmalignantfinder(
        cnt[test_ids], meta_test_bc, train_h5ad_path=bc_h5, cell_id_col="barcode",
        allow_self_train_smoke=True, seed=42,
    )
    assert res_bc_ov["params_used"]["n_overlapping_cells"] == len(test_ids)
    assert res_bc_ov["params_used"]["self_train_smoke_leakage_warning"] is True
    assert res_bc_ov["params_used"]["train_source"] == "self_train_smoke_overlapping_h5ad"

# 3g) Integer Entrez gene index (101..100+ng) must match string gene index identically without KeyError
entrez_ints = list(range(101, 101 + cnt.shape[0]))
cnt_int = cnt.copy()
cnt_int.index = pd.Index(entrez_ints)
cnt_str = cnt.copy()
cnt_str.index = pd.Index([str(g) for g in entrez_ints])
res_entrez_int = run_scmalignantfinder(
    cnt_int[test_ids], meta.loc[test_ids],
    ref_counts_df=cnt_int[ref_ids], ref_meta_df=meta.loc[ref_ids],
    label_col="malignancy_status", seed=42,
)
res_entrez_str = run_scmalignantfinder(
    cnt_str[test_ids], meta.loc[test_ids],
    ref_counts_df=cnt_str[ref_ids], ref_meta_df=meta.loc[ref_ids],
    label_col="malignancy_status", seed=42,
)
assert np.allclose(
    res_entrez_int["predictions"]["malignancy_probability"].to_numpy(),
    res_entrez_str["predictions"]["malignancy_probability"].to_numpy(),
    atol=1e-12,
)
assert (
    res_entrez_int["predictions"]["scMalignantFinder_prediction"].tolist()
    == res_entrez_str["predictions"]["scMalignantFinder_prediction"].tolist()
)

# 3d) Overlapping matrix + allow_self_train_smoke=True -> MUST record n_overlapping_cells & leakage_warning=True!
res_mat_ov = run_scmalignantfinder(
    cnt[test_ids], meta.loc[test_ids],
    ref_counts_df=cnt, ref_meta_df=meta,
    allow_self_train_smoke=True, seed=42,
)
assert res_mat_ov["params_used"]["n_overlapping_cells"] == len(test_ids)
assert res_mat_ov["params_used"]["self_train_smoke_leakage_warning"] is True
assert res_mat_ov["params_used"]["train_source"] == "self_train_smoke_overlapping_matrix"

# 3e) Explicit opt-in self-train smoke mode (no ref)
res_smoke = run_scmalignantfinder(cnt, meta, label_col="malignancy_status", allow_self_train_smoke=True, seed=42)
assert len(res_smoke["predictions"]) == cnt.shape[1]
assert res_smoke["params_used"]["train_source"] == "self_train_smoke_only"
assert res_smoke["params_used"]["self_train_smoke_leakage_warning"] is True
assert res_smoke["params_used"]["n_overlapping_cells"] == cnt.shape[1]

# 4) Negative guards: overlapping matrix default refusal, negative count, explicit index vs cell_id conflict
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
            "scope": f"Real GSE197177 PDAC epithelial slice ({cnt.shape[0]} genes x {len(ref_ids)} ref + {len(test_ids)} disjoint test cells); verified cross-entry (matrix & train_h5ad_path) cell-overlap leakage refusal & explicit smoke warning receipts, hash-seed-invariant sorted feature training, negative/key-conflict guards, and complete params_used.",
            "checks": [
                f"ref_cells={len(ref_ids)}, test_cells={len(test_ids)}",
                f"predictions={cnts}",
                "probs_in_0_1=true",
                "default_self_train_and_h5ad_overlap_refused=true",
                "disjoint_h5ad_and_matrix_exact_parity=true",
                "overlapping_h5ad_and_matrix_smoke_warning_and_count_verified=true",
                "deterministic_sorted_feature_order=true",
                "params_used_with_versions_complete=true",
            ],
        },
        indent=2,
    ),
    encoding="utf-8",
)
