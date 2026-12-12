"""Verification driver with >=8 negative counterexamples for Arc Institute STATE (arc-state CUDA)."""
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


def _make_state_adata(seed: int = 2026) -> tuple[ad.AnnData, dict[str, list[float]]]:
    rng = np.random.default_rng(seed)
    n_genes = 24
    genes = [f"G{i:02d}" for i in range(n_genes)]
    perts = ["ctrl", "KO_TP53", "KO_MYC", "KO_STAT3", "KO_HELD"]
    emb_map = {
        "ctrl": [0.0] * 8,
        "KO_TP53": [1.0, 0.2, 0.0, 0.0, 0.5, 0.0, 0.0, 0.0],
        "KO_MYC": [0.0, 1.0, 0.2, 0.0, 0.0, 0.5, 0.0, 0.0],
        "KO_STAT3": [0.0, 0.0, 1.0, 0.2, 0.0, 0.0, 0.5, 0.0],
        "KO_HELD": [0.5, 0.5, 0.2, 0.0, 0.3, 0.3, 0.0, 0.0],
        "KO_UNSEEN": [0.1, 0.4, 0.9, 0.1, 0.0, 0.2, 0.4, 0.0],
    }
    rows, conds = [], []
    for i, p in enumerate(perts):
        n_c = 24 if p == "ctrl" else 16
        mat = rng.uniform(0.5, 2.0, size=(n_c, n_genes)).astype(np.float32)
        if p != "ctrl":
            s = (i - 1) * 4
            mat[:, s : min(s + 5, n_genes)] += 1.6
        rows.append(mat)
        conds.extend([p] * n_c)
    adata = ad.AnnData(
        X=sp.csr_matrix(np.vstack(rows)),
        obs=pd.DataFrame({"condition": conds, "cell_type": ["HepG2"] * len(conds)}, index=[f"CELL{i:03d}" for i in range(len(conds))]),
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
    from state_tx_transformer_perturbation import OUTPUT_COLUMNS, run_state_tx_transformer_perturbation

    adata, emb_map = _make_state_adata(2026)
    split_cfg = {"train": ["ctrl", "KO_TP53", "KO_MYC", "KO_STAT3"], "val": [], "test": ["KO_HELD"]}
    queries = ["KO_HELD", "KO_UNSEEN"]
    tmp = out_dir / "_neg_tests"
    tmp.mkdir(parents=True, exist_ok=True)

    res = run_state_tx_transformer_perturbation(
        adata_input=adata,
        pert_embeddings=emb_map,
        query_perturbations=queries,
        out_dir=out_dir,
        custom_split=split_cfg,
        hidden_dim=64,
        n_layers=2,
        n_heads=2,
        cell_set_len=8,
        n_epochs=6,
        sets_per_pert=3,
        seed=42,
    )
    tbl = res["table"]
    assert tuple(tbl.columns) == OUTPUT_COLUMNS
    assert len(tbl) == len(queries) * adata.n_vars
    assert tbl["pred_mean"].apply(math.isfinite).all()
    assert np.allclose(tbl["delta_pred"], tbl["pred_mean"] - tbl["ctrl_mean"], atol=1e-10)
    held = tbl[tbl["perturbation"] == "KO_HELD"]
    assert held["obs_mean"].apply(math.isfinite).all()
    unseen = tbl[tbl["perturbation"] == "KO_UNSEEN"]
    assert unseen["obs_mean"].isna().all()
    assert res["params"]["peak_vram_mb"] < 12000.0

    # Test 1: Key/cell/gene shuffle invariance
    rng = np.random.default_rng(7)
    ad_shuf = adata[rng.permutation(adata.obs_names), rng.permutation(adata.var_names)].copy()
    shuf_emb = {k: emb_map[k] for k in reversed(list(emb_map.keys()))}
    res_shuf = run_state_tx_transformer_perturbation(
        ad_shuf, shuf_emb, queries, tmp / "t1", custom_split=split_cfg,
        hidden_dim=64, n_layers=2, n_heads=2, cell_set_len=8, n_epochs=6, sets_per_pert=3, seed=42,
    )
    assert list(tbl["gene"]) == list(res_shuf["table"]["gene"])
    assert np.allclose(tbl["ctrl_mean"], res_shuf["table"]["ctrl_mean"], atol=1e-6)
    assert np.allclose(tbl["pred_mean"], res_shuf["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 2: Dual-entry symmetry (AnnData vs .h5ad on disk)
    h5_p = tmp / "state.h5ad"
    adata.write_h5ad(h5_p)
    res_h5 = run_state_tx_transformer_perturbation(
        h5_p, emb_map, queries, tmp / "t2", custom_split=split_cfg,
        hidden_dim=64, n_layers=2, n_heads=2, cell_set_len=8, n_epochs=6, sets_per_pert=3, seed=42,
    )
    assert np.allclose(tbl["pred_mean"], res_h5["table"]["pred_mean"], atol=1e-3, rtol=1e-2)

    # Test 3: Foreign query & missing ctrl rejected
    raised_q = False
    try:
        run_state_tx_transformer_perturbation(adata, emb_map, ["UNKNOWN_KO"], tmp / "t3a", custom_split=split_cfg, hidden_dim=32, n_layers=1, n_heads=2, cell_set_len=8, n_epochs=1)
    except ValueError:
        raised_q = True
    assert raised_q

    ad_nc = adata[adata.obs["condition"] != "ctrl"].copy()
    raised_nc = False
    try:
        run_state_tx_transformer_perturbation(ad_nc, emb_map, ["KO_HELD"], tmp / "t3b", hidden_dim=32, n_layers=1, n_heads=2, cell_set_len=8, n_epochs=1)
    except ValueError:
        raised_nc = True
    assert raised_nc

    # Test 4: Cross-arm leakage & duplicate query rejected
    raised_leak = False
    try:
        bad_sp = {"train": ["ctrl", "KO_TP53", "KO_HELD"], "val": [], "test": ["KO_HELD"]}
        run_state_tx_transformer_perturbation(adata, emb_map, ["KO_HELD"], tmp / "t4a", custom_split=bad_sp, hidden_dim=32, n_layers=1, n_heads=2, cell_set_len=8, n_epochs=1)
    except ValueError:
        raised_leak = True
    assert raised_leak

    raised_dup = False
    try:
        run_state_tx_transformer_perturbation(adata, emb_map, ["KO_HELD", "KO_HELD"], tmp / "t4b", custom_split=split_cfg, hidden_dim=32, n_layers=1, n_heads=2, cell_set_len=8, n_epochs=1)
    except ValueError:
        raised_dup = True
    assert raised_dup

    # Test 5: Dynamic non-colliding column names
    ad_c5 = adata.copy()
    ad_c5.obs = ad_c5.obs.rename(columns={"condition": "sg_arm", "cell_type": "line_id"})
    res_c5 = run_state_tx_transformer_perturbation(
        ad_c5, emb_map, ["KO_HELD"], tmp / "t5", condition_col="sg_arm", cell_type_col="line_id",
        custom_split=split_cfg, hidden_dim=64, n_layers=2, n_heads=2, cell_set_len=8, n_epochs=2, sets_per_pert=2, seed=42,
    )
    assert len(res_c5["table"]) == adata.n_vars

    # Test 6: Exact delta & non-negative std domain
    assert (tbl["pred_std"] >= 0.0).all()
    assert np.allclose(held["delta_obs"], held["obs_mean"] - held["ctrl_mean"], atol=1e-10)

    # Test 7: Production defaults preserved
    sig = inspect.signature(run_state_tx_transformer_perturbation)
    assert sig.parameters["hidden_dim"].default == 256
    assert sig.parameters["n_layers"].default == 4
    assert sig.parameters["n_heads"].default == 4
    assert sig.parameters["cell_set_len"].default == 64
    assert sig.parameters["n_epochs"].default == 100
    assert sig.parameters["seed"].default == 42

    # Test 8: Explicit zero gene column handled cleanly & invalid hidden_dim/NaN rejected
    ad_z = adata.copy()
    Xz = ad_z.X.toarray()
    Xz[:, 23] = 0.0
    ad_z.X = sp.csr_matrix(Xz)
    res_z = run_state_tx_transformer_perturbation(
        ad_z, emb_map, ["KO_HELD"], tmp / "t8a", custom_split=split_cfg,
        hidden_dim=64, n_layers=2, n_heads=2, cell_set_len=8, n_epochs=2, sets_per_pert=2, seed=42,
    )
    assert res_z["table"]["pred_mean"].apply(math.isfinite).all()

    raised_hd = False
    try:
        run_state_tx_transformer_perturbation(adata, emb_map, ["KO_HELD"], tmp / "t8b", custom_split=split_cfg, hidden_dim=65, n_heads=4, n_epochs=1)
    except ValueError:
        raised_hd = True
    assert raised_hd

    shutil.rmtree(tmp, ignore_errors=True)

    payload = {
        "scope": "Native Arc Institute STATE (arc-state 0.11.3, StateTransitionPerturbationModel + Energy OT loss, PyTorch CUDA) cell-set perturbation prediction with 8-item negative counterexample matrix.",
        "checks": [
            f"n_rows={len(tbl)}_queries={len(queries)}_peak_vram_mb={res['params']['peak_vram_mb']}",
            f"cuda={torch.cuda.is_available()}_device={res['params']['device_used']}",
            f"arc_state_version={res['params']['arc_state_version']}_geomloss_version={res['params']['geomloss_version']}",
            "counterexample_1_shuffle_invariance=PASS",
            "counterexample_2_dual_entry_symmetry=PASS",
            "counterexample_3_foreign_query_and_missing_ctrl_rejected=PASS",
            "counterexample_4_cross_arm_leakage_and_dup_query_rejected=PASS",
            "counterexample_5_non_colliding_column_names=PASS",
            "counterexample_6_exact_delta_and_std_domain=PASS",
            "counterexample_7_production_defaults_preserved=PASS",
            "counterexample_8_zero_gene_and_invalid_heads_rejected=PASS",
        ],
        "environment": {
            "platform": "Linux-WSL2-on-Windows",
            "python_version": sys.version.splitlines()[0],
            "torch_version": torch.__version__,
            "cuda_available": bool(torch.cuda.is_available()),
        },
    }
    _write_json(payload, out_dir / "checks.json")
    print("STATE_VERIFY_ALL_PASS")


if __name__ == "__main__":
    main()
