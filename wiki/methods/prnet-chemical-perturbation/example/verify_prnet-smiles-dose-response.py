"""Verification driver with >=8 negative counterexamples for PRnet chemical perturbation model."""
from __future__ import annotations

import argparse
import inspect
import json
import math
import os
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


def _make_chem_adata(seed: int = 2026) -> ad.AnnData:
    rng = np.random.default_rng(seed)
    n_genes = 20
    genes = [f"G{i:02d}" for i in range(n_genes)]
    drugs = [
        ("ctrl", "O", 0.0, None),
        ("Aspirin_10uM", "CC(=O)OC1=CC=CC=C1C(=O)O", 10.0, slice(0, 5)),
        ("Caffeine_10uM", "CN1C=NC2=C1C(=O)N(C(=O)N2C)C", 10.0, slice(5, 10)),
        ("Ibuprofen_100uM", "CC(C)CC1=CC=C(C=C1)C(C)C(=O)O", 100.0, slice(10, 15)),
        ("Acetaminophen_50uM", "CC(=O)NC1=CC=C(O)C=C1", 50.0, slice(15, 20)),
    ]
    rows, conds, smis, doses = [], [], [], []
    for name, smi, dose, sl in drugs:
        mat = rng.uniform(0.5, 2.0, size=(16, n_genes)).astype(np.float32)
        if sl is not None:
            mat[:, sl] += 1.5
        rows.append(mat)
        conds.extend([name] * 16)
        smis.extend([smi] * 16)
        doses.extend([dose] * 16)
    return ad.AnnData(
        X=sp.csr_matrix(np.vstack(rows)),
        obs=pd.DataFrame(
            {"condition": conds, "SMILES": smis, "dose": doses, "cell_type": ["A549"] * len(conds)},
            index=[f"CELL{i:03d}" for i in range(len(conds))],
        ),
        var=pd.DataFrame(index=genes),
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
    from prnet_smiles_dose_response import OUTPUT_COLUMNS, run_prnet_smiles_dose_response

    adata = _make_chem_adata(2026)
    split_cfg = {
        "train": ["ctrl", "Aspirin_10uM", "Caffeine_10uM", "Ibuprofen_100uM"],
        "val": [],
        "test": ["Acetaminophen_50uM"],
    }
    queries = [
        {"perturbation": "Acetaminophen_50uM", "SMILES": "CC(=O)NC1=CC=C(O)C=C1", "dose": 50.0, "cell_type": "A549"},
        {"perturbation": "Metformin_unseen_25uM", "SMILES": "CN(C)C(=N)NC(=N)N", "dose": 25.0, "cell_type": "A549"},
    ]
    tmp = out_dir / "_neg_tests"
    tmp.mkdir(parents=True, exist_ok=True)

    res = run_prnet_smiles_dose_response(
        adata_input=adata,
        query_drugs=queries,
        out_dir=out_dir,
        custom_split=split_cfg,
        hidden_layer_sizes=(32,),
        z_dimension=8,
        adaptor_layer_sizes=(32,),
        comb_dimension=8,
        n_epochs=5,
        batch_size=16,
        n_mc_samples=4,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == len(queries) * adata.n_vars
    assert tbl["pred_mean"].apply(math.isfinite).all()
    assert tbl["delta_pred"].apply(math.isfinite).all()
    assert np.allclose(tbl["delta_pred"], tbl["pred_mean"] - tbl["ctrl_mean"], atol=1e-10)
    held = tbl[tbl["perturbation"] == "Acetaminophen_50uM"]
    assert held["obs_mean"].apply(math.isfinite).all()
    unseen = tbl[tbl["perturbation"] == "Metformin_unseen_25uM"]
    assert unseen["obs_mean"].isna().all()

    # Test 1: Key/cell/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    res_shuf = run_prnet_smiles_dose_response(
        ad_shuf, queries, tmp / "t1", custom_split=split_cfg,
        hidden_layer_sizes=(32,), z_dimension=8, adaptor_layer_sizes=(32,), comb_dimension=8,
        n_epochs=5, batch_size=16, n_mc_samples=4, seed=42,
    )
    assert list(tbl["gene"]) == list(res_shuf["table"]["gene"])
    assert np.allclose(tbl["ctrl_mean"], res_shuf["table"]["ctrl_mean"], atol=1e-6)
    assert np.allclose(tbl["pred_mean"], res_shuf["table"]["pred_mean"], atol=1e-4, rtol=1e-3)

    # Test 2: Dual-entry symmetry (AnnData vs .h5ad on disk)
    h5_p = tmp / "chem.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_prnet_smiles_dose_response(
        h5_p, queries, tmp / "t2", custom_split=split_cfg,
        hidden_layer_sizes=(32,), z_dimension=8, adaptor_layer_sizes=(32,), comb_dimension=8,
        n_epochs=5, batch_size=16, n_mc_samples=4, seed=42,
    )
    assert np.allclose(tbl["pred_mean"], res_h5["table"]["pred_mean"], atol=1e-4, rtol=1e-3)

    # Test 3: Invalid SMILES, unknown cell_type, and missing ctrl rejected
    for bad_q in [
        [{"perturbation": "BadMol", "SMILES": "NOT_A_SMILES!!!", "dose": 10.0, "cell_type": "A549"}],
        [{"perturbation": "BadCT", "SMILES": "CCO", "dose": 10.0, "cell_type": "UNKNOWN_LINE"}],
        [{"perturbation": "ZeroDose", "SMILES": "CCO", "dose": 0.0, "cell_type": "A549"}],
    ]:
        raised = False
        try:
            run_prnet_smiles_dose_response(adata, bad_q, tmp / "t3", custom_split=split_cfg, n_epochs=1, batch_size=16)
        except ValueError:
            raised = True
        assert raised

    ad_no_ctrl = adata[adata.obs["condition"] != "ctrl"].copy()
    raised_nc = False
    try:
        run_prnet_smiles_dose_response(ad_no_ctrl, queries, tmp / "t3b", n_epochs=1, batch_size=16)
    except ValueError:
        raised_nc = True
    assert raised_nc

    # Test 4: Cross-arm leakage in custom_split & zero matching train cells rejected
    for bad_split in [
        {"train": ["ctrl", "Aspirin_10uM", "Acetaminophen_50uM"], "val": [], "test": ["Acetaminophen_50uM"]},
        {"train": ["ctrl", "NONEXISTENT_DRUG"], "val": [], "test": ["Acetaminophen_50uM"]},
    ]:
        raised_s = False
        try:
            run_prnet_smiles_dose_response(adata, queries, tmp / "t4", custom_split=bad_split, n_epochs=1, batch_size=16)
        except ValueError:
            raised_s = True
        assert raised_s

    # Test 5: Dynamic non-colliding column names
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"condition": "drug_arm", "SMILES": "mol_smiles", "dose": "conc_uM", "cell_type": "line_id"})
    res_c5 = run_prnet_smiles_dose_response(
        ad_c5, queries[:1], tmp / "t5", condition_col="drug_arm", smiles_col="mol_smiles", dose_col="conc_uM",
        cell_type_col="line_id", custom_split=split_cfg,
        hidden_layer_sizes=(32,), z_dimension=8, adaptor_layer_sizes=(32,), comb_dimension=8,
        n_epochs=2, batch_size=16, n_mc_samples=2, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_vars

    # Test 6: Exact delta identity & non-negative pred_std domain
    assert (tbl["pred_std"] >= 0.0).all()
    assert np.allclose(held["delta_obs"], held["obs_mean"] - held["ctrl_mean"], atol=1e-10)

    # Test 7: Production defaults preserved
    sig = inspect.signature(run_prnet_smiles_dose_response)
    assert sig.parameters["n_epochs"].default == 100
    assert sig.parameters["batch_size"].default == 512
    assert sig.parameters["z_dimension"].default == 64
    assert sig.parameters["drug_dimension"].default == 1024
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero gene column & NaN fail-fast
    ad_z = adata.copy()
    Xz = ad_z.X.toarray()
    Xz[:, 19] = 0.0
    ad_z.X = sp.csr_matrix(Xz)
    res_z = run_prnet_smiles_dose_response(
        ad_z, queries[:1], tmp / "t8a", custom_split=split_cfg,
        hidden_layer_sizes=(32,), z_dimension=8, adaptor_layer_sizes=(32,), comb_dimension=8,
        n_epochs=2, batch_size=16, n_mc_samples=2, seed=42,
    )
    assert res_z["table"]["pred_mean"].apply(math.isfinite).all()

    ad_nan = adata.copy()
    Xn = ad_nan.X.toarray()
    Xn[0, 0] = np.nan
    ad_nan.X = sp.csr_matrix(Xn)
    raised_nan = False
    try:
        run_prnet_smiles_dose_response(ad_nan, queries[:1], tmp / "t8b", custom_split=split_cfg, n_epochs=1, batch_size=16)
    except ValueError:
        raised_nan = True
    assert raised_nan

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native PRnet (Perturbation-Response-Prediction/PRnet, RDKit FCFP4 + PyTorch CUDA) chemical perturbation prediction with 8-item negative counterexample matrix.",
        "checks": [
            f"n_rows={len(tbl)}_queries={len(queries)}_heldout_obs_finite=true",
            f"cuda={torch.cuda.is_available()}_device={res['params']['device_used']}",
            f"rdkit_version={res['params']['rdkit_version']}_torch_version={res['params']['torch_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_invalid_smiles_and_missing_ctrl_rejected=PASS",
            "counterexample_4_cross_arm_leakage_and_empty_train_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_delta_and_std_domain=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_zero_gene_and_nan_rejected=PASS",
        ],
        "environment": {
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("PRNET_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
