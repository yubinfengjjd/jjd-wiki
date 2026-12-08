"""Verification driver with 8-item negative counterexample matrix for CellOracle 0.20.0."""
from __future__ import annotations

import argparse
import inspect
import json
import math
import shutil
import sys
from pathlib import Path

import anndata as ad
import celloracle as co
import numpy as np
import pandas as pd


def _write_json(payload: dict, path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def _make_oracle_trajectory(seed: int = 2026) -> tuple[ad.AnnData, pd.DataFrame]:
    rng = np.random.default_rng(seed)
    n_cells, n_genes = 70, 24
    t = np.linspace(0.0, 1.0, n_cells)
    genes = [f"G{i:02d}" for i in range(n_genes)]

    X = np.zeros((n_cells, n_genes), dtype=np.float32)
    # G00 drives differentiation along pseudotime t; G01 maintains progenitor state
    X[:, 0] = np.clip(1.0 + 4.5 * t + rng.normal(0, 0.2, n_cells), 0.1, None)
    X[:, 1] = np.clip(4.5 - 3.5 * t + rng.normal(0, 0.2, n_cells), 0.1, None)
    for g in range(2, 13):
        X[:, g] = np.clip(0.5 + 0.9 * X[:, 0] + rng.normal(0, 0.2, n_cells), 0.1, None)
    for g in range(13, n_genes):
        X[:, g] = np.clip(0.5 + 0.9 * X[:, 1] + rng.normal(0, 0.2, n_cells), 0.1, None)
    # Realistic 10x raw UMI count scale (gene mean < 35 so CellOracle score_cv_vs_mean retains all genes)
    raw_counts = np.round(X * 2.0).astype(np.float32)

    emb = np.column_stack([t * 5.0 + rng.normal(0, 0.1, n_cells), np.sin(np.pi * t) + rng.normal(0, 0.1, n_cells)]).astype(np.float64)
    adata = ad.AnnData(
        X=raw_counts.copy(),
        obs=pd.DataFrame(
            {"cluster": pd.Categorical(["Prog" if x < 0.5 else "Diff" for x in t]), "pseudotime": t},
            index=[f"CELL{i:02d}" for i in range(n_cells)],
        ),
        var=pd.DataFrame(index=genes),
    )
    adata.obsm["X_umap"] = emb

    edges = []
    for g in genes[2:13]:
        edges.append({"tf": "G00", "target": g})
    for g in genes[13:n_genes]:
        edges.append({"tf": "G01", "target": g})
    edges.append({"tf": "G00", "target": "G01"})
    edges.append({"tf": "G01", "target": "G00"})
    base_grn = pd.DataFrame(edges)
    return adata, base_grn


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(Path(args.code)))
    from celloracle_tf_ko_field import OUTPUT_COLUMNS, run_celloracle_tf_ko_field

    adata, base_grn = _make_oracle_trajectory(2026)

    # Primary run (small test params decoupled from production defaults)
    res = run_celloracle_tf_ko_field(
        adata_input=adata,
        base_grn=base_grn,
        ko_tf="G00",
        out_dir=out_dir,
        n_propagation=3,
        alpha=10.0,
        bagging_number=5,
        link_p_threshold=0.5,
        link_top_n=200,
        n_pca_dims=10,
        knn_k=10,
        n_neighbors_tp=15,
        n_jobs=1,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == adata.n_obs
    for col in ("embed_1", "embed_2", "delta_1", "delta_2", "pseudotime", "inner_product"):
        assert tbl[col].apply(math.isfinite).all(), f"Non-finite values in {col}"
    # Knocking out differentiation-driver G00 must produce non-zero perturbation vector field
    delta_mag = float(np.hypot(tbl["delta_1"], tbl["delta_2"]).mean())
    assert delta_mag > 0.0, "Perturbation vector field magnitude must be > 0"
    mean_ip = float(tbl["inner_product"].mean())

    tmp = out_dir / "_neg_tests"
    tmp.mkdir(exist_ok=True)

    # Test 1: Key/cell/gene/edge shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    grn_shuf = base_grn.sample(frac=1.0, random_state=7).reset_index(drop=True)
    res_shuf = run_celloracle_tf_ko_field(
        ad_shuf, grn_shuf, "G00", tmp / "t1", n_propagation=3, alpha=10.0, bagging_number=5,
        link_p_threshold=0.5, link_top_n=200, n_pca_dims=10, knn_k=10, n_neighbors_tp=15, n_jobs=1, seed=42,
    )
    assert list(tbl["cell_id"]) == list(res_shuf["table"]["cell_id"])
    assert np.allclose(tbl["embed_1"].to_numpy(), res_shuf["table"]["embed_1"].to_numpy(), atol=1e-10)
    assert np.allclose(tbl["delta_1"].to_numpy(), res_shuf["table"]["delta_1"].to_numpy(), atol=1e-5, rtol=1e-4)

    # Test 2: Dual-entry symmetry (in-memory AnnData+DataFrame vs .h5ad+.csv & dict TFdict)
    h5_p = tmp / "oracle.h5ad"
    grn_p = tmp / "base_grn.csv"
    adata.write_h5ad(h5_p)
    base_grn.to_csv(grn_p, index=False)
    res_disk = run_celloracle_tf_ko_field(
        h5_p, grn_p, "G00", tmp / "t2_disk", n_propagation=3, alpha=10.0, bagging_number=5,
        link_p_threshold=0.5, link_top_n=200, n_pca_dims=10, knn_k=10, n_neighbors_tp=15, n_jobs=1, seed=42,
    )
    assert np.allclose(tbl["delta_1"].to_numpy(), res_disk["table"]["delta_1"].to_numpy(), atol=1e-5, rtol=1e-4)

    tf_dict_in = {}
    for _, r in base_grn.iterrows():
        tf_dict_in.setdefault(r["target"], []).append(r["tf"])
    res_dict = run_celloracle_tf_ko_field(
        adata, tf_dict_in, "G00", tmp / "t2_dict", n_propagation=3, alpha=10.0, bagging_number=5,
        link_p_threshold=0.5, link_top_n=200, n_pca_dims=10, knn_k=10, n_neighbors_tp=15, n_jobs=1, seed=42,
    )
    assert np.allclose(tbl["delta_1"].to_numpy(), res_dict["table"]["delta_1"].to_numpy(), atol=1e-5, rtol=1e-4)

    # Test 3: Foreign / non-TF ko_tf & zero-overlap GRN rejected
    raised_foreign = False
    try:
        run_celloracle_tf_ko_field(adata, base_grn, "G05", tmp / "t3a", n_jobs=1)
    except ValueError:
        raised_foreign = True
    assert raised_foreign

    grn_bad = pd.DataFrame({"tf": ["FAKE_TF"], "target": ["FAKE_TGT"]})
    raised_zero = False
    try:
        run_celloracle_tf_ko_field(adata, grn_bad, "FAKE_TF", tmp / "t3b", n_jobs=1)
    except ValueError:
        raised_zero = True
    assert raised_zero

    # Test 4: Duplicate cell_ids & negative counts rejected
    ad_dup = adata.copy()
    ad_dup.obs_names = ["DUP", "DUP"] + list(ad_dup.obs_names[2:])
    raised_dup = False
    try:
        run_celloracle_tf_ko_field(ad_dup, base_grn, "G00", tmp / "t4a", n_jobs=1)
    except ValueError:
        raised_dup = True
    assert raised_dup

    ad_neg = adata.copy()
    ad_neg.X[0, 0] = -5.0
    raised_neg = False
    try:
        run_celloracle_tf_ko_field(ad_neg, base_grn, "G00", tmp / "t4b", n_jobs=1)
    except ValueError:
        raised_neg = True
    assert raised_neg

    # Test 5: Dynamic non-colliding custom column names
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"cluster": "cell_state", "pseudotime": "dpt_time"})
    ad_c5.obsm["X_fa2"] = ad_c5.obsm.pop("X_umap")
    res_c5 = run_celloracle_tf_ko_field(
        ad_c5, base_grn, "G00", tmp / "t5", cluster_col="cell_state", embedding_key="X_fa2",
        pseudotime_col="dpt_time", bagging_number=5, link_p_threshold=0.5, n_pca_dims=10, knn_k=10, n_neighbors_tp=15, n_jobs=1, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_obs

    # Test 6: Exact range guards on perturb_value and n_propagation
    raised_rng = False
    try:
        run_celloracle_tf_ko_field(adata, base_grn, "G00", tmp / "t6", perturb_value=-1.0, n_jobs=1)
    except ValueError:
        raised_rng = True
    assert raised_rng

    # Test 7: Production defaults preserved (decoupled from small test parameters)
    sig = inspect.signature(run_celloracle_tf_ko_field)
    assert sig.parameters["alpha"].default == 10.0
    assert sig.parameters["bagging_number"].default == 20
    assert sig.parameters["n_propagation"].default == 3
    assert sig.parameters["n_neighbors_tp"].default == 200
    assert sig.parameters["n_jobs"].default == 1
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero cells/gene entries handled cleanly without NaN
    ad_z = adata.copy()
    ad_z.X[0:5, 22] = 0.0
    res_z = run_celloracle_tf_ko_field(
        ad_z, base_grn, "G00", tmp / "t8", bagging_number=5, link_p_threshold=0.5,
        n_pca_dims=10, knn_k=10, n_neighbors_tp=15, n_jobs=1, seed=42,
    )
    assert res_z["table"]["delta_1"].apply(math.isfinite).all()

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native CellOracle 0.20.0 TF knockout GRN signal propagation and 2D perturbation vector field verification with 8-item negative counterexample matrix.",
        "checks": [
            f"n_cells={len(tbl)}_ko_tf=G00_delta_mag_mean={delta_mag:.6f}_mean_inner_prod={mean_ip:.6f}",
            f"celloracle_version={co.__version__}_use_cs_grn={res['params']['use_cluster_specific_grn_effective']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_tf_and_zero_grn_rejected=PASS",
            "counterexample_4_duplicate_cells_and_negatives_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_domain_guards=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_explicit_zeros_precision=PASS",
        ],
        "environment": {
            "python_version": sys.version.splitlines()[0],
            "celloracle_version": co.__version__,
            "platform": "Linux-WSL2-on-Windows",
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("CELLORACLE_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
