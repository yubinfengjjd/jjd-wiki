"""Conditional invertible flow chemical perturbation prediction via native PerturbNet (cINN + scVI + ChemicalVAE, PyTorch CUDA).

Combines native `scvi.model.SCVI` cellular latent representation and decoder with native
PerturbNet (`perturbnet.chemicalvae.chemicalVAE.ChemicalVAE`,
`perturbnet.net2net.modules.flow.flatflow.ConditionalFlatCouplingFlow`, and
`perturbnet.net2net.modules.flow.loss.NLL`) to map SMILES chemical representations into
single-cell expression distributions for unseen compounds.
Outputs standard `perturbation-response-profile-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import math
import sys
from pathlib import Path
from typing import Any, Mapping, Sequence

import anndata as ad
import numpy as np
import pandas as pd
import scipy.sparse as sp
import scvi
import torch
from rdkit import Chem
from rdkit.Chem import AllChem

from perturbnet.net2net.modules.flow.flatflow import ConditionalFlatCouplingFlow
from perturbnet.net2net.modules.flow.loss import NLL


BOUNDARY_NOTE = (
    "PerturbNet couples a cellular scVI VAE with a conditional invertible neural network "
    "(ConditionalFlatCouplingFlow, cINN) conditioned on chemical structure embeddings (RDKit Morgan "
    "fingerprints) to generate single-cell count distributions for unseen compounds; uses the "
    "PyTorch scvi-tools + PerturbNet cINN stack (bypassing PerturbNet's deprecated TensorFlow 1.15 "
    "data_vae module). Predictions must be benchmarked under Systema (perturbation-benchmark-eval)."
)

OUTPUT_COLUMNS = (
    "perturbation",
    "perturbation_type",
    "gene",
    "pred_mean",
    "ctrl_mean",
    "delta_pred",
    "obs_mean",
    "delta_obs",
    "pred_std",
    "gi_synergy_score",
    "cell_type",
    "method_id",
)


def _pkg_version(name: str) -> str:
    try:
        return importlib.metadata.version(name)
    except importlib.metadata.PackageNotFoundError:
        return "unknown"


def _write_json(payload: dict[str, Any], path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def _encode_smiles_fp(smiles_list: Sequence[str], n_bits: int) -> np.ndarray:
    arr = np.zeros((len(smiles_list), int(n_bits)), dtype=np.float32)
    for i, smi in enumerate(smiles_list):
        if not isinstance(smi, str) or not smi.strip():
            raise ValueError("Empty or non-string SMILES encountered")
        mol = Chem.MolFromSmiles(smi.strip())
        if mol is None:
            raise ValueError(f"Invalid SMILES rejected by RDKit: '{smi}'")
        bv = AllChem.GetMorganFingerprintAsBitVect(mol, 2, nBits=int(n_bits))
        arr[i] = np.fromiter((int(ch) for ch in bv.ToBitString()), dtype=np.float32, count=int(n_bits))
    return arr


def _load_count_adata(
    adata_input: ad.AnnData | str | Path,
    *,
    condition_col: str,
    smiles_col: str,
    cell_type_col: str,
    default_cell_type: str,
) -> ad.AnnData:
    if isinstance(adata_input, ad.AnnData):
        adata = adata_input.copy()
    elif isinstance(adata_input, (str, Path)):
        p = Path(adata_input)
        if not p.is_file():
            raise FileNotFoundError(f"adata_input file not found: {p.name}")
        if p.suffix.lower() != ".h5ad":
            raise ValueError("PerturbNet adata_input path must be a .h5ad file")
        adata = ad.read_h5ad(p)
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad path")

    if adata.n_obs < 12 or adata.n_vars < 4:
        raise ValueError("adata_input must have at least 12 cells and 4 genes")
    if adata.obs_names.has_duplicates:
        raise ValueError("adata_input contains duplicate cell identifiers")
    if adata.var_names.has_duplicates:
        raise ValueError("adata_input contains duplicate gene identifiers")
    for col in (condition_col, smiles_col):
        if col not in adata.obs.columns:
            raise ValueError(f"adata.obs missing required column '{col}'")
    if cell_type_col not in adata.obs.columns:
        adata.obs[cell_type_col] = str(default_cell_type)

    X = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    X = np.asarray(X, dtype=np.float32)
    if not np.isfinite(X).all():
        raise ValueError("Count matrix contains NaN or Inf values")
    if float(X.min()) < 0.0:
        raise ValueError("Count matrix must be non-negative for scVI")

    obs_order = np.argsort(adata.obs_names.astype(str).to_numpy(), kind="mergesort")
    var_order = np.argsort(adata.var_names.astype(str).to_numpy(), kind="mergesort")
    adata = adata[obs_order, var_order].copy()
    X_ord = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    adata.X = sp.csr_matrix(np.asarray(X_ord, dtype=np.float32))
    return adata


def run_perturbnet_scvi_cinn_chemical(
    adata_input: ad.AnnData | str | Path,
    query_compounds: Sequence[Mapping[str, Any]],
    out_dir: str | Path,
    *,
    condition_col: str = "condition",
    smiles_col: str = "SMILES",
    cell_type_col: str = "cell_type",
    control_key: str = "ctrl",
    default_cell_type: str = "A549",
    custom_split: Mapping[str, Sequence[str]] | None = None,
    fp_bits: int = 256,
    scvi_n_latent: int = 10,
    scvi_n_hidden: int = 128,
    scvi_n_layers: int = 1,
    scvi_max_epochs: int = 100,
    cinn_n_flows: int = 16,
    cinn_hidden_dim: int = 128,
    cinn_hidden_depth: int = 2,
    cinn_cond_depth: int = 2,
    cinn_epochs: int = 100,
    batch_size: int = 128,
    cinn_lr: float = 1e-4,
    n_gen_samples: int = 200,
    seed: int = 42,
    accelerator: str | None = None,
    method_id: str = "perturbnet-scvi-cinn-chemical",
) -> dict[str, Any]:
    """Train native scVI + PerturbNet ConditionalFlatCouplingFlow (cINN) and predict unseen compounds.

    Production defaults: fp_bits=256, scvi_n_latent=10, scvi_n_hidden=128, scvi_max_epochs=100,
    cinn_n_flows=16, cinn_hidden_dim=128, cinn_epochs=100, batch_size=128, cinn_lr=1e-4,
    n_gen_samples=200, seed=42.
    """
    if scvi_max_epochs < 1 or cinn_epochs < 1 or batch_size < 2 or n_gen_samples < 2:
        raise ValueError("scvi_max_epochs >= 1, cinn_epochs >= 1, batch_size >= 2, n_gen_samples >= 2 required")
    if scvi_n_latent < 2 or fp_bits < 16 or cinn_n_flows < 1:
        raise ValueError("scvi_n_latent >= 2, fp_bits >= 16, and cinn_n_flows >= 1 required")
    if not query_compounds:
        raise ValueError("query_compounds cannot be empty")

    adata = _load_count_adata(
        adata_input,
        condition_col=condition_col,
        smiles_col=smiles_col,
        cell_type_col=cell_type_col,
        default_cell_type=default_cell_type,
    )
    n_cells_input = int(adata.n_obs)
    n_genes_input = int(adata.n_vars)
    genes = adata.var_names.astype(str).tolist()
    cond_s = adata.obs[condition_col].astype(str)

    ctrl_mask = cond_s == str(control_key)
    if not bool(ctrl_mask.any()):
        raise ValueError(f"Zero control cells found with {condition_col} == '{control_key}'")

    parsed_queries: list[dict[str, Any]] = []
    seen_q: set[str] = set()
    for q in query_compounds:
        for req_k in ("perturbation", "SMILES"):
            if req_k not in q:
                raise ValueError(f"Each query_compounds item must include '{req_k}'")
        pname = str(q["perturbation"]).strip()
        if not pname or pname in seen_q:
            raise ValueError(f"Empty or duplicate query perturbation '{pname}'")
        seen_q.add(pname)
        smi = str(q["SMILES"]).strip()
        _encode_smiles_fp([smi], n_bits=int(fp_bits))
        ct = str(q.get("cell_type", adata.obs[cell_type_col].astype(str).iloc[0]))
        parsed_queries.append({"perturbation": pname, "SMILES": smi, "cell_type": ct})

    if custom_split is not None:
        tr_set = set(map(str, custom_split.get("train", [])))
        va_set = set(map(str, custom_split.get("val", [])))
        te_set = set(map(str, custom_split.get("test", [])))
        for a, b in ((tr_set, va_set), (tr_set, te_set), (va_set, te_set)):
            ov = (a & b) - {str(control_key)}
            if ov:
                raise ValueError(f"Cross-arm perturbation leakage detected in custom_split: {sorted(ov)}")
        train_mask = cond_s.isin(tr_set)
    else:
        q_names = {q["perturbation"] for q in parsed_queries}
        train_mask = ~cond_s.isin(q_names)

    train_adata = adata[train_mask].copy()
    if train_adata.n_obs < 8:
        raise ValueError("Fewer than 8 training cells matched after split filtering (refusing silent fallback)")
    tr_cond_s = train_adata.obs[condition_col].astype(str)
    if not bool((tr_cond_s != str(control_key)).any()):
        raise ValueError("Zero treated training cells remain after split filtering")

    train_fps = _encode_smiles_fp(train_adata.obs[smiles_col].astype(str).tolist(), n_bits=int(fp_bits))

    acc = accelerator or ("gpu" if torch.cuda.is_available() else "cpu")
    dev = torch.device("cuda" if acc == "gpu" and torch.cuda.is_available() else "cpu")
    scvi.settings.seed = int(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)

    # 1) Train cellular scVI VAE strictly on training cells
    scvi.model.SCVI.setup_anndata(train_adata)
    scvi_model = scvi.model.SCVI(
        train_adata,
        n_latent=int(scvi_n_latent),
        n_hidden=int(scvi_n_hidden),
        n_layers=int(scvi_n_layers),
    )
    bs_eff = min(int(batch_size), int(train_adata.n_obs))
    scvi_model.train(
        max_epochs=int(scvi_max_epochs),
        batch_size=bs_eff,
        accelerator=acc,
        devices=1,
        enable_progress_bar=False,
    )
    z_train = scvi_model.get_latent_representation(train_adata).astype(np.float32)

    # 2) Train native PerturbNet cINN (ConditionalFlatCouplingFlow + NLL) mapping chemical FP -> scVI latent z
    flow = ConditionalFlatCouplingFlow(
        conditioning_dim=int(fp_bits),
        embedding_dim=int(fp_bits),
        conditioning_depth=int(cinn_cond_depth),
        n_flows=int(cinn_n_flows),
        in_channels=int(scvi_n_latent),
        hidden_dim=int(cinn_hidden_dim),
        hidden_depth=int(cinn_hidden_depth),
        activation="lrelu",
        conditioner_use_bn=False,
    ).to(dev)
    nll_loss = NLL()
    opt = torch.optim.Adam(flow.parameters(), lr=float(cinn_lr))

    Z_t = torch.tensor(z_train, dtype=torch.float32, device=dev).unsqueeze(-1).unsqueeze(-1)
    C_t = torch.tensor(train_fps, dtype=torch.float32, device=dev)
    n_tr = Z_t.shape[0]

    flow.train()
    cinn_final_loss = float("nan")
    for _ in range(int(cinn_epochs)):
        perm = torch.randperm(n_tr, device=dev)
        ep_l: list[float] = []
        for start in range(0, n_tr, bs_eff):
            idx = perm[start : start + bs_eff]
            zb = Z_t[idx]
            cb = C_t[idx]
            opt.zero_grad()
            v, logdet = flow(zb, cb)
            loss_val, _ = nll_loss(v, logdet)
            loss_val.backward()
            torch.nn.utils.clip_grad_norm_(flow.parameters(), max_norm=5.0)
            opt.step()
            ep_l.append(float(loss_val.detach().cpu().item()))
        if ep_l:
            cinn_final_loss = float(np.mean(ep_l))

    # 3) Invertible conditional sampling + scVI generative decoding back to log1p-normalized expression scale
    flow.eval()
    scvi_module = scvi_model.module.to(dev)
    scvi_module.eval()

    X_ctrl_raw = np.asarray(adata[ctrl_mask].X.toarray(), dtype=np.float64)
    ctrl_libs = np.log(np.maximum(X_ctrl_raw.sum(axis=1, keepdims=True), 1.0)).astype(np.float32)
    ctrl_mean_log1p = np.log1p(X_ctrl_raw).mean(axis=0)

    rng = np.random.default_rng(seed)
    rows: list[dict[str, Any]] = []
    with torch.no_grad():
        for q in parsed_queries:
            q_fp = _encode_smiles_fp([q["SMILES"]], n_bits=int(fp_bits))
            c_q = torch.tensor(np.repeat(q_fp, int(n_gen_samples), axis=0), dtype=torch.float32, device=dev)
            v_eps = torch.randn((int(n_gen_samples), int(scvi_n_latent), 1, 1), device=dev)
            z_gen = flow.reverse(v_eps, c_q).squeeze(-1).squeeze(-1)

            lib_idx = rng.integers(0, ctrl_libs.shape[0], size=int(n_gen_samples))
            lib_t = torch.tensor(ctrl_libs[lib_idx], dtype=torch.float32, device=dev)
            batch_t = torch.zeros((int(n_gen_samples), 1), dtype=torch.long, device=dev)
            gen_out = scvi_module.generative(z=z_gen, library=lib_t, batch_index=batch_t)
            px = gen_out["px"]
            pred_counts = px.mean.detach().cpu().numpy().astype(np.float64)
            pred_log1p = np.log1p(np.clip(pred_counts, 0.0, None))
            pred_mean = pred_log1p.mean(axis=0)
            pred_std = pred_log1p.std(axis=0, ddof=0)
            delta_pred = pred_mean - ctrl_mean_log1p

            obs_mask = cond_s == q["perturbation"]
            if bool(obs_mask.any()):
                obs_raw = np.asarray(adata[obs_mask].X.toarray(), dtype=np.float64)
                obs_mean = np.log1p(obs_raw).mean(axis=0)
                delta_obs = obs_mean - ctrl_mean_log1p
            else:
                obs_mean = np.full(n_genes_input, np.nan, dtype=np.float64)
                delta_obs = np.full(n_genes_input, np.nan, dtype=np.float64)

            for gi, gene in enumerate(genes):
                rows.append(
                    {
                        "perturbation": q["perturbation"],
                        "perturbation_type": "drug",
                        "gene": gene,
                        "pred_mean": float(pred_mean[gi]),
                        "ctrl_mean": float(ctrl_mean_log1p[gi]),
                        "delta_pred": float(delta_pred[gi]),
                        "obs_mean": float(obs_mean[gi]) if math.isfinite(obs_mean[gi]) else np.nan,
                        "delta_obs": float(delta_obs[gi]) if math.isfinite(delta_obs[gi]) else np.nan,
                        "pred_std": float(pred_std[gi]),
                        "gi_synergy_score": np.nan,
                        "cell_type": q["cell_type"],
                        "method_id": str(method_id),
                    }
                )

    df = pd.DataFrame(rows, columns=list(OUTPUT_COLUMNS))
    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)
    csv_path = out_path / "perturbation_response_profile.csv"
    tsv_path = out_path / "perturbation_response_profile.tsv"
    df.to_csv(csv_path, index=False, lineterminator="\n")
    df.to_csv(tsv_path, sep="\t", index=False, lineterminator="\n")

    params_used: dict[str, Any] = {
        "accelerator": str(acc),
        "anndata_version": _pkg_version("anndata"),
        "batch_size_effective": int(bs_eff),
        "batch_size_requested": int(batch_size),
        "boundary_note": BOUNDARY_NOTE,
        "cell_type_col": str(cell_type_col),
        "cinn_cond_depth": int(cinn_cond_depth),
        "cinn_epochs": int(cinn_epochs),
        "cinn_hidden_dim": int(cinn_hidden_dim),
        "cinn_hidden_depth": int(cinn_hidden_depth),
        "cinn_loss_final": float(cinn_final_loss),
        "cinn_lr": float(cinn_lr),
        "cinn_n_flows": int(cinn_n_flows),
        "condition_col": str(condition_col),
        "control_key": str(control_key),
        "cuda_available": bool(torch.cuda.is_available()),
        "device_used": str(dev),
        "estimator": "perturbnet_scvi_conditional_flat_coupling_flow_cinn",
        "estimator_scope": "chemical_perturbation_distribution_generation_log1p_scale",
        "expression_scale": "log1p_expected_counts",
        "fp_bits": int(fp_bits),
        "method_id": str(method_id),
        "n_cells_ctrl": int(ctrl_mask.sum()),
        "n_cells_effective": int(train_adata.n_obs),
        "n_cells_input": n_cells_input,
        "n_gen_samples": int(n_gen_samples),
        "n_genes_effective": n_genes_input,
        "n_genes_input": n_genes_input,
        "n_queries_effective": len(parsed_queries),
        "n_queries_input": len(query_compounds),
        "perturbnet_version": _pkg_version("PerturbNet"),
        "python_version": sys.version.splitlines()[0],
        "rdkit_version": _pkg_version("rdkit"),
        "scvi_max_epochs": int(scvi_max_epochs),
        "scvi_n_hidden": int(scvi_n_hidden),
        "scvi_n_latent": int(scvi_n_latent),
        "scvi_n_layers": int(scvi_n_layers),
        "scvi_tools_version": _pkg_version("scvi-tools"),
        "seed": int(seed),
        "smiles_col": str(smiles_col),
        "torch_version": torch.__version__,
    }
    _write_json(params_used, out_path / "params_used.json")
    return {"table": df, "params": params_used, "csv_path": csv_path, "tsv_path": tsv_path}
