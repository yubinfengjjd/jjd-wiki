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
    ex_dir = Path(args.example)
    cnt = pd.read_csv(ex_dir / "pdac_scrna_counts_slice.csv", index_col=0)
    meta = pd.read_csv(ex_dir / "pdac_scrna_meta_slice.csv").set_index("cell_id")
    # Real GRCh38 / GENCODE v36 gene coordinates (zero fabricated coordinates!)
    gene_pos_grch38 = pd.read_csv(ex_dir / "pdac_gene_pos_grch38.csv")

    # 1) CRITICAL guard: missing real gene_pos_df MUST raise ValueError by default!
    try:
        run_infercnvpy_totalcnv(cnt, meta, celltype_col="cell_type", reference_cat=["Plasmas"], window_size=10, step=2)
        raise AssertionError("Expected ValueError refusing fabricated synthetic coordinates when gene_pos_df is omitted")
    except ValueError as exc:
        assert "gene_pos_df" in str(exc) or "synthetic" in str(exc).lower()

    # 2) Real GRCh38 GENCODE v36 coordinate positive test (explicit small-fixture window_size=10, step=2; prod defaults stay 100/10)
    out = run_infercnvpy_totalcnv(
        cnt, meta,
        celltype_col="cell_type",
        reference_cat=["Plasmas"],
        window_size=10,
        step=2,
        gene_pos_df=gene_pos_grch38,
    )
    res = out["scores"]
    pu = out["params_used"]
    assert len(res) == cnt.shape[1] and np.isfinite(res["TotalCNV"]).all()
    assert pu["position_source"] == "real_gene_pos_df"
    assert pu["genome_build"] == "GRCh38"
    assert pu["synthetic_positions_warning"] is False
    assert pu["chromosome_names_normalized"] == 0
    assert pu["n_genes_used_by_infercnvpy"] > 0 and pu["n_chromosomes_used"] >= 15 and pu["n_cnv_windows"] >= 15
    assert pu["window_size"] == 10 and pu["step"] == 2
    assert pu["n_ref_cells"] >= 2 and pu["infercnvpy_version"] and pu["scanpy_version"] and pu["anndata_version"]

    # 3) Round 2 BLOCKER regression: chr1/chr2 vs mixed chr1/2 vs bare 1/2 MUST produce IDENTICAL windows & TotalCNV (< 1e-12)!
    gp_ucsc = gene_pos_grch38.copy()
    gp_mixed = gene_pos_grch38.copy()
    gp_mixed["chromosome"] = gp_mixed["chromosome"].apply(lambda c: c.replace("chr", "") if c in {"chr2", "chr12", "chr17"} else c)
    gp_bare = gene_pos_grch38.copy()
    gp_bare["chromosome"] = gp_bare["chromosome"].str.replace("chr", "", regex=False)

    out_mixed = run_infercnvpy_totalcnv(
        cnt, meta, celltype_col="cell_type", reference_cat=["Plasmas"],
        window_size=10, step=2, gene_pos_df=gp_mixed,
    )
    out_bare = run_infercnvpy_totalcnv(
        cnt, meta, celltype_col="cell_type", reference_cat=["Plasmas"],
        window_size=10, step=2, gene_pos_df=gp_bare,
    )
    assert out_mixed["params_used"]["chromosome_names_normalized"] > 0
    assert out_bare["params_used"]["chromosome_names_normalized"] == len(gp_bare)
    assert out_mixed["params_used"]["n_cnv_windows"] == pu["n_cnv_windows"]
    assert out_bare["params_used"]["n_cnv_windows"] == pu["n_cnv_windows"]
    assert out_bare["params_used"]["n_chromosomes_used"] == pu["n_chromosomes_used"]
    assert out_bare["params_used"]["n_genes_used_by_infercnvpy"] == pu["n_genes_used_by_infercnvpy"]
    assert np.allclose(res["TotalCNV"].to_numpy(), out_mixed["scores"]["TotalCNV"].to_numpy(), atol=1e-12)
    assert np.allclose(res["TotalCNV"].to_numpy(), out_bare["scores"]["TotalCNV"].to_numpy(), atol=1e-12)
    assert np.allclose(res["cnv_l2"].to_numpy(), out_bare["scores"]["cnv_l2"].to_numpy(), atol=1e-12)

    # 4) Explicit opt-in allow_synthetic_positions_for_test=True records position_source='synthetic_smoke_opt_in' & warning
    out_syn = run_infercnvpy_totalcnv(
        cnt, meta,
        celltype_col="cell_type",
        reference_cat=["Plasmas"],
        window_size=10,
        step=2,
        allow_synthetic_positions_for_test=True,
    )
    assert out_syn["params_used"]["synthetic_positions_warning"] is True
    assert out_syn["params_used"]["position_source"] == "synthetic_smoke_opt_in"

    # 5) Shuffled metadata parity via cell_id alignment
    out_shuf = run_infercnvpy_totalcnv(
        cnt, meta.iloc[::-1],
        celltype_col="cell_type",
        reference_cat=["Plasmas"],
        window_size=10,
        step=2,
        gene_pos_df=gene_pos_grch38,
    )
    pd.testing.assert_frame_equal(res, out_shuf["scores"])

    # 6) Negative guards: unrecognized chromosome name, only excluded chromosomes (0 eligible windows),
    #    omitted reference_cat, absent reference_cat, negative counts, index/cell_id conflict
    gp_bad_chr = gene_pos_grch38.copy()
    gp_bad_chr.loc[0, "chromosome"] = "UNPLACED_SCAFFOLD_1"
    gp_only_xy = gene_pos_grch38.copy()
    gp_only_xy["chromosome"] = "chrX"
    cnt_neg = cnt.copy()
    cnt_neg.iloc[0, 0] = -1.0
    meta_conf = meta.copy()
    meta_conf["cell_id"] = list(reversed(meta.index.tolist()))
    for fn in [
        lambda: run_infercnvpy_totalcnv(cnt, meta, reference_cat=["Plasmas"], gene_pos_df=gp_bad_chr, window_size=10, step=2),
        lambda: run_infercnvpy_totalcnv(cnt, meta, reference_cat=["Plasmas"], gene_pos_df=gp_only_xy, window_size=10, step=2),
        lambda: run_infercnvpy_totalcnv(cnt, meta, gene_pos_df=gene_pos_grch38, window_size=10, step=2),
        lambda: run_infercnvpy_totalcnv(cnt, meta, reference_cat=["ABSENT_REF"], gene_pos_df=gene_pos_grch38, window_size=10, step=2),
        lambda: run_infercnvpy_totalcnv(cnt_neg, meta, reference_cat=["Plasmas"], gene_pos_df=gene_pos_grch38, window_size=10, step=2),
        lambda: run_infercnvpy_totalcnv(cnt, meta_conf, reference_cat=["Plasmas"], gene_pos_df=gene_pos_grch38, window_size=10, step=2, cell_id_col="cell_id"),
    ]:
        try:
            fn()
            raise AssertionError("Expected ValueError for invalid input")
        except ValueError:
            pass

    res.to_csv(out_dir / "infercnvpy_totalcnv.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")
    (out_dir / "checks.json").write_text(json.dumps({
        "scope": f"Real GSE197177 PDAC scRNA slice ({cnt.shape[0]} genes x {cnt.shape[1]} cells) with REAL GENCODE v36 GRCh38 gene coordinates (explicit window_size=10/step=2 override, prod defaults=100/10); verified UCSC/mixed/Ensembl bare chromosome equivalence, invalid/zero-window chromosome refusal, missing gene_pos_df refusal, synthetic_smoke_opt_in receipt, and complete params_used.",
        "checks": [
            f"cells={len(res)}, n_ref_cells={pu['n_ref_cells']}, genome_build={pu['genome_build']}, n_chromosomes_used={pu['n_chromosomes_used']}, n_genes_used={pu['n_genes_used_by_infercnvpy']}, n_cnv_windows={pu['n_cnv_windows']}",
            f"median_totalcnv={float(res['TotalCNV'].median()):.1f}",
            "ucsc_mixed_bare_chromosome_exact_parity=true",
            "invalid_or_empty_window_chrom_and_missing_pos_refused=true",
            "explicit_synthetic_smoke_opt_in_warning_recorded=true",
            "params_used_with_versions_complete=true",
        ],
    }, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
