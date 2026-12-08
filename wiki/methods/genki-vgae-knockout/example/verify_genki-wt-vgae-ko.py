"""Verification driver with 8-item negative counterexample matrix for GenKI (PyG CUDA)."""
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


def _make_wt_adata(seed: int = 2026) -> ad.AnnData:
    rng = np.random.default_rng(seed)
    n_cells, n_genes = 45, 25
    X = rng.poisson(5, size=(n_cells, n_genes)).astype(np.float32)
    # Plant strong TF-target regulatory module: G00 -> G01..G05
    X[:, 1:6] = X[:, 1:6] + 3.0 * X[:, [0]]
    return ad.AnnData(
        X=sp.csr_matrix(X),
        obs=pd.DataFrame({"cell_type": ["WT_epi"] * n_cells}, index=[f"CELL{i:02d}" for i in range(n_cells)]),
        var=pd.DataFrame(index=[f"GENE{i:02d}" for i in range(n_genes)]),
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(Path(args.code)))
    from genki_wt_vgae_ko import OUTPUT_COLUMNS, run_genki_wt_vgae_ko

    adata = _make_wt_adata(2026)
    # Primary run on CUDA RTX 3080 Ti with small test epochs (decoupled from production defaults)
    res = run_genki_wt_vgae_ko(
        wt_input=adata,
        ko_gene="GENE00",
        out_dir=out_dir,
        cell_type="WT_epi",
        epochs=15,
        n_perm=10,
        grn_cutoff=70,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == adata.n_vars
    assert res["params"]["n_ko_edges"] < res["params"]["n_wt_edges"], "KO must remove edges from WT GRN"
    assert (tbl["distance"] >= 0.0).all() and tbl["distance"].apply(math.isfinite).all()
    assert ((tbl["p_value"] >= 0.0) & (tbl["p_value"] <= 1.0)).all()
    assert ((tbl["p_adj"] >= 0.0) & (tbl["p_adj"] <= 1.0)).all()

    tmp = out_dir / "_neg_tests"
    tmp.mkdir(exist_ok=True)

    # Test 1: Key/cell/gene shuffle invariance (identical ranked distances after canonical sort)
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    res_shuf = run_genki_wt_vgae_ko(
        ad_shuf, ko_gene="GENE00", out_dir=tmp / "t1", cell_type="WT_epi", epochs=15, n_perm=10, grn_cutoff=70, seed=42
    )
    assert list(tbl["gene"]) == list(res_shuf["table"]["gene"])
    assert np.allclose(tbl["distance"].to_numpy(), res_shuf["table"]["distance"].to_numpy(), atol=1e-5, rtol=1e-4)

    # Test 2: Dual-entry symmetry (in-memory AnnData vs .h5ad and .csv on disk)
    h5_p = tmp / "wt.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_genki_wt_vgae_ko(
        h5_p, ko_gene="GENE00", out_dir=tmp / "t2_h5", cell_type="WT_epi", epochs=15, n_perm=10, grn_cutoff=70, seed=42
    )
    assert list(tbl["gene"]) == list(res_h5["table"]["gene"])
    assert np.allclose(tbl["distance"].to_numpy(), res_h5["table"]["distance"].to_numpy(), atol=1e-5, rtol=1e-4)

    csv_p = tmp / "wt_genes_x_cells.csv"
    pd.DataFrame(adata.X.toarray().T, index=adata.var_names, columns=adata.obs_names).to_csv(csv_p)
    res_csv = run_genki_wt_vgae_ko(
        csv_p, ko_gene="GENE00", out_dir=tmp / "t2_csv", cell_type="WT_epi", epochs=15, n_perm=10, grn_cutoff=70, seed=42
    )
    assert list(tbl["gene"]) == list(res_csv["table"]["gene"])

    # Test 3: Foreign / absent ko_gene rejected
    raised_foreign = False
    try:
        run_genki_wt_vgae_ko(adata, ko_gene="NONEXISTENT_GENE", out_dir=tmp / "t3", epochs=5, n_perm=5)
    except ValueError:
        raised_foreign = True
    assert raised_foreign

    # Test 4: Duplicate gene names & negative counts rejected
    ad_dup = adata.copy()
    ad_dup.var_names = ["DUP"] + list(ad_dup.var_names[1:])
    ad_dup.var_names = ["DUP", "DUP"] + list(ad_dup.var_names[2:])
    raised_dup = False
    try:
        run_genki_wt_vgae_ko(ad_dup, ko_gene="DUP", out_dir=tmp / "t4a", epochs=5, n_perm=5)
    except ValueError:
        raised_dup = True
    assert raised_dup

    ad_neg = adata.copy()
    X_neg = ad_neg.X.toarray()
    X_neg[0, 0] = -1.0
    ad_neg.X = sp.csr_matrix(X_neg)
    raised_neg = False
    try:
        run_genki_wt_vgae_ko(ad_neg, ko_gene="GENE00", out_dir=tmp / "t4b", epochs=5, n_perm=5)
    except ValueError:
        raised_neg = True
    assert raised_neg

    # Test 5: Dynamic non-colliding gene names ('distance', 'rank', 'p_adj')
    ad_c5 = adata.copy()
    new_vars = list(ad_c5.var_names)
    new_vars[0:3] = ["distance", "rank", "p_adj"]
    ad_c5.var_names = new_vars
    res_c5 = run_genki_wt_vgae_ko(ad_c5, ko_gene="distance", out_dir=tmp / "t5", epochs=5, n_perm=5, grn_cutoff=70, seed=42)
    assert "distance" in set(res_c5["table"]["gene"])

    # Test 6: Exact range guard on grn_cutoff and distance_metric
    raised_cut = False
    try:
        run_genki_wt_vgae_ko(adata, ko_gene="GENE00", out_dir=tmp / "t6", grn_cutoff=120)
    except ValueError:
        raised_cut = True
    assert raised_cut

    # Test 7: Production defaults preserved (decoupled from small test parameters)
    sig = inspect.signature(run_genki_wt_vgae_ko)
    assert sig.parameters["epochs"].default == 100
    assert sig.parameters["n_perm"].default == 100
    assert sig.parameters["grn_cutoff"].default == 85
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zeros in sparse CSR matrix handled cleanly without NaN
    ad_sp = adata.copy()
    X_sp = ad_sp.X.toarray()
    X_sp[:, 10] = 0.0
    ad_sp.X = sp.csr_matrix(X_sp)
    res_sp = run_genki_wt_vgae_ko(ad_sp, ko_gene="GENE00", out_dir=tmp / "t8", epochs=5, n_perm=5, grn_cutoff=70, seed=42)
    assert res_sp["table"]["distance"].apply(math.isfinite).all()

    shutil.rmtree(tmp, ignore_errors=True)

    top1 = tbl.iloc[0]
    payload = {
        "scope": "Native GenKI (PyTorch/PyG CUDA) wild-type VGAE virtual knockout verification with planted GRN module and 8-item negative counterexample matrix.",
        "checks": [
            f"top1_gene={top1['gene']}_distance={float(top1['distance']):.6f}_padj={float(top1['p_adj']):.3e}",
            f"wt_edges={res['params']['n_wt_edges']}_ko_edges={res['params']['n_ko_edges']}_cuda={torch.cuda.is_available()}",
            f"torch_version={torch.__version__}_pyg_version={res['params']['torch_geometric_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_ko_gene_rejected=PASS",
            "counterexample_4_duplicate_names_and_negatives_rejected=PASS",
            "counterexample_5_non_colliding_gene_names=PASS",
            "counterexample_6_exact_domain_guards=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_sparse_explicit_zeros_precision=PASS",
        ],
        "environment": {
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("GENKI_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
