"""Verification driver with >=8 negative counterexamples for PerturbNet (cINN + scVI CUDA)."""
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


def _make_count_chem_adata(seed: int = 2026) -> ad.AnnData:
    rng = np.random.default_rng(seed)
    n_genes = 20
    genes = [f"G{i:02d}" for i in range(n_genes)]
    drugs = [
        ("ctrl", "O", None),
        ("Aspirin", "CC(=O)OC1=CC=CC=C1C(=O)O", slice(0, 5)),
        ("Caffeine", "CN1C=NC2=C1C(=O)N(C(=O)N2C)C", slice(5, 10)),
        ("Ibuprofen", "CC(C)CC1=CC=C(C=C1)C(C)C(=O)O", slice(10, 15)),
        ("Acetaminophen", "CC(=O)NC1=CC=C(O)C=C1", slice(15, 20)),
    ]
    rows, conds, smis = [], [], []
    for name, smi, sl in drugs:
        rates = np.full((16, n_genes), 4.0, dtype=np.float64)
        if sl is not None:
            rates[:, sl] = 16.0
        rows.append(rng.poisson(rates).astype(np.float32))
        conds.extend([name] * 16)
        smis.extend([smi] * 16)
    return ad.AnnData(
        X=sp.csr_matrix(np.vstack(rows)),
        obs=pd.DataFrame({"condition": conds, "SMILES": smis, "cell_type": ["A549"] * len(conds)}, index=[f"CELL{i:03d}" for i in range(len(conds))]),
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
    from perturbnet_scvi_cinn_chemical import OUTPUT_COLUMNS, run_perturbnet_scvi_cinn_chemical

    adata = _make_count_chem_adata(2026)
    split_cfg = {"train": ["ctrl", "Aspirin", "Caffeine", "Ibuprofen"], "val": [], "test": ["Acetaminophen"]}
    queries = [
        {"perturbation": "Acetaminophen", "SMILES": "CC(=O)NC1=CC=C(O)C=C1", "cell_type": "A549"},
        {"perturbation": "Metformin_unseen", "SMILES": "CN(C)C(=N)NC(=N)N", "cell_type": "A549"},
    ]
    tmp = out_dir / "_neg_tests"
    tmp.mkdir(parents=True, exist_ok=True)

    res = run_perturbnet_scvi_cinn_chemical(
        adata_input=adata,
        query_compounds=queries,
        out_dir=out_dir,
        custom_split=split_cfg,
        fp_bits=64,
        scvi_n_latent=6,
        scvi_n_hidden=32,
        scvi_max_epochs=4,
        cinn_n_flows=4,
        cinn_hidden_dim=32,
        cinn_epochs=6,
        batch_size=16,
        n_gen_samples=24,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == len(queries) * adata.n_vars
    assert tbl["pred_mean"].apply(math.isfinite).all()
    assert np.allclose(tbl["delta_pred"], tbl["pred_mean"] - tbl["ctrl_mean"], atol=1e-10)
    held = tbl[tbl["perturbation"] == "Acetaminophen"]
    assert held["obs_mean"].apply(math.isfinite).all()
    unseen = tbl[tbl["perturbation"] == "Metformin_unseen"]
    assert unseen["obs_mean"].isna().all()

    # Test 1: Key/cell/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    res_shuf = run_perturbnet_scvi_cinn_chemical(
        ad_shuf, queries, tmp / "t1", custom_split=split_cfg,
        fp_bits=64, scvi_n_latent=6, scvi_n_hidden=32, scvi_max_epochs=4,
        cinn_n_flows=4, cinn_hidden_dim=32, cinn_epochs=6, batch_size=16, n_gen_samples=24, seed=42,
    )
    assert list(tbl["gene"]) == list(res_shuf["table"]["gene"])
    assert np.allclose(tbl["ctrl_mean"], res_shuf["table"]["ctrl_mean"], atol=1e-6)
    assert np.allclose(tbl["pred_mean"], res_shuf["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 2: Dual-entry symmetry (AnnData vs .h5ad on disk)
    h5_p = tmp / "pn.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_perturbnet_scvi_cinn_chemical(
        h5_p, queries, tmp / "t2", custom_split=split_cfg,
        fp_bits=64, scvi_n_latent=6, scvi_n_hidden=32, scvi_max_epochs=4,
        cinn_n_flows=4, cinn_hidden_dim=32, cinn_epochs=6, batch_size=16, n_gen_samples=24, seed=42,
    )
    assert np.allclose(tbl["pred_mean"], res_h5["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 3: Invalid SMILES & missing ctrl rejected
    raised_smi = False
    try:
        run_perturbnet_scvi_cinn_chemical(adata, [{"perturbation": "Bad", "SMILES": "INVALID!!!"}], tmp / "t3a", custom_split=split_cfg, scvi_max_epochs=1, cinn_epochs=1)
    except ValueError:
        raised_smi = True
    assert raised_smi

    ad_nc = adata[adata.obs["condition"] != "ctrl"].copy()
    raised_nc = False
    try:
        run_perturbnet_scvi_cinn_chemical(ad_nc, queries, tmp / "t3b", scvi_max_epochs=1, cinn_epochs=1)
    except ValueError:
        raised_nc = True
    assert raised_nc

    # Test 4: Cross-arm leakage & zero treated training cells rejected
    for bad_sp in [
        {"train": ["ctrl", "Aspirin", "Acetaminophen"], "val": [], "test": ["Acetaminophen"]},
        {"train": ["ctrl"], "val": [], "test": ["Acetaminophen"]},
    ]:
        raised_s = False
        try:
            run_perturbnet_scvi_cinn_chemical(adata, queries, tmp / "t4", custom_split=bad_sp, scvi_max_epochs=1, cinn_epochs=1)
        except ValueError:
            raised_s = True
        assert raised_s

    # Test 5: Dynamic non-colliding column names
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"condition": "compound_arm", "SMILES": "chem_smiles", "cell_type": "line_ctx"})
    res_c5 = run_perturbnet_scvi_cinn_chemical(
        ad_c5, queries[:1], tmp / "t5", condition_col="compound_arm", smiles_col="chem_smiles", cell_type_col="line_ctx",
        custom_split=split_cfg, fp_bits=64, scvi_n_latent=6, scvi_n_hidden=32, scvi_max_epochs=2,
        cinn_n_flows=2, cinn_hidden_dim=32, cinn_epochs=2, batch_size=16, n_gen_samples=8, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_vars

    # Test 6: Exact delta identity & non-negative log1p domain
    assert (tbl["pred_mean"] >= 0.0).all()
    assert (tbl["pred_std"] >= 0.0).all()
    assert np.allclose(held["delta_obs"], held["obs_mean"] - held["ctrl_mean"], atol=1e-10)

    # Test 7: Production defaults preserved
    sig = inspect.signature(run_perturbnet_scvi_cinn_chemical)
    assert sig.parameters["scvi_max_epochs"].default == 100
    assert sig.parameters["cinn_n_flows"].default == 16
    assert sig.parameters["cinn_epochs"].default == 100
    assert sig.parameters["fp_bits"].default == 256
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero gene column handled cleanly & negative count rejected
    ad_z = adata.copy()
    Xz = ad_z.X.toarray()
    Xz[:, 19] = 0.0
    ad_z.X = sp.csr_matrix(Xz)
    res_z = run_perturbnet_scvi_cinn_chemical(
        ad_z, queries[:1], tmp / "t8a", custom_split=split_cfg,
        fp_bits=64, scvi_n_latent=6, scvi_n_hidden=32, scvi_max_epochs=2,
        cinn_n_flows=2, cinn_hidden_dim=32, cinn_epochs=2, batch_size=16, n_gen_samples=8, seed=42,
    )
    assert res_z["table"]["pred_mean"].apply(math.isfinite).all()

    ad_neg = adata.copy()
    Xn = ad_neg.X.toarray()
    Xn[0, 0] = -2.0
    ad_neg.X = sp.csr_matrix(Xn)
    raised_neg = False
    try:
        run_perturbnet_scvi_cinn_chemical(ad_neg, queries[:1], tmp / "t8b", custom_split=split_cfg, scvi_max_epochs=1, cinn_epochs=1)
    except ValueError:
        raised_neg = True
    assert raised_neg

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native PerturbNet 0.0.3 (ConditionalFlatCouplingFlow cINN + NLL + scVI + RDKit, PyTorch CUDA) chemical perturbation prediction with 8-item negative counterexample matrix.",
        "checks": [
            f"n_rows={len(tbl)}_queries={len(queries)}_heldout_obs_finite=true",
            f"cuda={torch.cuda.is_available()}_device={res['params']['device_used']}",
            f"perturbnet_version={res['params']['perturbnet_version']}_scvi_version={res['params']['scvi_tools_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_invalid_smiles_and_missing_ctrl_rejected=PASS",
            "counterexample_4_cross_arm_leakage_and_empty_train_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_delta_and_log1p_domain=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_zero_gene_and_negative_count_rejected=PASS",
        ],
        "environment": {
            "platform": "Linux-WSL2-on-Windows",
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("PERTURBNET_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
