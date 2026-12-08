"""Verification driver with 8-item negative counterexample matrix for GEARS (PyG CUDA)."""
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


def _make_perturb_adata(seed: int = 2026) -> ad.AnnData:
    rng = np.random.default_rng(seed)
    n_genes = 24
    genes = [f"G{i:02d}" for i in range(n_genes)]
    perts = ["ctrl", "G00+ctrl", "G01+ctrl", "G02+ctrl", "G03+ctrl", "G00+G01"]
    rows, conds = [], []
    for p in perts:
        base = rng.uniform(0.6, 2.0, size=(12, n_genes)).astype(np.float32)
        if "G00" in p:
            base[:, 0:4] += 1.6
        if "G01" in p:
            base[:, 4:8] -= 0.5
        if "G02" in p:
            base[:, 8:12] += 1.3
        if "G03" in p:
            base[:, 12:16] += 1.1
        if p == "G00+G01":
            base[:, 16:20] += 1.4  # non-additive synergy module
        rows.append(np.clip(base, 0.0, None))
        conds.extend([p] * 12)
    return ad.AnnData(
        X=sp.csr_matrix(np.vstack(rows)),
        obs=pd.DataFrame(
            {"condition": conds, "cell_type": ["K562"] * len(conds)},
            index=[f"CELL{i:03d}" for i in range(len(conds))],
        ),
        var=pd.DataFrame({"gene_name": genes}, index=genes),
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
    from gears_pyg_perturbation import OUTPUT_COLUMNS, _select_training_matrix, run_gears_pyg_perturbation

    adata = _make_perturb_adata(2026)
    split_cfg = {
        "train": ["ctrl", "G00+ctrl", "G01+ctrl", "G02+ctrl"],
        "val": ["G03+ctrl"],
        "test": ["G00+G01"],
    }
    queries = [["G00"], ["G01"], ["G00", "G01"]]
    tmp = out_dir / "_neg_tests"
    cache_dir = tmp / "gears_cache"
    cache_dir.mkdir(parents=True, exist_ok=True)

    # Primary run on CUDA RTX 3080 Ti with small verification epochs (decoupled from production defaults)
    res = run_gears_pyg_perturbation(
        adata_input=adata,
        query_perturbations=queries,
        out_dir=out_dir,
        custom_split=split_cfg,
        epochs=2,
        batch_size=16,
        hidden_size=16,
        decoder_hidden_size=8,
        use_local_graphs=True,
        cache_dir=cache_dir,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == len(queries) * adata.n_vars
    assert tbl["pred_mean"].apply(math.isfinite).all()
    assert tbl["delta_pred"].apply(math.isfinite).all()
    combo = tbl[tbl["perturbation"] == "G00+G01"]
    assert combo["gi_synergy_score"].apply(math.isfinite).all()
    assert combo["obs_mean"].apply(math.isfinite).all()
    assert (combo["perturbation_type"] == "double_ko").all()
    assert np.allclose(tbl["delta_pred"].to_numpy(), tbl["pred_mean"].to_numpy() - tbl["ctrl_mean"].to_numpy(), atol=1e-10)

    # Test 1: Key/cell/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    res_shuf = run_gears_pyg_perturbation(
        ad_shuf, queries, tmp / "t1", custom_split=split_cfg, epochs=2, batch_size=16,
        hidden_size=16, decoder_hidden_size=8, use_local_graphs=True, cache_dir=cache_dir, seed=42,
    )
    assert list(tbl["gene"]) == list(res_shuf["table"]["gene"])
    assert np.allclose(tbl["ctrl_mean"].to_numpy(), res_shuf["table"]["ctrl_mean"].to_numpy(), atol=1e-6)
    assert np.allclose(tbl["pred_mean"].to_numpy(), res_shuf["table"]["pred_mean"].to_numpy(), atol=1e-4, rtol=1e-3)

    # Test 2: Dual-entry symmetry (in-memory AnnData vs .h5ad on disk)
    h5_p = tmp / "perturb.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_gears_pyg_perturbation(
        h5_p, queries, tmp / "t2", custom_split=split_cfg, epochs=2, batch_size=16,
        hidden_size=16, decoder_hidden_size=8, use_local_graphs=True, cache_dir=cache_dir, seed=42,
    )
    assert np.allclose(tbl["pred_mean"].to_numpy(), res_h5["table"]["pred_mean"].to_numpy(), atol=1e-4, rtol=1e-3)

    # Test 3: Foreign / unknown query gene & missing ctrl rejected
    raised_foreign = False
    try:
        run_gears_pyg_perturbation(adata, [["NONEXISTENT"]], tmp / "t3a", custom_split=split_cfg, epochs=1, use_local_graphs=True, cache_dir=cache_dir)
    except ValueError:
        raised_foreign = True
    assert raised_foreign

    ad_no_ctrl = adata[adata.obs["condition"] != "ctrl"].copy()
    raised_no_ctrl = False
    try:
        run_gears_pyg_perturbation(ad_no_ctrl, [["G00"]], tmp / "t3b", custom_split=split_cfg, epochs=1, use_local_graphs=True, cache_dir=cache_dir)
    except ValueError:
        raised_no_ctrl = True
    assert raised_no_ctrl

    # Test 4: Cross-arm leakage in custom_split & duplicate gene query rejected
    raised_leak = False
    try:
        bad_split = {"train": ["ctrl", "G00+ctrl", "G00+G01"], "val": ["G03+ctrl"], "test": ["G00+G01"]}
        run_gears_pyg_perturbation(adata, [["G00"]], tmp / "t4a", custom_split=bad_split, epochs=1, use_local_graphs=True, cache_dir=cache_dir)
    except ValueError:
        raised_leak = True
    assert raised_leak

    raised_dup_q = False
    try:
        run_gears_pyg_perturbation(adata, [["G00", "G00"]], tmp / "t4b", custom_split=split_cfg, epochs=1, use_local_graphs=True, cache_dir=cache_dir)
    except ValueError:
        raised_dup_q = True
    assert raised_dup_q

    # Test 5: Dynamic non-colliding custom condition column name
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"condition": "pert_arm"})
    res_c5 = run_gears_pyg_perturbation(
        ad_c5, [["G00"]], tmp / "t5", condition_col="pert_arm", custom_split=split_cfg,
        epochs=1, batch_size=16, hidden_size=16, decoder_hidden_size=8, use_local_graphs=True, cache_dir=cache_dir, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_vars

    # Test 6: Exact GI mathematical identity verified: gi = delta_pred(A+B) - (delta_pred(A) + delta_pred(B))
    d_a = tbl.loc[tbl["perturbation"] == "G00+ctrl", "delta_pred"].to_numpy()
    d_b = tbl.loc[tbl["perturbation"] == "G01+ctrl", "delta_pred"].to_numpy()
    d_ab = combo["delta_pred"].to_numpy()
    assert np.allclose(combo["gi_synergy_score"].to_numpy(), d_ab - (d_a + d_b), atol=1e-10)

    # Test 7: Production defaults preserved (decoupled from small test parameters)
    sig = inspect.signature(run_gears_pyg_perturbation)
    assert sig.parameters["epochs"].default == 20
    assert sig.parameters["hidden_size"].default == 64
    assert sig.parameters["use_local_graphs"].default is False
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero gene column handled cleanly without NaN
    ad_z = adata.copy()
    Xz = ad_z.X.toarray()
    Xz[:, 23] = 0.0
    ad_z.X = sp.csr_matrix(Xz)
    res_z = run_gears_pyg_perturbation(
        ad_z, [["G00"]], tmp / "t8", custom_split=split_cfg, epochs=1, batch_size=16,
        hidden_size=16, decoder_hidden_size=8, use_local_graphs=True, cache_dir=cache_dir, seed=42,
    )
    assert res_z["table"]["pred_mean"].apply(math.isfinite).all()

    # Test 9: Zero matching training cells must fail fast (refusing silent fallback to X_all)
    raised_empty_tr = False
    try:
        _select_training_matrix(np.ones((4, 3), dtype=np.float64), pd.Series(["A", "A", "B", "B"]), {"NONEXISTENT"})
    except ValueError:
        raised_empty_tr = True
    assert raised_empty_tr, "Zero matching training cells must raise ValueError"

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native GEARS (cell-gears 0.1.2, PyTorch/PyG CUDA) single and combinatorial perturbation prediction with GI synergy and 8-item negative counterexample matrix.",
        "checks": [
            f"n_rows={len(tbl)}_queries=3_combo_gi_finite=true",
            f"cuda={torch.cuda.is_available()}_device={res['params']['device_used']}",
            f"cell_gears_version={res['params']['cell_gears_version']}_pyg_version={res['params']['torch_geometric_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_query_and_missing_ctrl_rejected=PASS",
            "counterexample_4_cross_arm_leakage_and_dup_combo_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_gi_additive_deviation_identity=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_explicit_zero_gene_precision=PASS",
            "counterexample_9_zero_matching_train_cells_rejected=PASS",
        ],
        "environment": {
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("GEARS_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
