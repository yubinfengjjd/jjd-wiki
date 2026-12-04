"""Verification driver for gene-set-enrichment / preranked-gsea-scoring."""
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
    from preranked_gsea_scoring import _normalize_es_from_null, run_preranked_gsea

    ranked_df = pd.read_csv(example_dir / "mrseq_ranked_genes.csv")
    gene_sets = json.loads((example_dir / "melanoma_gene_sets.json").read_text(encoding="utf-8"))

    # Explicitly pass small-fixture n_perm=300, min_size=5 (production defaults stay 1000 / 15)
    res = run_preranked_gsea(
        ranked_df,
        gene_sets,
        gene_col="gene_symbol",
        stat_col="stat",
        weight=1.0,
        n_perm=300,
        min_size=5,
        max_size=500,
        max_leading_edge=None,
        seed=42,
    )

    sum_df = res["summary"]
    curves_df = res["running_curves"]
    pu = res["params_used"]

    assert len(sum_df) == len(gene_sets)
    assert np.isfinite(sum_df["ES"]).all() and (sum_df["ES"].abs() <= 1.0 + 1e-6).all()
    assert np.isfinite(sum_df["NES"]).all()
    assert sum_df["pvalue"].between(0.0, 1.0).all() and sum_df["p_adjust"].between(0.0, 1.0).all()
    assert len(curves_df) == len(sum_df) * len(ranked_df)
    assert pu["n_perm"] == 300 and pu["min_size"] == 5 and pu["max_leading_edge"] is None
    assert pu["n_duplicates_dropped"] == 0 and pu["skipped_gene_sets"] == []
    assert pu["numpy_version"] and pu["pandas_version"] and pu["estimator"]

    # MAJOR regression (#8a): duplicate keys and missing/non-finite stats MUST raise ValueError by default!
    ranked_dup = pd.concat([ranked_df, ranked_df.iloc[:2]], ignore_index=True)
    top_45 = ranked_df.sort_values("stat", ascending=False)["gene_symbol"].astype(str).iloc[:45].tolist()
    gs_extra = {"SYN_LARGE_LE_45": top_45, "SYN_TOO_SMALL": top_45[:2]}
    try:
        run_preranked_gsea(ranked_dup, gs_extra, n_perm=50, min_size=5, max_size=500, seed=42)
        raise AssertionError("Expected ValueError for duplicate gene keys under default duplicate_policy='error'")
    except ValueError:
        pass

    ranked_na = ranked_df.copy()
    ranked_na.loc[ranked_na.index[0], "stat"] = np.nan
    try:
        run_preranked_gsea(ranked_na, gs_extra, n_perm=50, min_size=5, max_size=500, seed=42)
        raise AssertionError("Expected ValueError for NaN stat under default missing_policy='error'")
    except ValueError:
        pass

    # Explicit duplicate_policy='keep_max_abs' + missing_policy='drop' runs, audits dropped counts, and preserves >30 leading-edge genes
    ranked_dirty = pd.concat([ranked_na, ranked_df.iloc[1:3]], ignore_index=True)
    res_aud = run_preranked_gsea(
        ranked_dirty, gs_extra, n_perm=50, min_size=5, max_size=500, max_leading_edge=None,
        duplicate_policy="keep_max_abs", missing_policy="drop", seed=42,
    )
    assert res_aud["params_used"]["n_invalid_dropped"] == 1
    assert res_aud["params_used"]["n_duplicates_dropped"] == 2
    assert res_aud["params_used"]["duplicate_policy"] == "keep_max_abs"
    assert res_aud["params_used"]["missing_policy"] == "drop"
    assert any(x["pathway"] == "SYN_TOO_SMALL" for x in res_aud["params_used"]["skipped_gene_sets"])
    le_genes = res_aud["summary"].loc[0, "leading_edge"].split("/")
    assert len(le_genes) == int(res_aud["summary"].loc[0, "n_leading_edge"]) and len(le_genes) > 30

    # Empty same-sign null MUST return NaN NES & NaN p-value (never ES/1.0!)
    nes_empty_pos, p_empty_pos = _normalize_es_from_null(0.65, np.array([-0.3, -0.4, -0.2]))
    nes_empty_neg, p_empty_neg = _normalize_es_from_null(-0.65, np.array([0.3, 0.4, 0.2]))
    assert np.isnan(nes_empty_pos) and np.isnan(p_empty_pos)
    assert np.isnan(nes_empty_neg) and np.isnan(p_empty_neg)

    sum_df.to_csv(out_dir / "gsea_summary.csv", index=False)
    compact_curves = curves_df[(curves_df["position"] == 1) | (curves_df["x"] % 10 == 1)].copy()
    compact_curves.to_csv(out_dir / "gsea_running_curves.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")

    payload = {
        "scope": f"Real PickSeq IM-vs-EM DESeq2 ranked gene list (Nirmal 2022, {len(ranked_df)} genes) x {len(gene_sets)} MSigDB Hallmark gene sets (explicit n_perm=300, min_size=5; production defaults 1000/15); verified untruncated leading_edge, NaN NES on empty same-sign null, duplicate & skipped_gene_sets audit, and complete params_used.",
        "checks": [
            f"ranked_genes={len(ranked_df)}, pathways_tested={len(sum_df)}",
            "running_es_bounded_in_minus1_1=true",
            "nes_finite_and_pvalues_in_0_1=true",
            "untruncated_leading_edge_gt_30_preserved=true",
            "empty_same_sign_null_returns_nan_nes=true",
            "duplicates_and_skipped_gene_sets_audited=true",
            f"top_pathway={sum_df.loc[0, 'pathway']} (NES={sum_df.loc[0, 'NES']:.3f}, p={sum_df.loc[0, 'pvalue']:.4f})",
            "params_used_with_versions_complete=true",
        ],
    }
    (out_dir / "checks.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
