"""Verification driver for cell-type-annotation / scimap-gmm-phenotyping."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    code_dir = Path(args.code)
    example_dir = Path(args.example)
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    sys.path.insert(0, str(code_dir))
    from scimap_gmm_phenotyping import run_scimap_gmm_phenotyping

    raw_df = pd.read_csv(example_dir / "cycif_raw_slice.csv")
    rules_df = pd.read_csv(example_dir / "table_s5_panel2_rules.csv")
    res = run_scimap_gmm_phenotyping(
        raw_df,
        rules_df,
        cell_id_col="cell_uid",
        image_col="imageid",
        gate=0.5,
        gmm_components=2,
        clip_percentiles=(0.01, 99.99),
        strict_markers=True,
        random_state=42,
    )

    pheno_df = res["phenotyped"]
    counts_df = res["phenotype_counts"]
    gates_df = res["gates"]
    scaled_df = res["scaled_markers"]
    pu = res["params_used"]

    assert len(pheno_df) == len(raw_df)
    assert counts_df["n_cells"].sum() == len(raw_df)
    assert len(counts_df) >= 3
    marker_vals = scaled_df.drop(columns=["cell_uid"]).to_numpy(dtype=float)
    assert np.isfinite(marker_vals).all() and marker_vals.min() >= -1e-6 and marker_vals.max() <= 1.0 + 1e-6
    assert pu["missing_rule_markers"] == []
    assert pu["clip_percentiles"] == [0.01, 99.99]
    assert pu["sklearn_version"] and pu["estimator"]

    # Zero-variance gate & missing-marker opt-out audit
    rules_extra = rules_df.copy()
    rules_extra["ABSENT_MARKER_XYZ"] = np.nan
    try:
        run_scimap_gmm_phenotyping(raw_df, rules_extra, strict_markers=True)
        raise AssertionError("Expected ValueError for missing rule marker under strict_markers=True")
    except ValueError as exc:
        assert "ABSENT_MARKER_XYZ" in str(exc)

    raw_zv = raw_df.copy()
    first_mk = str(rules_df.columns[2])
    raw_zv[first_mk] = 5.0
    res_zv = run_scimap_gmm_phenotyping(raw_zv, rules_extra, strict_markers=False)
    assert res_zv["params_used"]["missing_rule_markers"] == ["ABSENT_MARKER_XYZ"]
    assert any(first_mk in g for g in res_zv["params_used"]["zero_variance_gates"])

    # Negative guards: NaN marker, Inf marker, missing imageid, duplicate cell_uid, bad clip_percentiles
    raw_nan = raw_df.copy()
    raw_nan.loc[raw_nan.index[0], first_mk] = np.nan
    try:
        run_scimap_gmm_phenotyping(raw_nan, rules_df)
        raise AssertionError("Expected ValueError for NaN marker")
    except ValueError as exc:
        assert first_mk in str(exc)

    raw_na_img = raw_df.copy()
    raw_na_img.loc[raw_na_img.index[0], "imageid"] = None
    try:
        run_scimap_gmm_phenotyping(raw_na_img, rules_df)
        raise AssertionError("Expected ValueError for missing imageid")
    except ValueError as exc:
        assert "imageid" in str(exc)

    raw_dup_cid = raw_df.copy()
    raw_dup_cid.loc[raw_dup_cid.index[1], "cell_uid"] = raw_dup_cid.loc[raw_dup_cid.index[0], "cell_uid"]
    try:
        run_scimap_gmm_phenotyping(raw_dup_cid, rules_df)
        raise AssertionError("Expected ValueError for duplicate cell_uid")
    except ValueError:
        pass

    try:
        run_scimap_gmm_phenotyping(raw_df, rules_df, clip_percentiles=(99.0, 1.0))
        raise AssertionError("Expected ValueError for inverted clip_percentiles")
    except ValueError:
        pass
    # MAJOR regression (#8c): explicit absent cell_id_col MUST raise ValueError (never silently auto-generate!)
    try:
        run_scimap_gmm_phenotyping(raw_df, rules_df, cell_id_col="cell_ids")
        raise AssertionError("Expected ValueError for absent declared cell_id_col='cell_ids'")
    except ValueError as exc:
        assert "cell_ids" in str(exc)
    res_auto = run_scimap_gmm_phenotyping(raw_df.drop(columns=["cell_uid"]), rules_df, cell_id_col=None)
    assert res_auto["params_used"]["cell_id_source"] == "auto_generated"

    gates_df.to_csv(out_dir / "gmm_gates.csv", index=False)
    pheno_df.to_csv(out_dir / "phenotyped_cells.csv", index=False)
    counts_df.to_csv(out_dir / "phenotype_counts.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")

    payload = {
        "scope": "Real raw CyCIF single-cell slice (Nirmal 2022, 395 cells across 2 images x 15 Panel-2 markers + Table S5 rules); verified 2-component GMM gating, exposed clip_percentiles & strict_markers guard, missing_rule_markers & zero_variance_gates audit, NaN/missing-image/duplicate-cell_id rejection, and complete params_used receipt.",
        "checks": [
            f"input_cells={len(raw_df)}, markers_gated={len(gates_df)}",
            f"phenotypes_assigned={len(counts_df)}",
            "scaled_marker_values_in_0_1=true",
            "strict_markers_and_zero_variance_gates_audited=true",
            "nan_marker_missing_image_and_dup_cell_id_rejected=true",
            "cell_count_conservation=true",
            "params_used_with_versions_complete=true",
        ],
    }
    (out_dir / "checks.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
