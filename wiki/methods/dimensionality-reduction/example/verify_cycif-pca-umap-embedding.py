"""Verification driver for dimensionality-reduction / cycif-pca-umap-embedding."""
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
    from cycif_pca_umap import run_cycif_pca_umap

    cells = pd.read_csv(example_dir / "cycif_scaled_slice.csv")
    feature_cols = [c for c in cells.columns if c.startswith("scaled_")]
    meta_carry = [c for c in ("Stage", "patient_id", "phenotype_abbrev") if c in cells.columns]

    res = run_cycif_pca_umap(
        cells,
        feature_cols=feature_cols,
        cell_id_col="cell_uid",
        meta_cols=meta_carry,
        n_pcs=10,
        n_neighbors=15,
        min_dist=0.1,
        metric="euclidean",
        umap_input="features",
        random_state=42,
    )

    scree_df = res["pca_scree"]
    load_df = res["pca_loadings"]
    emb_df = res["embedding"]
    pu = res["params_used"]

    assert len(emb_df) == len(cells)
    assert len(scree_df) == 10
    assert np.all(np.diff(scree_df["explained_variance_ratio"].to_numpy()) <= 1e-6)
    assert np.isfinite(emb_df[["PC1", "PC2", "UMAP_1", "UMAP_2"]].to_numpy()).all()
    assert len(load_df) == len(feature_cols)
    assert all(c in emb_df.columns for c in meta_carry)
    assert pu["requested_n_pcs"] == 10 and pu["effective_n_pcs"] == 10
    assert pu["requested_n_neighbors"] == 15 and pu["effective_n_neighbors"] == 15
    assert pu["sklearn_version"] and pu["umap_version"] and pu["estimator"]

    # Also verify umap_input='pca' + meta_cols=None omits paper-specific metadata columns
    res_pca = run_cycif_pca_umap(
        cells, feature_cols=feature_cols, cell_id_col="cell_uid", meta_cols=None,
        n_pcs=8, n_neighbors=15, umap_input="pca", metric="cosine", random_state=42,
    )
    assert list(res_pca["embedding"].columns) == ["cell_uid", "PC1", "PC2", "UMAP_1", "UMAP_2"]
    assert res_pca["params_used"]["umap_input"] == "pca" and res_pca["params_used"]["metric"] == "cosine"

    # Explicit allow_clamp=True separates requested_* vs effective_*
    res_clamp = run_cycif_pca_umap(
        cells, feature_cols=feature_cols, cell_id_col="cell_uid",
        n_pcs=999, n_neighbors=15, allow_clamp=True, random_state=42,
    )
    assert res_clamp["params_used"]["requested_n_pcs"] == 999
    assert res_clamp["params_used"]["effective_n_pcs"] == len(feature_cols)

    # Negative guards: silent clamping refused by default, NaN feature, missing meta_col, duplicate cell_uid
    try:
        run_cycif_pca_umap(cells, feature_cols=feature_cols, n_pcs=999)
        raise AssertionError("Expected ValueError for n_pcs overflow when allow_clamp=False")
    except ValueError:
        pass
    try:
        run_cycif_pca_umap(cells, feature_cols=feature_cols, n_neighbors=9999)
        raise AssertionError("Expected ValueError for n_neighbors overflow when allow_clamp=False")
    except ValueError:
        pass
    cells_nan = cells.copy()
    cells_nan.loc[cells_nan.index[0], feature_cols[0]] = np.nan
    try:
        run_cycif_pca_umap(cells_nan, feature_cols=feature_cols)
        raise AssertionError("Expected ValueError for NaN feature")
    except ValueError as exc:
        assert feature_cols[0] in str(exc)
    try:
        run_cycif_pca_umap(cells, feature_cols=feature_cols, meta_cols=["NO_SUCH_META"])
        raise AssertionError("Expected ValueError for missing meta_col")
    except ValueError:
        pass
    # MAJOR regression (#8c): explicit absent cell_id_col MUST raise ValueError (never silently auto-generate!)
    try:
        run_cycif_pca_umap(cells, feature_cols=feature_cols, cell_id_col="cell_ids")
        raise AssertionError("Expected ValueError for absent declared cell_id_col='cell_ids'")
    except ValueError as exc:
        assert "cell_ids" in str(exc)
    res_auto = run_cycif_pca_umap(cells.drop(columns=["cell_uid"]), feature_cols=feature_cols, cell_id_col=None, n_pcs=6, n_neighbors=15, random_state=42)
    assert res_auto["params_used"]["cell_id_source"] == "auto_generated"

    scree_df.to_csv(out_dir / "pca_scree.csv", index=False)
    load_df.to_csv(out_dir / "pca_loadings.csv", index=False)
    emb_df.to_csv(out_dir / "umap_embedding.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")

    payload = {
        "scope": "Real CyCIF scaled single-cell slice (Nirmal 2022, 287 cells x 16 scaled markers); verified configurable meta_cols, umap_input (features/pca) & metric, default refusal of silent n_pcs/n_neighbors clamping vs explicit allow_clamp requested/effective receipt, NaN feature rejection, and complete params_used.",
        "checks": [
            f"input_cells={len(cells)}, features={len(feature_cols)}",
            f"pc1_var_ratio={scree_df.loc[0, 'explained_variance_ratio']:.4f}, pc2_var_ratio={scree_df.loc[1, 'explained_variance_ratio']:.4f}",
            f"top_pc1_feature={load_df.loc[0, 'feature']}",
            "pca_umap_coordinates_finite=true",
            "configurable_meta_cols_and_umap_input_pca_verified=true",
            "overflow_clamping_nan_and_missing_meta_rejected=true",
            "params_used_with_versions_complete=true",
        ],
    }
    (out_dir / "checks.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
