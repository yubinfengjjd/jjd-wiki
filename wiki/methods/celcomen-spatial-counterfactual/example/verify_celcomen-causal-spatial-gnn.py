"""Verification driver with >=8 negative counterexamples for Celcomen spatial counterfactual GNN."""
from __future__ import annotations

import argparse
import inspect
import json
import math
import shutil
import sys
from pathlib import Path

import anndata as ad
import numpy as np
import pandas as pd
import scipy.sparse as sp
import torch


def _write_json(payload: dict, path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def _make_spatial_tissue_adata(seed: int = 2026) -> ad.AnnData:
    """Create a realistic 10x10 3-niche spatial tissue slice (Tumor_Core, CAF_Stroma, T_Cell_Border)."""
    rng = np.random.default_rng(seed)
    nx, ny = 10, 10
    gx, gy = np.meshgrid(np.linspace(0.0, 180.0, nx), np.linspace(0.0, 180.0, ny))
    coords = np.column_stack([gx.ravel(), gy.ravel()]).astype(np.float32)
    n_spots = coords.shape[0]

    genes = [
        "CXCL12", "CXCR4", "TGFB1", "TGFBR1",
        "CCL2", "CCR2", "VEGFA", "KDR",
        "CD274", "PDCD1", "SPP1", "CD44",
    ]
    n_genes = len(genes)

    # Assign 3 clear anatomical niches along tissue coordinates
    cell_types = []
    for x, y in coords:
        r = math.hypot(x - 60.0, y - 90.0)
        if r < 48.0:
            cell_types.append("Tumor_Core")
        elif x < 125.0:
            cell_types.append("CAF_Stroma")
        else:
            cell_types.append("T_Cell_Border")

    X = rng.uniform(0.3, 1.0, size=(n_spots, n_genes)).astype(np.float32)
    for i, ct in enumerate(cell_types):
        if ct == "CAF_Stroma":
            X[i, 0] += 3.2  # CXCL12 high in CAF
            X[i, 2] += 2.6  # TGFB1 high in CAF
            X[i, 10] += 1.8  # SPP1
        elif ct == "T_Cell_Border":
            X[i, 1] += 2.9  # CXCR4 high in T cells
            X[i, 5] += 2.2  # CCR2
            X[i, 9] += 2.4  # PDCD1
            X[i, 11] += 2.0  # CD44
        elif ct == "Tumor_Core":
            X[i, 4] += 2.4  # CCL2
            X[i, 6] += 2.8  # VEGFA
            X[i, 8] += 2.5  # CD274
            X[i, 3] += 1.9  # TGFBR1

    adata = ad.AnnData(
        X=sp.csr_matrix(X),
        obs=pd.DataFrame(
            {"cell_type": cell_types, "sample": ["SLICE_01"] * n_spots},
            index=[f"SPOT_{i:03d}" for i in range(n_spots)],
        ),
        var=pd.DataFrame(index=genes),
    )
    adata.obsm["spatial"] = coords
    return adata


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(Path(args.code)))
    from celcomen_causal_spatial_gnn import OUTPUT_COLUMNS, run_celcomen_causal_spatial_gnn

    adata = _make_spatial_tissue_adata(2026)
    lr_pairs = [
        ("CXCL12", "CXCR4"),
        ("TGFB1", "TGFBR1"),
        ("CCL2", "CCR2"),
        ("SPP1", "CD44"),
    ]
    tmp = out_dir / "_neg_tests"
    tmp.mkdir(parents=True, exist_ok=True)

    # Primary GPU run with small verification epochs (decoupled from production defaults)
    res = run_celcomen_causal_spatial_gnn(
        adata_input=adata,
        ko_gene="CXCL12",
        out_dir=out_dir,
        source_cell_type="CAF_Stroma",
        lr_pairs=lr_pairs,
        n_neighbors=6,
        neighbor_distance=35.0,
        train_epochs=12,
        sim_epochs=12,
        n_perm=50,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == adata.n_obs * len(lr_pairs)
    for col in ("spatial_x", "spatial_y", "baseline_score", "perturbed_score", "delta_score", "p_adj"):
        assert tbl[col].apply(math.isfinite).all(), f"Non-finite in {col}"
    assert np.allclose(
        tbl["delta_score"].to_numpy(),
        tbl["perturbed_score"].to_numpy() - tbl["baseline_score"].to_numpy(),
        atol=1e-10,
    )
    assert ((tbl["p_adj"] >= 0.0) & (tbl["p_adj"] <= 1.0)).all()
    cxcl_rows = tbl[tbl["feature_or_lr"] == "CXCL12_CXCR4"]
    assert float(cxcl_rows["delta_score"].mean()) < 0.0, "KO_CXCL12 should reduce CXCL12_CXCR4 paracrine score"

    # Test 1: Key/spot/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    res_shuf = run_celcomen_causal_spatial_gnn(
        ad_shuf, "CXCL12", tmp / "t1", source_cell_type="CAF_Stroma", lr_pairs=lr_pairs,
        n_neighbors=6, neighbor_distance=35.0, train_epochs=12, sim_epochs=12, n_perm=50, seed=42,
    )
    assert list(tbl["spot_or_cell_id"]) == list(res_shuf["table"]["spot_or_cell_id"])
    assert np.allclose(tbl["baseline_score"].to_numpy(), res_shuf["table"]["baseline_score"].to_numpy(), atol=1e-6)
    assert np.allclose(tbl["delta_score"].to_numpy(), res_shuf["table"]["delta_score"].to_numpy(), atol=1e-4, rtol=1e-3)

    # Test 2: Dual-entry symmetry (in-memory AnnData vs .h5ad on disk)
    h5_p = tmp / "tissue.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_celcomen_causal_spatial_gnn(
        h5_p, "CXCL12", tmp / "t2", source_cell_type="CAF_Stroma", lr_pairs=lr_pairs,
        n_neighbors=6, neighbor_distance=35.0, train_epochs=12, sim_epochs=12, n_perm=50, seed=42,
    )
    assert np.allclose(tbl["delta_score"].to_numpy(), res_h5["table"]["delta_score"].to_numpy(), atol=1e-4, rtol=1e-3)

    # Test 3: Foreign KO gene & unknown source_cell_type rejected
    for bad_kwargs in [
        {"ko_gene": "NONEXISTENT_GENE", "source_cell_type": "CAF_Stroma"},
        {"ko_gene": "CXCL12", "source_cell_type": "NONEXISTENT_NICHE"},
        {"ko_gene": "CXCL12", "lr_pairs": [("CXCL12", "FAKE_REC")]},
    ]:
        raised = False
        try:
            run_celcomen_causal_spatial_gnn(
                adata, out_dir=tmp / "t3", train_epochs=2, sim_epochs=2, n_perm=10, **bad_kwargs
            )
        except ValueError:
            raised = True
        assert raised, f"Expected ValueError for {bad_kwargs}"

    # Test 4: Duplicate spot IDs & missing spatial obsm rejected
    ad_dup = adata.copy()
    ad_dup.obs_names = pd.Index(["DUP"] * ad_dup.n_obs)
    raised_dup = False
    try:
        run_celcomen_causal_spatial_gnn(ad_dup, "CXCL12", tmp / "t4a", train_epochs=2, sim_epochs=2, n_perm=10)
    except ValueError:
        raised_dup = True
    assert raised_dup

    ad_nosp = adata.copy()
    del ad_nosp.obsm["spatial"]
    raised_nosp = False
    try:
        run_celcomen_causal_spatial_gnn(ad_nosp, "CXCL12", tmp / "t4b", train_epochs=2, sim_epochs=2, n_perm=10)
    except ValueError:
        raised_nosp = True
    assert raised_nosp

    # Test 5: Dynamic non-colliding custom column names (cell_type_col, sample_col, spatial_key)
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"cell_type": "niche_label", "sample": "slide_id"})
    ad_c5.obsm["X_tissue_xy"] = ad_c5.obsm.pop("spatial")
    res_c5 = run_celcomen_causal_spatial_gnn(
        ad_c5, "CXCL12", tmp / "t5", source_cell_type="CAF_Stroma", lr_pairs=lr_pairs[:2],
        cell_type_col="niche_label", sample_col="slide_id", spatial_key="X_tissue_xy",
        n_neighbors=6, neighbor_distance=35.0, train_epochs=4, sim_epochs=4, n_perm=20, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_obs * 2

    # Test 6: Exact mathematical domain guards (delta identity, p_adj in [0,1], non-negative scores)
    assert (tbl["baseline_score"] >= 0.0).all()
    assert (tbl["perturbed_score"] >= 0.0).all()
    assert np.allclose(tbl["delta_score"], tbl["perturbed_score"] - tbl["baseline_score"], atol=1e-12)

    # Test 7: Production defaults preserved (decoupled from small verification args)
    sig = inspect.signature(run_celcomen_causal_spatial_gnn)
    assert sig.parameters["train_epochs"].default == 200
    assert sig.parameters["sim_epochs"].default == 50
    assert sig.parameters["n_neighbors"].default == 6
    assert sig.parameters["n_perm"].default == 100
    assert sig.parameters["seed"].default == 42

    # Test 8: NaN expression / negative expression / zero-norm spot fail-fast
    for bad_val in (np.nan, -1.0):
        ad_bad = adata.copy()
        Xb = ad_bad.X.toarray()
        Xb[0, 0] = bad_val
        ad_bad.X = sp.csr_matrix(Xb)
        raised_b = False
        try:
            run_celcomen_causal_spatial_gnn(ad_bad, "CXCL12", tmp / "t8", train_epochs=2, sim_epochs=2, n_perm=10)
        except ValueError:
            raised_b = True
        assert raised_b

    ad_zspot = adata.copy()
    Xz = ad_zspot.X.toarray()
    Xz[0, :] = 0.0
    ad_zspot.X = sp.csr_matrix(Xz)
    raised_z = False
    try:
        run_celcomen_causal_spatial_gnn(ad_zspot, "CXCL12", tmp / "t8z", train_epochs=2, sim_epochs=2, n_perm=10)
    except ValueError:
        raised_z = True
    assert raised_z

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native Celcomen 0.0.2 (PyTorch/PyG CUDA) causal spatial GNN + simcomen counterfactual knockout with 8-item negative counterexample matrix.",
        "checks": [
            f"n_rows={len(tbl)}_n_spots={adata.n_obs}_lr_pairs={len(lr_pairs)}_cxcl12_mean_delta={float(cxcl_rows['delta_score'].mean()):.6f}",
            f"cuda={torch.cuda.is_available()}_device={res['params']['device_used']}",
            f"celcomen_version={res['params']['celcomen_version']}_pyg_version={res['params']['torch_geometric_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_ko_and_niche_rejected=PASS",
            "counterexample_4_dup_spots_and_missing_spatial_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_delta_and_padj_domain=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_nan_negative_and_zero_spot_rejected=PASS",
        ],
        "environment": {
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("CELCOMEN_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
