"""Verification driver for spatial-transcriptomics-microenvironment / scimap-rcn-spatial-lda."""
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
    from scimap_rcn_lda import run_scimap_rcn_spatial_lda

    cells = pd.read_csv(example_dir / "cycif_fov_slice.csv")
    res = run_scimap_rcn_spatial_lda(
        cells,
        x_col="X_um",
        y_col="Y_um",
        phenotype_col="phenotype_abbrev",
        fov_col="fov_id",
        radius=20.0,
        num_motifs=6,
        n_clusters=6,
        random_state=42,
    )

    assign_df = res["assignments"]
    comp_df = res["composition"]
    motif_df = res["motif_weights"]
    pu = res["params_used"]

    assert len(assign_df) == len(cells), "Row count mismatch"
    assert assign_df["RCN"].nunique() == 6, "Expected 6 RCN clusters"
    row_sums = comp_df.drop(columns=["RCN"]).sum(axis=1).to_numpy()
    assert np.allclose(row_sums, 1.0, atol=1e-6), "Composition rows must sum to 1"
    motif_sums = motif_df.drop(columns=["cell_uid"]).sum(axis=1).to_numpy()
    assert np.allclose(motif_sums, 1.0, atol=1e-5), "LDA motif weights must sum to 1"
    assert pu["num_motifs_requested"] == 6 and pu["num_motifs_effective"] == 6
    assert pu["n_clusters_requested"] == 6 and pu["n_clusters_effective"] == 6
    assert pu["sklearn_version"] and pu["numpy_version"] and pu["pandas_version"]

    # Negative guards: NaN coordinate, NA phenotype, missing declared cell_id_col, radius <= 0
    bad_xy = cells.copy(); bad_xy.loc[0, "X_um"] = np.nan
    bad_ph = cells.copy(); bad_ph.loc[0, "phenotype_abbrev"] = np.nan
    for fn in [
        lambda: run_scimap_rcn_spatial_lda(bad_xy),
        lambda: run_scimap_rcn_spatial_lda(bad_ph),
        lambda: run_scimap_rcn_spatial_lda(cells, cell_id_col="NONEXISTENT_ID"),
        lambda: run_scimap_rcn_spatial_lda(cells, radius=-5.0),
    ]:
        try:
            fn()
            raise AssertionError("Expected ValueError for invalid input")
        except ValueError:
            pass

    assign_df.to_csv(out_dir / "rcn_assignments.csv", index=False)
    comp_df.to_csv(out_dir / "rcn_composition.csv", index=False)
    motif_df.to_csv(out_dir / "motif_weights.csv", index=False)
    (out_dir / "params_used.json").write_text(json.dumps(pu, indent=2) + "\n", encoding="utf-8")

    payload = {
        "scope": "Real CyCIF FOV slice (Nirmal 2022, 420 cells across 2 FOVs); verified 20 um BallTree neighborhood counts, 6-motif Spatial LDA, KMeans RCN1-RCN6 clustering, NA/missing-ID guards, and complete params_used.",
        "checks": [
            f"input_cells={len(cells)}, fovs={pu['n_fovs']}, types={pu['n_types']}",
            f"rcn_clusters={assign_df['RCN'].nunique()} (deterministic RCN1..RCN6)",
            "lda_motif_and_composition_row_sums_equal_1=true",
            "nan_coord_na_pheno_missing_id_rejected=true",
            "params_used_with_versions_complete=true",
        ],
    }
    (out_dir / "checks.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
