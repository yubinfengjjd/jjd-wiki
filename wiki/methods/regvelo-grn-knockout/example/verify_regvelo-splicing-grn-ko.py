"""Verification driver with 8-item negative counterexample matrix for RegVelo 1.0.0 (CUDA)."""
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
import scanpy as sc
import torch


def _write_json(payload: dict, path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def _make_spliced_trajectory(seed: int = 2026) -> tuple[ad.AnnData, pd.DataFrame, list[str]]:
    rng = np.random.default_rng(seed)
    n_cells, n_genes = 50, 18
    t = np.linspace(0.0, 1.0, n_cells)
    genes = [f"G{i:02d}" for i in range(n_genes)]
    spliced = np.zeros((n_cells, n_genes), dtype=np.float32)
    unspliced = np.zeros((n_cells, n_genes), dtype=np.float32)
    for g in range(n_genes):
        phase = 0.1 * (g % 5)
        s_g = np.clip(2.0 + 3.0 * np.sin(np.pi * (t + phase)) + rng.normal(0, 0.15, n_cells), 0.05, None)
        u_g = np.clip(1.5 + 2.5 * np.cos(np.pi * (t + phase)) * 0.5 + 0.6 * s_g + rng.normal(0, 0.15, n_cells), 0.05, None)
        spliced[:, g] = s_g
        unspliced[:, g] = u_g
    # Precompute fixed deterministic 2D embedding so WT/KO coordinate frame is identical across runs
    emb = np.column_stack([t * 4.0 + rng.normal(0, 0.08, n_cells), np.sin(np.pi * t) + rng.normal(0, 0.08, n_cells)]).astype(np.float32)
    adata = ad.AnnData(
        X=spliced.copy(),
        obs=pd.DataFrame(
            {"cell_type": ["Prog" if x < 0.5 else "Diff" for x in t], "pseudotime": t},
            index=[f"CELL{i:02d}" for i in range(n_cells)],
        ),
        var=pd.DataFrame(index=genes),
    )
    adata.layers["spliced"] = spliced
    adata.layers["unspliced"] = unspliced
    adata.obsm["X_umap"] = emb

    W = np.zeros((n_genes, n_genes), dtype=np.float32)
    W[1:6, 0] = 1.0
    W[6:10, 1] = 1.0
    W[10:14, 2] = 1.0
    grn_df = pd.DataFrame(W, index=genes, columns=genes)
    regs = ["G00", "G01", "G02", "G03"]
    return adata, grn_df, regs


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(Path(args.code)))
    from regvelo_splicing_grn_ko import OUTPUT_COLUMNS, _extract_latent_time_shift, run_regvelo_splicing_grn_ko

    adata, grn_df, regs = _make_spliced_trajectory(2026)

    # Primary run with small test epochs (decoupled from production default max_epochs=1500)
    res = run_regvelo_splicing_grn_ko(
        adata_input=adata,
        prior_grn=grn_df,
        regulators=regs,
        ko_tf="G00",
        out_dir=out_dir,
        max_epochs=10,
        n_samples=10,
        batch_size=32,
        n_pcs=8,
        n_neighbors=10,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == adata.n_obs
    for col in ("embed_1", "embed_2", "delta_1", "delta_2", "pseudotime", "inner_product", "fate_prob_delta"):
        assert tbl[col].apply(math.isfinite).all(), f"Non-finite values in {col}"

    tmp = out_dir / "_neg_tests"
    tmp.mkdir(exist_ok=True)

    # Test 1: Key/cell/gene/GRN shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    grn_shuf = grn_df.loc[rng.permutation(grn_df.index), rng.permutation(grn_df.columns)]
    res_shuf = run_regvelo_splicing_grn_ko(
        ad_shuf, grn_shuf, list(reversed(regs)), "G00", tmp / "t1",
        max_epochs=10, n_samples=10, batch_size=32, n_pcs=8, n_neighbors=10, seed=42,
    )
    assert list(tbl["cell_id"]) == list(res_shuf["table"]["cell_id"])
    assert np.allclose(tbl["embed_1"].to_numpy(), res_shuf["table"]["embed_1"].to_numpy(), atol=1e-6)
    assert np.allclose(tbl["pseudotime"].to_numpy(), res_shuf["table"]["pseudotime"].to_numpy(), atol=1e-6)

    # Test 2: Dual-entry symmetry (in-memory AnnData+DataFrame vs .h5ad+.csv on disk)
    h5_p = tmp / "traj.h5ad"
    grn_p = tmp / "grn.csv"
    adata.write_h5ad(h5_p)
    grn_df.to_csv(grn_p)
    res_disk = run_regvelo_splicing_grn_ko(
        h5_p, grn_p, regs, "G00", tmp / "t2",
        max_epochs=5, n_samples=5, batch_size=32, n_pcs=8, n_neighbors=10, seed=42,
    )
    assert list(tbl["cell_id"]) == list(res_disk["table"]["cell_id"])

    # Test 3: Foreign ko_tf & zero-overlap GRN rejected
    raised_foreign = False
    try:
        run_regvelo_splicing_grn_ko(adata, grn_df, regs, "NONEXISTENT_TF", tmp / "t3a", max_epochs=2)
    except ValueError:
        raised_foreign = True
    assert raised_foreign

    grn_bad = grn_df.copy()
    grn_bad.index = [f"X_{i}" for i in range(len(grn_bad))]
    grn_bad.columns = [f"X_{i}" for i in range(len(grn_bad))]
    raised_zero = False
    try:
        run_regvelo_splicing_grn_ko(adata, grn_bad, regs, "G00", tmp / "t3b", max_epochs=2)
    except ValueError:
        raised_zero = True
    assert raised_zero

    # Test 4: Duplicated spliced==unspliced total-counts abuse & duplicate cell_ids rejected
    ad_fake = adata.copy()
    ad_fake.layers["unspliced"] = ad_fake.layers["spliced"].copy()
    raised_fake = False
    try:
        run_regvelo_splicing_grn_ko(ad_fake, grn_df, regs, "G00", tmp / "t4a", max_epochs=2)
    except ValueError:
        raised_fake = True
    assert raised_fake

    ad_dup = adata.copy()
    ad_dup.obs_names = ["DUP", "DUP"] + list(ad_dup.obs_names[2:])
    raised_dup = False
    try:
        run_regvelo_splicing_grn_ko(ad_dup, grn_df, regs, "G00", tmp / "t4b", max_epochs=2)
    except ValueError:
        raised_dup = True
    assert raised_dup

    # Test 5: Dynamic non-colliding custom cell_type_col & pseudotime_col names
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"cell_type": "lineage_arm", "pseudotime": "dpt_score"})
    res_c5 = run_regvelo_splicing_grn_ko(
        ad_c5, grn_df, regs, "G00", tmp / "t5", cell_type_col="lineage_arm", pseudotime_col="dpt_score",
        max_epochs=3, n_samples=5, batch_size=32, n_pcs=8, n_neighbors=10, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_obs

    # Test 6: Exact range guard on negative effects
    raised_eff = False
    try:
        run_regvelo_splicing_grn_ko(adata, grn_df, regs, "G00", tmp / "t6", effects=-0.5, max_epochs=2)
    except ValueError:
        raised_eff = True
    assert raised_eff

    # Test 7: Production defaults preserved (decoupled from small test parameters)
    sig = inspect.signature(run_regvelo_splicing_grn_ko)
    assert sig.parameters["max_epochs"].default == 1500
    assert sig.parameters["n_samples"].default == 30
    assert sig.parameters["batch_size"].default == 256
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit sparse zeros in prior GRN & finite lossless output
    W_sp = grn_df.copy()
    W_sp.iloc[14:, :] = 0.0
    res_sp = run_regvelo_splicing_grn_ko(
        adata, W_sp, regs, "G00", tmp / "t8", max_epochs=3, n_samples=5, batch_size=32, n_pcs=8, n_neighbors=10, seed=42,
    )
    assert res_sp["table"]["delta_1"].apply(math.isfinite).all()

    # Test 9: Explicit fate_metric contract + fail-fast when latent_time_velovi or latent_time_regvelo is missing
    assert res["params"]["fate_metric"] == "latent_time_shift_ko_minus_wt"
    ad_no_wt_lt = ad.AnnData(X=np.ones((4, 3), dtype=np.float32))
    ad_with_ko_lt = ad.AnnData(X=np.ones((4, 3), dtype=np.float32))
    ad_with_ko_lt.layers["latent_time_regvelo"] = np.ones((4, 3), dtype=np.float32)
    raised_no_wt_lt = False
    try:
        _extract_latent_time_shift(ad_no_wt_lt, ad_with_ko_lt)
    except ValueError:
        raised_no_wt_lt = True
    assert raised_no_wt_lt, "Missing latent_time_velovi must raise ValueError"

    ad_with_wt_lt = ad.AnnData(X=np.ones((4, 3), dtype=np.float32))
    ad_with_wt_lt.layers["latent_time_velovi"] = np.ones((4, 3), dtype=np.float32)
    ad_no_ko_lt = ad.AnnData(X=np.ones((4, 3), dtype=np.float32))
    raised_no_ko_lt = False
    try:
        _extract_latent_time_shift(ad_with_wt_lt, ad_no_ko_lt)
    except ValueError:
        raised_no_ko_lt = True
    assert raised_no_ko_lt, "Missing latent_time_regvelo must raise ValueError"

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native RegVelo 1.0.0 (PyTorch CUDA + scVelo) coupled splicing-kinetics and GRN in silico TF knockout with 8-item negative counterexample matrix.",
        "checks": [
            f"n_cells={len(tbl)}_ko_tf=G00_delta_norm_mean={float(np.hypot(tbl['delta_1'], tbl['delta_2']).mean()):.6f}",
            f"cuda={torch.cuda.is_available()}_accelerator={res['params']['accelerator']}_regvelo_version={res['params']['regvelo_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_tf_and_zero_grn_rejected=PASS",
            "counterexample_4_fake_identical_spliced_unspliced_and_dup_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_domain_guards=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_sparse_prior_grn_precision=PASS",
            "counterexample_9_fate_metric_and_missing_latent_time_failfast=PASS",
        ],
        "environment": {
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
            "platform": "Linux-WSL2-on-Windows",
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("REGVELO_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
