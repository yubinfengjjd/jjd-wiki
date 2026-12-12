"""Verification driver with >=8 negative counterexamples for scGen 2.1.1 (CUDA)."""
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


def _make_scgen_adata(seed: int = 2026) -> ad.AnnData:
    rng = np.random.default_rng(seed)
    n_genes = 20
    genes = [f"G{i:02d}" for i in range(n_genes)]
    cts = ["CD4_T", "B_cell", "Monocyte"]
    conds_list = ["ctrl", "IFN_beta"]
    rows, obs_ct, obs_cond = [], [], []
    for ci, ct in enumerate(cts):
        ct_base = rng.uniform(0.5, 1.5, size=(1, n_genes)).astype(np.float32)
        ct_base[0, ci * 5 : (ci + 1) * 5] += 1.2
        for cond in conds_list:
            mat = ct_base + rng.normal(0.0, 0.15, size=(16, n_genes)).astype(np.float32)
            if cond == "IFN_beta":
                mat[:, 0:6] += 1.8
            rows.append(np.clip(mat, 0.05, None))
            obs_ct.extend([ct] * 16)
            obs_cond.extend([cond] * 16)
    return ad.AnnData(
        X=sp.csr_matrix(np.vstack(rows)),
        obs=pd.DataFrame({"condition": obs_cond, "cell_type": obs_ct}, index=[f"CELL{i:03d}" for i in range(len(obs_ct))]),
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
    from scgen_vae_latent_arithmetic import OUTPUT_COLUMNS, run_scgen_vae_latent_arithmetic

    adata = _make_scgen_adata(2026)
    tmp = out_dir / "_neg_tests"
    tmp.mkdir(parents=True, exist_ok=True)

    res = run_scgen_vae_latent_arithmetic(
        adata_input=adata,
        ctrl_key="ctrl",
        stim_key="IFN_beta",
        target_cell_types=["Monocyte"],
        out_dir=out_dir,
        n_hidden=32,
        n_latent=8,
        n_layers=1,
        max_epochs=6,
        batch_size=16,
        early_stopping=False,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == adata.n_vars
    assert tbl["pred_mean"].apply(math.isfinite).all()
    assert tbl["obs_mean"].apply(math.isfinite).all()
    assert np.allclose(tbl["delta_pred"], tbl["pred_mean"] - tbl["ctrl_mean"], atol=1e-10)
    assert res["params"]["n_cells_heldout_eval"] == 16

    # Test 1: Key/cell/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    res_shuf = run_scgen_vae_latent_arithmetic(
        ad_shuf, "ctrl", "IFN_beta", ["Monocyte"], tmp / "t1",
        n_hidden=32, n_latent=8, n_layers=1, max_epochs=6, batch_size=16, early_stopping=False, seed=42,
    )
    assert list(tbl["gene"]) == list(res_shuf["table"]["gene"])
    assert np.allclose(tbl["ctrl_mean"], res_shuf["table"]["ctrl_mean"], atol=1e-6)
    assert np.allclose(tbl["pred_mean"], res_shuf["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 2: Dual-entry symmetry (AnnData vs .h5ad on disk)
    h5_p = tmp / "scgen.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_scgen_vae_latent_arithmetic(
        h5_p, "ctrl", "IFN_beta", ["Monocyte"], tmp / "t2",
        n_hidden=32, n_latent=8, n_layers=1, max_epochs=6, batch_size=16, early_stopping=False, seed=42,
    )
    assert np.allclose(tbl["pred_mean"], res_h5["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 3: Foreign target cell_type & missing ctrl/stim key rejected
    for args_bad in [
        ("ctrl", "IFN_beta", ["NONEXISTENT_CT"]),
        ("MISSING_CTRL", "IFN_beta", ["Monocyte"]),
        ("ctrl", "MISSING_STIM", ["Monocyte"]),
        ("ctrl", "ctrl", ["Monocyte"]),
    ]:
        raised = False
        try:
            run_scgen_vae_latent_arithmetic(adata, args_bad[0], args_bad[1], args_bad[2], tmp / "t3", max_epochs=1, early_stopping=False)
        except ValueError:
            raised = True
        assert raised

    # Test 4: Holding out ALL cell types (zero stimulated training cells left) & duplicate target rejected
    raised_all = False
    try:
        run_scgen_vae_latent_arithmetic(adata, "ctrl", "IFN_beta", ["CD4_T", "B_cell", "Monocyte"], tmp / "t4a", max_epochs=1, early_stopping=False)
    except ValueError:
        raised_all = True
    assert raised_all

    raised_dup = False
    try:
        run_scgen_vae_latent_arithmetic(adata, "ctrl", "IFN_beta", ["Monocyte", "Monocyte"], tmp / "t4b", max_epochs=1, early_stopping=False)
    except ValueError:
        raised_dup = True
    assert raised_dup

    # Test 5: Dynamic non-colliding column names
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"condition": "treatment_arm", "cell_type": "lineage_cluster"})
    res_c5 = run_scgen_vae_latent_arithmetic(
        ad_c5, "ctrl", "IFN_beta", ["Monocyte"], tmp / "t5",
        condition_col="treatment_arm", cell_type_col="lineage_cluster",
        n_hidden=32, n_latent=8, n_layers=1, max_epochs=3, batch_size=16, early_stopping=False, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_vars

    # Test 6: Exact delta identity & non-negative std domain
    assert (tbl["pred_std"] >= 0.0).all()
    assert np.allclose(tbl["delta_obs"], tbl["obs_mean"] - tbl["ctrl_mean"], atol=1e-10)

    # Test 7: Production defaults preserved
    sig = inspect.signature(run_scgen_vae_latent_arithmetic)
    assert sig.parameters["n_hidden"].default == 800
    assert sig.parameters["n_latent"].default == 100
    assert sig.parameters["n_layers"].default == 2
    assert sig.parameters["max_epochs"].default == 100
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero gene column handled cleanly & NaN rejected
    ad_z = adata.copy()
    Xz = ad_z.X.toarray()
    Xz[:, 19] = 0.0
    ad_z.X = sp.csr_matrix(Xz)
    res_z = run_scgen_vae_latent_arithmetic(
        ad_z, "ctrl", "IFN_beta", ["Monocyte"], tmp / "t8a",
        n_hidden=32, n_latent=8, n_layers=1, max_epochs=3, batch_size=16, early_stopping=False, seed=42,
    )
    assert res_z["table"]["pred_mean"].apply(math.isfinite).all()

    ad_nan = adata.copy()
    Xn = ad_nan.X.toarray()
    Xn[0, 0] = np.nan
    ad_nan.X = sp.csr_matrix(Xn)
    raised_nan = False
    try:
        run_scgen_vae_latent_arithmetic(ad_nan, "ctrl", "IFN_beta", ["Monocyte"], tmp / "t8b", max_epochs=1, early_stopping=False)
    except ValueError:
        raised_nan = True
    assert raised_nan

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native scGen 2.1.1 (scvi-tools + PyTorch CUDA) VAE latent vector arithmetic cross-cell-type extrapolation with 8-item negative counterexample matrix.",
        "checks": [
            f"n_rows={len(tbl)}_heldout_cells=16_delta_norm={res['params']['latent_delta_l2_norms']['Monocyte']:.6f}",
            f"cuda={torch.cuda.is_available()}_device={res['params']['device_used']}",
            f"scgen_version={res['params']['scgen_version']}_scvi_version={res['params']['scvi_tools_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_and_identical_keys_rejected=PASS",
            "counterexample_4_empty_train_after_holdout_and_dup_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_delta_and_std_domain=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_zero_gene_and_nan_rejected=PASS",
        ],
        "environment": {
            "platform": "Linux-WSL2-on-Windows",
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("SCGEN_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
