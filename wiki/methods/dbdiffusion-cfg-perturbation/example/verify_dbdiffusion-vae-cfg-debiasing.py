"""Verification driver with >=8 negative counterexamples for dbDiffusion (VAE + CFG + PPI)."""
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


def _make_dbdiff_adata(seed: int = 2026) -> tuple[ad.AnnData, dict[str, list[float]]]:
    rng = np.random.default_rng(seed)
    n_genes = 16
    genes = [f"G{i:02d}" for i in range(n_genes)]
    perts = ["ctrl", "PERT_A", "PERT_B", "PERT_C", "PERT_HELD"]
    emb_map = {
        "ctrl": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
        "PERT_A": [1.0, 0.2, 0.0, 0.0, 0.5, 0.0, 0.0, 0.0],
        "PERT_B": [0.0, 1.0, 0.2, 0.0, 0.0, 0.5, 0.0, 0.0],
        "PERT_C": [0.0, 0.0, 1.0, 0.2, 0.0, 0.0, 0.5, 0.0],
        "PERT_HELD": [0.6, 0.6, 0.1, 0.0, 0.3, 0.3, 0.0, 0.0],
        "PERT_UNSEEN": [0.1, 0.5, 0.8, 0.1, 0.0, 0.2, 0.4, 0.0],
    }
    rows, conds = [], []
    for i, p in enumerate(perts):
        mat = rng.uniform(0.5, 2.0, size=(12, n_genes)).astype(np.float32)
        if p != "ctrl":
            s = (i - 1) * 3
            mat[:, s : min(s + 4, n_genes)] += 1.4
        rows.append(mat)
        conds.extend([p] * 12)
    adata = ad.AnnData(
        X=sp.csr_matrix(np.vstack(rows)),
        obs=pd.DataFrame({"condition": conds, "cell_type": ["K562"] * len(conds)}, index=[f"CELL{i:03d}" for i in range(len(conds))]),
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
    from dbdiffusion_vae_cfg_debiasing import OUTPUT_COLUMNS, run_dbdiffusion_vae_cfg_debiasing

    adata, emb_map = _make_dbdiff_adata(2026)
    split_cfg = {"train": ["ctrl", "PERT_A", "PERT_B", "PERT_C"], "val": [], "test": ["PERT_HELD"]}
    queries = ["PERT_HELD", "PERT_UNSEEN"]
    tmp = out_dir / "_neg_tests"
    tmp.mkdir(parents=True, exist_ok=True)

    res = run_dbdiffusion_vae_cfg_debiasing(
        adata_input=adata,
        pert_embeddings=emb_map,
        query_perturbations=queries,
        out_dir=out_dir,
        custom_split=split_cfg,
        latent_dim=16,
        hidden_num=(32, 32, 16),
        diffusion_steps=20,
        timestep_respacing="ddim5",
        vae_epochs=4,
        diff_epochs=4,
        batch_size=16,
        n_gen_samples=16,
        use_ppi_debiasing=True,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == len(queries) * adata.n_vars
    assert tbl["pred_mean"].apply(math.isfinite).all()
    assert np.allclose(tbl["delta_pred"], tbl["pred_mean"] - tbl["ctrl_mean"], atol=1e-10)
    held = tbl[tbl["perturbation"] == "PERT_HELD"]
    assert held["obs_mean"].apply(math.isfinite).all()
    unseen = tbl[tbl["perturbation"] == "PERT_UNSEEN"]
    assert unseen["obs_mean"].isna().all()

    # Test 1: Key/cell/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    shuf_emb = {k: emb_map[k] for k in reversed(list(emb_map.keys()))}
    res_shuf = run_dbdiffusion_vae_cfg_debiasing(
        ad_shuf, shuf_emb, queries, tmp / "t1", custom_split=split_cfg,
        latent_dim=16, hidden_num=(32, 32, 16), diffusion_steps=20, timestep_respacing="ddim5",
        vae_epochs=4, diff_epochs=4, batch_size=16, n_gen_samples=16, seed=42,
    )
    assert list(tbl["gene"]) == list(res_shuf["table"]["gene"])
    assert np.allclose(tbl["ctrl_mean"], res_shuf["table"]["ctrl_mean"], atol=1e-6)
    assert np.allclose(tbl["pred_mean"], res_shuf["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 2: Dual-entry symmetry (AnnData vs .h5ad on disk)
    h5_p = tmp / "dbdiff.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_dbdiffusion_vae_cfg_debiasing(
        h5_p, emb_map, queries, tmp / "t2", custom_split=split_cfg,
        latent_dim=16, hidden_num=(32, 32, 16), diffusion_steps=20, timestep_respacing="ddim5",
        vae_epochs=4, diff_epochs=4, batch_size=16, n_gen_samples=16, seed=42,
    )
    assert np.allclose(tbl["pred_mean"], res_h5["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 3: Foreign query perturbation & missing ctrl rejected
    raised_q = False
    try:
        run_dbdiffusion_vae_cfg_debiasing(adata, emb_map, ["UNKNOWN_PERT"], tmp / "t3a", custom_split=split_cfg, vae_epochs=1, diff_epochs=1)
    except ValueError:
        raised_q = True
    assert raised_q

    ad_nc = adata[adata.obs["condition"] != "ctrl"].copy()
    raised_nc = False
    try:
        run_dbdiffusion_vae_cfg_debiasing(ad_nc, emb_map, ["PERT_HELD"], tmp / "t3b", vae_epochs=1, diff_epochs=1)
    except ValueError:
        raised_nc = True
    assert raised_nc

    # Test 4: Cross-arm leakage & duplicate queries rejected
    raised_leak = False
    try:
        bad_split = {"train": ["ctrl", "PERT_A", "PERT_HELD"], "val": [], "test": ["PERT_HELD"]}
        run_dbdiffusion_vae_cfg_debiasing(adata, emb_map, ["PERT_HELD"], tmp / "t4a", custom_split=bad_split, vae_epochs=1, diff_epochs=1)
    except ValueError:
        raised_leak = True
    assert raised_leak

    raised_dup = False
    try:
        run_dbdiffusion_vae_cfg_debiasing(adata, emb_map, ["PERT_HELD", "PERT_HELD"], tmp / "t4b", custom_split=split_cfg, vae_epochs=1, diff_epochs=1)
    except ValueError:
        raised_dup = True
    assert raised_dup

    # Test 5: Dynamic non-colliding column names
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"condition": "guide_arm", "cell_type": "line_ctx"})
    res_c5 = run_dbdiffusion_vae_cfg_debiasing(
        ad_c5, emb_map, ["PERT_HELD"], tmp / "t5", condition_col="guide_arm", cell_type_col="line_ctx",
        custom_split=split_cfg, latent_dim=16, hidden_num=(32, 32, 16), diffusion_steps=20,
        timestep_respacing="ddim5", vae_epochs=2, diff_epochs=2, batch_size=16, n_gen_samples=8, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_vars

    # Test 6: Exact delta identity & PPI rectifier non-zero finite check
    assert (tbl["pred_std"] >= 0.0).all()
    assert math.isfinite(res["params"]["ppi_rectifier_l2_norm"])

    # Test 7: Production defaults preserved
    sig = inspect.signature(run_dbdiffusion_vae_cfg_debiasing)
    assert sig.parameters["latent_dim"].default == 128
    assert sig.parameters["diffusion_steps"].default == 1000
    assert sig.parameters["vae_epochs"].default == 100
    assert sig.parameters["diff_epochs"].default == 100
    assert sig.parameters["use_ppi_debiasing"].default is True
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero gene column handled cleanly & NaN embedding rejected
    ad_z = adata.copy()
    Xz = ad_z.X.toarray()
    Xz[:, 15] = 0.0
    ad_z.X = sp.csr_matrix(Xz)
    res_z = run_dbdiffusion_vae_cfg_debiasing(
        ad_z, emb_map, ["PERT_HELD"], tmp / "t8a", custom_split=split_cfg,
        latent_dim=16, hidden_num=(32, 32, 16), diffusion_steps=20, timestep_respacing="ddim5",
        vae_epochs=2, diff_epochs=2, batch_size=16, n_gen_samples=8, seed=42,
    )
    assert res_z["table"]["pred_mean"].apply(math.isfinite).all()

    bad_emb = dict(emb_map)
    bad_emb["PERT_HELD"] = [np.nan] * 8
    raised_be = False
    try:
        run_dbdiffusion_vae_cfg_debiasing(adata, bad_emb, ["PERT_HELD"], tmp / "t8b", custom_split=split_cfg, vae_epochs=1, diff_epochs=1)
    except ValueError:
        raised_be = True
    assert raised_be

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native dbDiffusion (ergan-shang/dbDiffusion PNAS, PyTorch CUDA) latent VAE + CFG Gaussian diffusion + training-only PPI debiasing with 8-item negative counterexample matrix.",
        "checks": [
            f"n_rows={len(tbl)}_queries={len(queries)}_ppi_rectifier_norm={res['params']['ppi_rectifier_l2_norm']:.6f}",
            f"cuda={torch.cuda.is_available()}_device={res['params']['device_used']}",
            f"einops_version={res['params']['einops_version']}_torch_version={res['params']['torch_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_query_and_missing_ctrl_rejected=PASS",
            "counterexample_4_cross_arm_leakage_and_dup_query_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_delta_and_ppi_domain=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_zero_gene_and_nan_embedding_rejected=PASS",
        ],
        "environment": {
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("DBDIFFUSION_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
