"""Verification driver for spatial-transcriptomics-microenvironment / spatial-proximity-interaction."""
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
    from spatial_proximity_interaction import run_spatial_proximity_interaction

    cells = pd.read_csv(example_dir / "cycif_fov_slice.csv")
    # Explicitly pass small-fixture n_perm=200 (production default stays 1000)
    res = run_spatial_proximity_interaction(
        cells,
        x_col="X_um",
        y_col="Y_um",
        phenotype_col="phenotype_abbrev",
        fov_col="fov_id",
        radius=20.0,
        n_perm=200,
        alpha=0.05,
        seed=42,
    )

    inter_df = res["interactions"]
    dist_df = res["distances"]
    pu = res["params_used"]

    assert len(inter_df) > 0 and len(dist_df) > 0, "Empty output tables"
    assert set(inter_df["sig_state"].unique()) <= {"Co-occurrence", "Avoidance", "Non-Sig"}
    assert ((inter_df["p_emp"] > 0.0) & (inter_df["p_emp"] <= 1.0)).all()
    assert (inter_df["padj_bh"].between(0.0, 1.0)).all()
    assert (inter_df["padj_bh"] >= inter_df["p_emp"] - 1e-12).all()
    assert (dist_df["median_nn_dist"] >= 0).all() and np.isfinite(dist_df["median_nn_dist"]).all()
    assert pu["n_perm"] == 200 and pu["n_fovs_input"] == pu["n_fovs_scored"] == 2
    assert pu["sklearn_version"] and pu["numpy_version"] and pu["pandas_version"]

    # Node-label conservation within each FOV
    for fov, sub in inter_df.groupby("fov_id"):
        assert abs(float(sub["obs_count"].sum()) - float(sub["perm_mean"].sum())) < 0.05
    fov_norm_counts = cells[cells["fov_id"] == "MEL11_FOV_Normal"]["phenotype_abbrev"].value_counts()
    singletons = [p for p, c in fov_norm_counts.items() if c == 1]
    assert len(singletons) > 0
    for sp in singletons:
        row = inter_df[
            (inter_df["fov_id"] == "MEL11_FOV_Normal")
            & (inter_df["phenotype"] == sp)
            & (inter_df["neighbour_phenotype"] == sp)
        ]
        assert len(row) == 1 and int(row["obs_count"].iloc[0]) == 0 and float(row["perm_mean"].iloc[0]) == 0.0

    # Reproducibility under fixed seed
    res_repeat = run_spatial_proximity_interaction(cells, radius=20.0, n_perm=200, alpha=0.05, seed=42)
    pd.testing.assert_frame_equal(inter_df, res_repeat["interactions"])
    pd.testing.assert_frame_equal(dist_df, res_repeat["distances"])

    # Negative guards: NaN coordinate, NA phenotype, radius <= 0, n_perm=0
    bad_xy = cells.copy(); bad_xy.loc[0, "X_um"] = np.nan
    bad_ph = cells.copy(); bad_ph.loc[0, "phenotype_abbrev"] = np.nan
    for fn in [
        lambda: run_spatial_proximity_interaction(bad_xy, n_perm=50),
        lambda: run_spatial_proximity_interaction(bad_ph, n_perm=50),
        lambda: run_spatial_proximity_interaction(cells, radius=0.0, n_perm=50),
        lambda: run_spatial_proximity_interaction(cells, n_perm=0),
    ]:
        try:
            fn()
            raise AssertionError("Expected ValueError for invalid input")
        except ValueError:
            pass

    inter_df.to_csv(out_dir / "spatial_interaction_pairs.csv", index=False)
    dist_df.to_csv(out_dir / "nearest_neighbor_distances.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")

    n_co = int((inter_df["sig_state"] == "Co-occurrence").sum())
    n_av = int((inter_df["sig_state"] == "Avoidance").sum())
    payload = {
        "scope": "Real CyCIF FOV slice (Nirmal 2022, 420 cells across 2 FOVs; explicit n_perm=200 override, prod default=1000); verified node-label permutation spatial interaction, BH-FDR, NA/param guards, and complete params_used.",
        "checks": [
            f"interaction_pairs={len(inter_df)} (co_occurrence={n_co}, avoidance={n_av})",
            f"distance_pairs={len(dist_df)}, fovs_scored={pu['n_fovs_scored']}/{pu['n_fovs_input']}",
            "node_label_counts_and_edge_totals_conserved=true",
            "seed_reproducibility_and_negative_guards_verified=true",
            "params_used_with_versions_complete=true",
        ],
    }
    (out_dir / "checks.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
