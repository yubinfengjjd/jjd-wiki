"""Verification driver with >=8 negative counterexamples for Squidiff conditional diffusion trajectory."""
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


def _make_diff_traj_adata(seed: int = 2026) -> ad.AnnData:
    rng = np.random.default_rng(seed)
    n_cells, n_genes = 48, 16
    t = np.linspace(0.0, 1.0, n_cells)
    X = np.zeros((n_cells, n_genes), dtype=np.float32)
    for g in range(n_genes):
        slope = 2.0 if g < 8 else -1.0
        X[:, g] = np.clip(1.5 + slope * t + rng.normal(0.0, 0.15, n_cells), 0.05, None)
    emb = np.column_stack([t * 5.0 + rng.normal(0, 0.1, n_cells), np.sin(np.pi * t) + rng.normal(0, 0.1, n_cells)]).astype(np.float32)
    conds = ["day0" if x < 0.35 else ("day2" if x < 0.7 else "day4") for x in t]
    cts = ["Stem" if x < 0.5 else "Diff" for x in t]
    adata = ad.AnnData(
        X=sp.csr_matrix(X),
        obs=pd.DataFrame({"condition": conds, "cell_type": cts, "pseudotime": t}, index=[f"CELL{i:03d}" for i in range(n_cells)]),
        var=pd.DataFrame(index=[f"G{i:02d}" for i in range(n_genes)]),
    )
    adata.obsm["X_umap"] = emb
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
    from squidiff_ddim_latent_trajectory import OUTPUT_COLUMNS, run_squidiff_ddim_latent_trajectory

    adata = _make_diff_traj_adata(2026)
    tmp = out_dir / "_neg_tests"
    tmp.mkdir(parents=True, exist_ok=True)

    res = run_squidiff_ddim_latent_trajectory(
        adata_input=adata,
        ctrl_key="day0",
        target_key="day4",
        out_dir=out_dir,
        num_layers=2,
        num_channels=32,
        diffusion_steps=20,
        timestep_respacing="ddim5",
        n_epochs=6,
        batch_size=16,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == adata.n_obs
    for col in ("embed_1", "embed_2", "delta_1", "delta_2", "pseudotime", "inner_product", "fate_prob_delta"):
        assert tbl[col].apply(math.isfinite).all(), f"Non-finite in {col}"

    # Test 1: Key/cell/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    res_shuf = run_squidiff_ddim_latent_trajectory(
        ad_shuf, "day0", "day4", tmp / "t1",
        num_layers=2, num_channels=32, diffusion_steps=20, timestep_respacing="ddim5",
        n_epochs=6, batch_size=16, seed=42,
    )
    assert list(tbl["cell_id"]) == list(res_shuf["table"]["cell_id"])
    assert np.allclose(tbl["embed_1"], res_shuf["table"]["embed_1"], atol=1e-6)
    assert np.allclose(tbl["delta_1"], res_shuf["table"]["delta_1"], atol=1e-3, rtol=1e-2)

    # Test 2: Dual-entry symmetry (AnnData vs .h5ad on disk)
    h5_p = tmp / "traj.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_squidiff_ddim_latent_trajectory(
        h5_p, "day0", "day4", tmp / "t2",
        num_layers=2, num_channels=32, diffusion_steps=20, timestep_respacing="ddim5",
        n_epochs=6, batch_size=16, seed=42,
    )
    assert np.allclose(tbl["delta_1"], res_h5["table"]["delta_1"], atol=1e-3, rtol=1e-2)

    # Test 3: Foreign ctrl_key / target_key rejected
    for ck, tk in [("MISSING", "day4"), ("day0", "MISSING"), ("day0", "day0")]:
        raised = False
        try:
            run_squidiff_ddim_latent_trajectory(
                adata, ck, tk, tmp / "t3", num_layers=2, num_channels=32,
                diffusion_steps=20, timestep_respacing="ddim5", n_epochs=2, batch_size=16,
            )
        except ValueError:
            raised = True
        assert raised

    # Test 4: Duplicate IDs & missing embedding rejected
    ad_dup = adata.copy()
    ad_dup.obs_names = pd.Index(["DUP"] * ad_dup.n_obs)
    raised_dup = False
    try:
        run_squidiff_ddim_latent_trajectory(ad_dup, "day0", "day4", tmp / "t4a", diffusion_steps=20, timestep_respacing="ddim5", n_epochs=1)
    except ValueError:
        raised_dup = True
    assert raised_dup

    ad_noemb = adata.copy()
    del ad_noemb.obsm["X_umap"]
    raised_noemb = False
    try:
        run_squidiff_ddim_latent_trajectory(ad_noemb, "day0", "day4", tmp / "t4b", diffusion_steps=20, timestep_respacing="ddim5", n_epochs=1)
    except ValueError:
        raised_noemb = True
    assert raised_noemb

    # Test 5: Dynamic non-colliding column and embedding keys
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"condition": "stage_id", "cell_type": "lineage_id", "pseudotime": "pt_ref"})
    ad_c5.obsm["X_fa2"] = ad_c5.obsm.pop("X_umap")
    res_c5 = run_squidiff_ddim_latent_trajectory(
        ad_c5, "day0", "day4", tmp / "t5", condition_col="stage_id", cell_type_col="lineage_id",
        embedding_key="X_fa2", pseudotime_col="pt_ref", num_layers=2, num_channels=32,
        diffusion_steps=20, timestep_respacing="ddim5", n_epochs=3, batch_size=16, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_obs

    # Test 6: Exact domain guard (invalid interp_alpha rejected; fate_metric declared in params_used)
    raised_alpha = False
    try:
        run_squidiff_ddim_latent_trajectory(adata, "day0", "day4", tmp / "t6", interp_alpha=0.0, diffusion_steps=20, timestep_respacing="ddim5", n_epochs=1)
    except ValueError:
        raised_alpha = True
    assert raised_alpha
    assert "fate_metric" in res["params"] and res["params"]["fate_metric"]

    # Test 7: Production defaults preserved
    sig = inspect.signature(run_squidiff_ddim_latent_trajectory)
    assert sig.parameters["diffusion_steps"].default == 1000
    assert sig.parameters["num_layers"].default == 3
    assert sig.parameters["num_channels"].default == 128
    assert sig.parameters["n_epochs"].default == 100
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero gene column handled cleanly & NaN rejected
    ad_z = adata.copy()
    Xz = ad_z.X.toarray()
    Xz[:, 15] = 0.0
    ad_z.X = sp.csr_matrix(Xz)
    res_z = run_squidiff_ddim_latent_trajectory(
        ad_z, "day0", "day4", tmp / "t8a", num_layers=2, num_channels=32,
        diffusion_steps=20, timestep_respacing="ddim5", n_epochs=3, batch_size=16, seed=42,
    )
    assert res_z["table"]["delta_1"].apply(math.isfinite).all()

    ad_nan = adata.copy()
    Xn = ad_nan.X.toarray()
    Xn[0, 0] = np.nan
    ad_nan.X = sp.csr_matrix(Xn)
    raised_nan = False
    try:
        run_squidiff_ddim_latent_trajectory(ad_nan, "day0", "day4", tmp / "t8b", diffusion_steps=20, timestep_respacing="ddim5", n_epochs=1)
    except ValueError:
        raised_nan = True
    assert raised_nan

    shutil.rmtree(tmp, ignore_errors=True)

    mean_norm = float(np.hypot(tbl["delta_1"], tbl["delta_2"]).mean())
    payload = {
        "scope": "Native Squidiff 1.0.8 (PyTorch CUDA) semantic-encoder conditional diffusion trajectory interpolation with 8-item negative counterexample matrix.",
        "checks": [
            f"n_cells={len(tbl)}_delta_norm_mean={mean_norm:.6f}",
            f"cuda={torch.cuda.is_available()}_device={res['params']['device_used']}",
            f"squidiff_version={res['params']['squidiff_version']}_torch_version={res['params']['torch_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_and_identical_keys_rejected=PASS",
            "counterexample_4_dup_cells_and_missing_embedding_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_domain_guards_and_fate_metric_declared=PASS",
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
    print("SQUIDIFF_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
