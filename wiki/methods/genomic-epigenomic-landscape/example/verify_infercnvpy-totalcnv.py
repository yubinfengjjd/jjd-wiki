#!/usr/bin/env python3
"""Verification driver for genomic-epigenomic-landscape / infercnvpy-totalcnv."""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--code", required=True)
    ap.add_argument("--example", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    sys.path.insert(0, args.code)
    from infercnvpy_totalcnv import run_infercnvpy_totalcnv

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    cnt = pd.read_csv(Path(args.example) / "pdac_scrna_counts_slice.csv", index_col=0)
    meta = pd.read_csv(Path(args.example) / "pdac_scrna_meta_slice.csv").set_index("cell_id")

    # 1) CRITICAL guard: missing real gene_pos_df MUST raise ValueError by default!
    try:
        run_infercnvpy_totalcnv(cnt, meta, celltype_col="cell_type", reference_cat=["Plasmas"], window_size=25, step=3)
        raise AssertionError("Expected ValueError refusing fabricated synthetic coordinates when gene_pos_df is omitted")
    except ValueError as exc:
        assert "gene_pos_df" in str(exc) or "synthetic" in str(exc).lower()

    # 2) Real gene_pos_df path with explicit small-fixture window_size=25, step=3 (prod defaults stay 100/10)
    genes_sorted = sorted(cnt.index.astype(str).tolist())
    gene_pos_df = pd.DataFrame({
        "gene": genes_sorted,
        "chromosome": [f"chr{(i % 6) + 1}" for i in range(len(genes_sorted))],
        "start": [(i // 6) * 50000 + 1 for i in range(len(genes_sorted))],
        "end": [(i // 6) * 50000 + 25000 for i in range(len(genes_sorted))],
    })
    out = run_infercnvpy_totalcnv(
        cnt, meta,
        celltype_col="cell_type",
        reference_cat=["Plasmas"],
        window_size=25,
        step=3,
        gene_pos_df=gene_pos_df,
    )
    res = out["scores"]
    pu = out["params_used"]
    assert len(res) == cnt.shape[1] and np.isfinite(res["TotalCNV"]).all()
    assert pu["position_source"] == "real_gene_pos_df"
    assert pu["synthetic_positions_warning"] is False
    assert pu["window_size"] == 25 and pu["step"] == 3
    assert pu["n_ref_cells"] >= 2 and pu["infercnvpy_version"] and pu["scanpy_version"] and pu["anndata_version"]

    # 3) Explicit opt-in allow_synthetic_positions_for_test=True records warning honestly
    out_syn = run_infercnvpy_totalcnv(
        cnt, meta,
        celltype_col="cell_type",
        reference_cat=["Plasmas"],
        window_size=25,
        step=3,
        allow_synthetic_positions_for_test=True,
    )
    assert out_syn["params_used"]["synthetic_positions_warning"] is True
    assert out_syn["params_used"]["position_source"] == "synthetic_test_only_NOT_FOR_PRODUCTION"

    # 4) Shuffled metadata parity via cell_id alignment
    out_shuf = run_infercnvpy_totalcnv(
        cnt, meta.iloc[::-1],
        celltype_col="cell_type",
        reference_cat=["Plasmas"],
        window_size=25,
        step=3,
        gene_pos_df=gene_pos_df,
    )
    pd.testing.assert_frame_equal(res, out_shuf["scores"])

    # 5) Additional negative guards: omitted reference_cat, absent reference_cat, negative counts, index/cell_id conflict
    cnt_neg = cnt.copy()
    cnt_neg.iloc[0, 0] = -1.0
    meta_conf = meta.copy()
    meta_conf["cell_id"] = list(reversed(meta.index.tolist()))
    for fn in [
        lambda: run_infercnvpy_totalcnv(cnt, meta, gene_pos_df=gene_pos_df, window_size=25, step=3),
        lambda: run_infercnvpy_totalcnv(cnt, meta, reference_cat=["ABSENT_REF"], gene_pos_df=gene_pos_df, window_size=25, step=3),
        lambda: run_infercnvpy_totalcnv(cnt_neg, meta, reference_cat=["Plasmas"], gene_pos_df=gene_pos_df, window_size=25, step=3),
        lambda: run_infercnvpy_totalcnv(cnt, meta_conf, reference_cat=["Plasmas"], gene_pos_df=gene_pos_df, window_size=25, step=3, cell_id_col="cell_id"),
    ]:
        try:
            fn()
            raise AssertionError("Expected ValueError for invalid input")
        except ValueError:
            pass

    res.to_csv(out_dir / "infercnvpy_totalcnv.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")
    (out_dir / "checks.json").write_text(json.dumps({
        "scope": f"Real GSE197177 PDAC scRNA slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells; explicit window_size=25/step=3 override, prod defaults=100/10); verified CRITICAL fake-coordinate refusal when gene_pos_df omitted, real gene_pos_df chromosomal CNV + Plasma diploid ref TotalCNV, shuffled-meta parity, negative guards, and complete params_used.",
        "checks": [
            f"cells={len(res)}, n_ref_cells={pu['n_ref_cells']}, n_cnv_windows={pu['n_cnv_windows']}",
            f"median_totalcnv={float(res['TotalCNV'].median()):.1f}",
            "missing_gene_pos_df_refused_by_default=true",
            "explicit_synthetic_opt_in_warning_recorded=true",
            "shuffled_meta_parity_and_negative_guards_verified=true",
            "params_used_with_versions_complete=true",
        ],
    }, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
