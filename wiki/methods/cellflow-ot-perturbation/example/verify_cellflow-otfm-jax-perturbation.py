"""Verification driver with >=8 negative counterexamples for CellFlow (JAX CUDA + OTT-JAX)."""
from __future__ import annotations

import argparse
import inspect
import json
import math
import shutil
import sys
from pathlib import Path

import anndata as ad
import jax
import numpy as np
import pandas as pd
import scipy.sparse as sp


def _write_json(payload: dict, path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def _make_cellflow_adata(seed: int = 2026) -> tuple[ad.AnnData, dict[str, list[float]]]:
    rng = np.random.default_rng(seed)
    n_genes = 16
    genes = [f"G{i:02d}" for i in range(n_genes)]
    perts = ["ctrl", "DRUG_A", "DRUG_B", "DRUG_C", "DRUG_HELD"]
    emb_map = {
        "ctrl": [0.0, 0.0, 0.0, 0.0],
        "DRUG_A": [1.0, 0.0, 0.2, 0.0],
        "DRUG_B": [0.0, 1.0, 0.0, 0.2],
        "DRUG_C": [0.2, 0.0, 1.0, 0.0],
        "DRUG_HELD": [0.6, 0.6, 0.1, 0.1],
        "DRUG_UNSEEN": [0.1, 0.4, 0.8, 0.2],
    }
    rows, conds = [], []
    for i, p in enumerate(perts):
        n_c = 24 if p == "ctrl" else 16
        mat = rng.uniform(0.5, 2.0, size=(n_c, n_genes)).astype(np.float32)
        if p != "ctrl":
            s = (i - 1) * 3
            mat[:, s : min(s + 4, n_genes)] += 1.5
        rows.append(mat)
        conds.extend([p] * n_c)
    adata = ad.AnnData(
        X=sp.csr_matrix(np.vstack(rows)),
        obs=pd.DataFrame({"condition": conds, "cell_type": ["PBMC"] * len(conds)}, index=[f"CELL{i:03d}" for i in range(len(conds))]),
        var=pd.DataFrame(index=genes),
    )
    return adata, emb_map


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(Path(args.code)))
    from cellflow_otfm_jax_perturbation import OUTPUT_COLUMNS, run_cellflow_otfm_jax_perturbation

    adata, emb_map = _make_cellflow_adata(2026)
    split_cfg = {"train": ["ctrl", "DRUG_A", "DRUG_B", "DRUG_C"], "val": [], "test": ["DRUG_HELD"]}
    queries = ["DRUG_HELD", "DRUG_UNSEEN"]
    tmp = out_dir / "_neg_tests"
    tmp.mkdir(parents=True, exist_ok=True)

    res = run_cellflow_otfm_jax_perturbation(
        adata_input=adata,
        pert_embeddings=emb_map,
        query_perturbations=queries,
        out_dir=out_dir,
        custom_split=split_cfg,
        n_pcs=6,
        condition_embedding_dim=8,
        hidden_dims=(32, 32),
        decoder_dims=(32, 32),
        pool_dims=(16, 16),
        num_iterations=10,
        batch_size=16,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == len(queries) * adata.n_vars
    assert tbl["pred_mean"].apply(math.isfinite).all()
    assert np.allclose(tbl["delta_pred"], tbl["pred_mean"] - tbl["ctrl_mean"], atol=1e-10)
    held = tbl[tbl["perturbation"] == "DRUG_HELD"]
    assert held["obs_mean"].apply(math.isfinite).all()
    unseen = tbl[tbl["perturbation"] == "DRUG_UNSEEN"]
    assert unseen["obs_mean"].isna().all()

    # Test 1: Key/cell/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    shuf_emb = {k: emb_map[k] for k in reversed(list(emb_map.keys()))}
    res_shuf = run_cellflow_otfm_jax_perturbation(
        ad_shuf, shuf_emb, queries, tmp / "t1", custom_split=split_cfg,
        n_pcs=6, condition_embedding_dim=8, hidden_dims=(32, 32), decoder_dims=(32, 32),
        pool_dims=(16, 16), num_iterations=10, batch_size=16, seed=42,
    )
    assert list(tbl["gene"]) == list(res_shuf["table"]["gene"])
    assert np.allclose(tbl["ctrl_mean"], res_shuf["table"]["ctrl_mean"], atol=1e-6)
    assert np.allclose(tbl["pred_mean"], res_shuf["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 2: Dual-entry symmetry (AnnData vs .h5ad on disk)
    h5_p = tmp / "cf.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_cellflow_otfm_jax_perturbation(
        h5_p, emb_map, queries, tmp / "t2", custom_split=split_cfg,
        n_pcs=6, condition_embedding_dim=8, hidden_dims=(32, 32), decoder_dims=(32, 32),
        pool_dims=(16, 16), num_iterations=10, batch_size=16, seed=42,
    )
    assert np.allclose(tbl["pred_mean"], res_h5["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 3: Foreign query & missing ctrl rejected
    raised_q = False
    try:
        run_cellflow_otfm_jax_perturbation(adata, emb_map, ["UNKNOWN_DRUG"], tmp / "t3a", custom_split=split_cfg, n_pcs=6, num_iterations=2, batch_size=16)
    except ValueError:
        raised_q = True
    assert raised_q

    ad_nc = adata[adata.obs["condition"] != "ctrl"].copy()
    raised_nc = False
    try:
        run_cellflow_otfm_jax_perturbation(ad_nc, emb_map, ["DRUG_HELD"], tmp / "t3b", n_pcs=6, num_iterations=2, batch_size=16)
    except ValueError:
        raised_nc = True
    assert raised_nc

    # Test 4: Cross-arm leakage & duplicate query rejected
    raised_leak = False
    try:
        bad_sp = {"train": ["ctrl", "DRUG_A", "DRUG_HELD"], "val": [], "test": ["DRUG_HELD"]}
        run_cellflow_otfm_jax_perturbation(adata, emb_map, ["DRUG_HELD"], tmp / "t4a", custom_split=bad_sp, n_pcs=6, num_iterations=2, batch_size=16)
    except ValueError:
        raised_leak = True
    assert raised_leak

    raised_dup = False
    try:
        run_cellflow_otfm_jax_perturbation(adata, emb_map, ["DRUG_HELD", "DRUG_HELD"], tmp / "t4b", custom_split=split_cfg, n_pcs=6, num_iterations=2, batch_size=16)
    except ValueError:
        raised_dup = True
    assert raised_dup

    # Test 5: Dynamic non-colliding column names
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"condition": "drug_arm", "cell_type": "donor_ctx"})
    res_c5 = run_cellflow_otfm_jax_perturbation(
        ad_c5, emb_map, ["DRUG_HELD"], tmp / "t5", condition_col="drug_arm", cell_type_col="donor_ctx",
        custom_split=split_cfg, n_pcs=6, condition_embedding_dim=8, hidden_dims=(32, 32),
        decoder_dims=(32, 32), pool_dims=(16, 16), num_iterations=4, batch_size=16, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_vars

    # Test 6: Exact delta & std domain
    assert (tbl["pred_std"] >= 0.0).all()
    assert np.allclose(held["delta_obs"], held["obs_mean"] - held["ctrl_mean"], atol=1e-10)

    # Test 7: Production defaults preserved
    sig = inspect.signature(run_cellflow_otfm_jax_perturbation)
    assert sig.parameters["num_iterations"].default == 2000
    assert sig.parameters["n_pcs"].default == 50
    assert sig.parameters["batch_size"].default == 256
    assert sig.parameters["solver"].default == "otfm"
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero gene column handled cleanly & NaN rejected
    ad_z = adata.copy()
    Xz = ad_z.X.toarray()
    Xz[:, 15] = 0.0
    ad_z.X = sp.csr_matrix(Xz)
    res_z = run_cellflow_otfm_jax_perturbation(
        ad_z, emb_map, ["DRUG_HELD"], tmp / "t8a", custom_split=split_cfg,
        n_pcs=6, condition_embedding_dim=8, hidden_dims=(32, 32), decoder_dims=(32, 32),
        pool_dims=(16, 16), num_iterations=4, batch_size=16, seed=42,
    )
    assert res_z["table"]["pred_mean"].apply(math.isfinite).all()

    ad_nan = adata.copy()
    Xn = ad_nan.X.toarray()
    Xn[0, 0] = np.nan
    ad_nan.X = sp.csr_matrix(Xn)
    raised_nan = False
    try:
        run_cellflow_otfm_jax_perturbation(ad_nan, emb_map, ["DRUG_HELD"], tmp / "t8b", custom_split=split_cfg, n_pcs=6, num_iterations=2)
    except ValueError:
        raised_nan = True
    assert raised_nan

    shutil.rmtree(tmp, ignore_errors=True)

    jax_devs = [str(d) for d in jax.devices()]
    payload = {
        "scope": "Native CellFlow (cellflow-tools + JAX CUDA 12.6 + OTT-JAX 0.6.0) optimal transport flow matching perturbation prediction with 8-item negative counterexample matrix.",
        "checks": [
            f"n_rows={len(tbl)}_queries={len(queries)}_heldout_obs_finite=true",
            f"cuda={res['params']['cuda_available']}_jax_device={res['params']['device_used']}",
            f"cellflow_version={res['params']['cellflow_version']}_jax_version={res['params']['jax_version']}_ott_version={res['params']['ott_jax_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_query_and_missing_ctrl_rejected=PASS",
            "counterexample_4_cross_arm_leakage_and_dup_query_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_delta_and_std_domain=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_zero_gene_and_nan_rejected=PASS",
        ],
        "environment": {
            "platform": "Linux-WSL2-on-Windows",
            "python_version": sys.version.splitlines()[0],
            "jax_version": jax.__version__,
            "jax_devices": jax_devs,
            "cuda_available": bool(res["params"]["cuda_available"]),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("CELLFLOW_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
