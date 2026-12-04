"""Verification driver for spatial-transcriptomics-microenvironment / spatial-lag-tcc-clustering."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.neighbors import BallTree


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
    from spatial_lag_tcc import run_spatial_lag_tcc

    cells = pd.read_csv(example_dir / "cycif_fov_slice.csv")
    feature_cols = [c for c in cells.columns if c.startswith("scaled_")]
    res = run_spatial_lag_tcc(
        cells,
        feature_cols=feature_cols,
        x_col="X_um",
        y_col="Y_um",
        fov_col="fov_id",
        radius=20.0,
        n_clusters=6,
        random_state=42,
    )

    lag_df = res["lag_matrix"]
    assign_df = res["assignments"]
    prof_df = res["tcc_profiles"]
    pu = res["params_used"]

    assert len(lag_df) == len(cells) and len(assign_df) == len(cells)
    assert assign_df["TCC"].nunique() == 6
    lag_vals = lag_df[feature_cols].to_numpy(dtype=float)
    assert np.isfinite(lag_vals).all(), "Spatial lag values must be finite"
    assert pu["weights_storage"] == "scipy.sparse.csr_matrix"
    assert pu["n_clusters_requested"] == 6 and pu["n_clusters_effective"] == 6
    assert pu["sklearn_version"] and pu["scipy_version"] and pu["numpy_version"]

    # Dense reference parity check on first FOV
    first_fov = sorted(cells["fov_id"].unique())[0]
    grp = cells[cells["fov_id"] == first_fov].reset_index(drop=True)
    coords = grp[["X_um", "Y_um"]].to_numpy(dtype=float)
    expr = grp[feature_cols].to_numpy(dtype=float)
    ind, dist = BallTree(coords, metric="euclidean").query_radius(coords, r=20.0, return_distance=True)
    W_dense = np.zeros((len(grp), len(grp)), dtype=float)
    for r_i, (cs, ds) in enumerate(zip(ind, dist)):
        m = cs != r_i
        cs, ds = cs[m], ds[m]
        if len(ds) == 0:
            W_dense[r_i, r_i] = 1.0
        elif len(ds) == 1:
            W_dense[r_i, cs[0]] = 1.0
        else:
            sp = float(ds.max() - ds.min())
            w = (ds.max() - ds) / sp if sp > 1e-9 else np.ones_like(ds, dtype=float)
            ws = float(w.sum())
            W_dense[r_i, cs] = w / ws if ws > 0 else np.ones_like(ds, dtype=float) / len(ds)
    dense_ref = W_dense @ expr
    sparse_sub = lag_df.loc[cells["fov_id"] == first_fov, feature_cols].to_numpy(dtype=float)
    assert np.allclose(sparse_sub, dense_ref, atol=1e-12), "Sparse CSR spatial lag deviated from dense reference"

    # Negative guards: NaN coord, NaN feature, missing declared cell_id_col, radius <= 0
    bad_xy = cells.copy(); bad_xy.loc[0, "X_um"] = np.nan
    bad_f = cells.copy(); bad_f.loc[0, feature_cols[0]] = np.nan
    for fn in [
        lambda: run_spatial_lag_tcc(bad_xy, feature_cols),
        lambda: run_spatial_lag_tcc(bad_f, feature_cols),
        lambda: run_spatial_lag_tcc(cells, feature_cols, cell_id_col="NONEXISTENT_ID"),
        lambda: run_spatial_lag_tcc(cells, feature_cols, radius=0.0),
    ]:
        try:
            fn()
            raise AssertionError("Expected ValueError for invalid input")
        except ValueError:
            pass

    lag_df.to_csv(out_dir / "spatial_lag_matrix.csv", index=False)
    assign_df.to_csv(out_dir / "tcc_assignments.csv", index=False)
    prof_df.to_csv(out_dir / "tcc_profiles.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")

    payload = {
        "scope": "Real CyCIF FOV slice (Nirmal 2022, 420 cells x 12 scaled markers); verified sparse CSR spatial lag (exact parity < 1e-12 vs dense ref), KMeans TCC1-TCC6 clustering, NaN/missing-ID guards, and complete params_used.",
        "checks": [
            f"input_cells={len(cells)}, features={len(feature_cols)}, isolated_cells={pu['n_isolated_cells']}",
            f"tcc_clusters={assign_df['TCC'].nunique()} (TCC1..TCC6)",
            "sparse_csr_exact_parity_with_dense_ref=true",
            "nan_coord_nan_feat_missing_id_rejected=true",
            "params_used_with_versions_complete=true",
        ],
    }
    (out_dir / "checks.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
