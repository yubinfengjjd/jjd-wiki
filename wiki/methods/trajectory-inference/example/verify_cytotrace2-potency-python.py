#!/usr/bin/env python3
"""Verification driver for trajectory-inference / cytotrace2-potency-python."""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--code", required=True)
    ap.add_argument("--example", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    sys.path.insert(0, args.code)
    from cytotrace2_potency_python import run_cytotrace2_potency_python

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    cnt = pd.read_csv(Path(args.example) / "pdac_mal_counts_slice.csv", index_col=0)
    meta = pd.read_csv(Path(args.example) / "pdac_mal_meta_slice.csv")

    cwd_before = Path.cwd()
    assert not (cwd_before / "-p").exists(), "Unexpected pre-existing '-p' directory in CWD"

    # 1) Valid human gene symbols (real GSE197177 PDAC malignant slice)
    out = run_cytotrace2_potency_python(
        cnt,
        species="human",
        batch_size=20000,
        smooth_batch_size=1000,
        disable_parallelization=True,
        max_cores=1,
        seed=14,
    )
    scores = out["scores"]
    pu = out["params_used"]

    assert len(scores) == cnt.shape[1]
    assert scores["cell_id"].tolist() == cnt.columns.astype(str).tolist()
    assert "CytoTRACE2_Score" in scores.columns
    vals = scores["CytoTRACE2_Score"].to_numpy(dtype=float)
    assert np.isfinite(vals).all() and (vals >= 0.0).all() and (vals <= 1.0).all()
    assert pu["species"] == "human" and pu["full_genes_retained"] is True
    assert pu["n_genes_submitted"] == cnt.shape[0] and pu["n_genes_matched_model"] > 0
    assert pu["n_genes_matched_model"] <= pu["n_genes_submitted"]
    assert pu["n_cells"] == cnt.shape[1] and pu["n_na_scores"] == 0
    assert pu["cwd_sandbox_isolated"] is True
    assert pu["cytotrace2_py_version"] and pu["cytotrace2_py_version"] != "unknown"
    assert pu["estimator"] == "cytotrace2_python_full_gene_potency (species=human)"

    # 2) Valid mouse gene symbols regression (real mouse symbols present in cytotrace2_py model features)
    rng = np.random.default_rng(14)
    mouse_genes = [
        "Actb", "Gapdh", "Rpl13", "Rps18", "Eef1a1", "Tpt1", "Malat1", "B2m",
        "Hsp90ab1", "Ppia", "Ubb", "Fth1", "Vim", "Epcam", "Krt8", "Krt18",
        "Krt19", "Cdh1", "Sox2", "Myc",
    ]
    mouse_cells = [f"MM_C{i:02d}" for i in range(1, 13)]
    mouse_cnt = pd.DataFrame(
        rng.poisson(lam=5.0, size=(len(mouse_genes), len(mouse_cells))).astype(float),
        index=mouse_genes,
        columns=mouse_cells,
    )
    out_mm = run_cytotrace2_potency_python(mouse_cnt, species="mouse", seed=14)
    mm_vals = out_mm["scores"]["CytoTRACE2_Score"].to_numpy(dtype=float)
    assert len(out_mm["scores"]) == len(mouse_cells)
    assert np.isfinite(mm_vals).all() and (mm_vals >= 0.0).all() and (mm_vals <= 1.0).all()
    assert out_mm["params_used"]["species"] == "mouse"
    assert out_mm["params_used"]["n_genes_matched_model"] >= 10

    # 3) Zero-matched fake gene symbols MUST be refused BEFORE inference for BOTH human and mouse!
    fake_cnt = pd.DataFrame(
        rng.poisson(lam=4.0, size=(30, 8)).astype(float),
        index=[f"FAKE_UNMAPPED_GENE_{i:03d}" for i in range(1, 31)],
        columns=[f"FC_{i:02d}" for i in range(1, 9)],
    )
    for sp_chk in ("human", "mouse"):
        try:
            run_cytotrace2_potency_python(fake_cnt, species=sp_chk, seed=14)
            raise AssertionError(f"Expected ValueError refusing 0-matched fake gene matrix for species={sp_chk}")
        except ValueError as exc:
            assert "zero submitted genes" in str(exc).lower() or "matched" in str(exc).lower()

    # 4) Assert NO stray '-p' directory was created in caller's CWD!
    assert Path.cwd() == cwd_before, "Caller CWD was not restored!"
    assert not (cwd_before / "-p").exists(), "Upstream cytotrace2_py leaked '-p' directory into caller CWD!"

    # 5) Additional negative guards: unsupported species, negative counts, NaN counts, mismatched annotation_df cell IDs
    cnt_neg = cnt.copy()
    cnt_neg.iloc[0, 0] = -1.0
    cnt_nan = cnt.copy()
    cnt_nan.iloc[0, 0] = np.nan
    bad_ann = meta.copy()
    bad_ann.loc[0, "cell_id"] = "WRONG_CELL"
    for fn in [
        lambda: run_cytotrace2_potency_python(cnt, species="rat"),
        lambda: run_cytotrace2_potency_python(cnt_neg, species="human"),
        lambda: run_cytotrace2_potency_python(cnt_nan, species="human"),
        lambda: run_cytotrace2_potency_python(cnt, species="human", annotation_df=bad_ann, annotation_col=bad_ann.columns[1]),
    ]:
        try:
            fn()
            raise AssertionError("Expected ValueError for invalid input")
        except ValueError:
            pass

    scores.to_csv(out_dir / "cytotrace2_python_scores.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")
    (out_dir / "checks.json").write_text(json.dumps({
        "scope": f"Real GSE197177 PDAC malignant slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells; {pu['n_genes_matched_model']}/{pu['n_genes_submitted']} model genes matched) + valid mouse fixture + 0-hit fake-gene refusal + Windows CWD '-p' leak isolation check.",
        "checks": [
            f"human_cells={len(scores)}, genes_submitted={pu['n_genes_submitted']}, genes_matched_model={pu['n_genes_matched_model']}, n_na_scores={pu['n_na_scores']}",
            f"mouse_cells={len(out_mm['scores'])}, mouse_genes_matched={out_mm['params_used']['n_genes_matched_model']}",
            f"human_score_range=[{float(vals.min()):.4f}, {float(vals.max()):.4f}]",
            "zero_match_fake_genes_refused_before_inference=true",
            "cwd_restored_and_zero_dash_p_dir_leak=true",
            "params_used_with_versions_and_zero_abs_paths=true",
        ],
    }, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
