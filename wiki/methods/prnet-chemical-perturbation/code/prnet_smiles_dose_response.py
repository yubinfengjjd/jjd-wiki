"""Chemical perturbation transcriptome prediction via native PRnet (SMILES FCFP4 + dose PGM, PyTorch CUDA).

Wraps the official Perturbation-Response-Prediction/PRnet model (`models.PRnet.PRnet` and RDKit
`data._utils.Drug_dose_encoder`) to train a perturbation-conditioned generative model on paired
control/treated single-cell profiles and predict unseen chemical compound + dose responses.
Outputs standard `perturbation-response-profile-table` TSV/CSV + `params_used.json` receipt.
"""
from __future__ import annotations

import importlib.metadata
import json
import math
import os
import sys
from pathlib import Path
from typing import Any, Mapping, Sequence

import anndata as ad
import numpy as np
import pandas as pd
import scipy.sparse as sp
import torch
import torch.nn as nn
import torch.nn.functional as F
from rdkit import Chem


BOUNDARY_NOTE = (
    "PRnet encodes chemical structures via RDKit Morgan FCFP4 fingerprints scaled by log10(dose + 1) "
    "and predicts single-cell Gaussian response distributions conditioned on paired unperturbed controls; "
    "unseen compound extrapolation must be benchmarked against simple baselines under Systema "
    "(perturbation-benchmark-eval) before making biological claims."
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


def _import_prnet(repo_dir: str | Path | None = None) -> tuple[Any, Any]:
    candidate = repo_dir or os.environ.get("PRNET_REPO_DIR")
    if candidate:
        p = Path(candidate).resolve()
        if not p.is_dir():
            raise FileNotFoundError("PRnet repository directory does not exist")
        if str(p) not in sys.path:
            sys.path.insert(0, str(p))
    try:
        from data._utils import Drug_dose_encoder
        from models.PRnet import PRnet
    except ImportError as exc:
        raise ImportError(
            "Unable to import native PRnet ('models.PRnet' and 'data._utils.Drug_dose_encoder'). "
            "Clone https://github.com/Perturbation-Response-Prediction/PRnet and pass repo_dir or set PRNET_REPO_DIR."
        ) from exc
    return PRnet, Drug_dose_encoder


def _validate_smiles(smiles_list: Sequence[str], comb_num: int) -> None:
    for smi in smiles_list:
        if not isinstance(smi, str) or not smi.strip():
            raise ValueError("Empty or non-string SMILES encountered")
        parts = smi.split("+") if comb_num > 1 else [smi]
        for part in parts:
            if Chem.MolFromSmiles(part.strip()) is None:
                raise ValueError(f"Invalid SMILES string rejected by RDKit: '{part}'")


def _load_chem_adata(
    adata_input: ad.AnnData | str | Path,
    *,
    condition_col: str,
    smiles_col: str,
    dose_col: str,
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
            raise ValueError("PRnet adata_input path must be a .h5ad file")
        adata = ad.read_h5ad(p)
    else:
        raise TypeError("adata_input must be an AnnData object or .h5ad path")

    if adata.n_obs < 8 or adata.n_vars < 4:
        raise ValueError("adata_input must have at least 8 cells and 4 genes")
    if adata.obs_names.has_duplicates:
        raise ValueError("adata_input contains duplicate cell identifiers")
    if adata.var_names.has_duplicates:
        raise ValueError("adata_input contains duplicate gene identifiers")
    for col in (condition_col, smiles_col, dose_col):
        if col not in adata.obs.columns:
            raise ValueError(f"adata.obs missing required column '{col}'")
    if cell_type_col not in adata.obs.columns:
        adata.obs[cell_type_col] = str(default_cell_type)

    X = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    X = np.asarray(X, dtype=np.float32)
    if not np.isfinite(X).all():
        raise ValueError("Expression matrix contains NaN or Inf values")
    if float(X.min()) < 0.0:
        raise ValueError("Expression matrix must be non-negative")

    doses = pd.to_numeric(adata.obs[dose_col], errors="raise").to_numpy(dtype=np.float64)
    if not np.isfinite(doses).all() or float(doses.min()) < 0.0:
        raise ValueError("Dose column must contain finite non-negative numbers")
    adata.obs[dose_col] = doses

    obs_order = np.argsort(adata.obs_names.astype(str).to_numpy(), kind="mergesort")
    var_order = np.argsort(adata.var_names.astype(str).to_numpy(), kind="mergesort")
    adata = adata[obs_order, var_order].copy()
    X_ord = adata.X.toarray() if sp.issparse(adata.X) else np.asarray(adata.X)
    adata.X = np.asarray(X_ord, dtype=np.float32)
    return adata


def run_prnet_smiles_dose_response(
    adata_input: ad.AnnData | str | Path,
    query_drugs: Sequence[Mapping[str, Any]],
    out_dir: str | Path,
    *,
    condition_col: str = "condition",
    smiles_col: str = "SMILES",
    dose_col: str = "dose",
    cell_type_col: str = "cell_type",
    control_key: str = "ctrl",
    default_cell_type: str = "cell_line",
    custom_split: Mapping[str, Sequence[str]] | None = None,
    comb_num: int = 1,
    hidden_layer_sizes: Sequence[int] = (128,),
    z_dimension: int = 64,
    adaptor_layer_sizes: Sequence[int] = (128,),
    comb_dimension: int = 64,
    drug_dimension: int = 1024,
    dr_rate: float = 0.05,
    n_epochs: int = 100,
    batch_size: int = 512,
    lr: float = 1e-3,
    weight_decay: float = 1e-8,
    n_mc_samples: int = 8,
    seed: int = 42,
    device: str | None = None,
    repo_dir: str | Path | None = None,
    method_id: str = "prnet-smiles-dose-response",
) -> dict[str, Any]:
    """Train native PRnet on paired control/chemical perturbation cells and predict queried drug+dose responses.

    Production defaults: n_epochs=100, batch_size=512, hidden_layer_sizes=(128,),
    z_dimension=64, adaptor_layer_sizes=(128,), comb_dimension=64, drug_dimension=1024,
    dr_rate=0.05, lr=1e-3, weight_decay=1e-8, seed=42.
    """
    if n_epochs < 1 or batch_size < 1 or n_mc_samples < 1:
        raise ValueError("n_epochs, batch_size, and n_mc_samples must be >= 1")
    if not query_drugs:
        raise ValueError("query_drugs cannot be empty")

    PRnet, Drug_dose_encoder = _import_prnet(repo_dir)
    adata = _load_chem_adata(
        adata_input,
        condition_col=condition_col,
        smiles_col=smiles_col,
        dose_col=dose_col,
        cell_type_col=cell_type_col,
        default_cell_type=default_cell_type,
    )
    n_cells_input = int(adata.n_obs)
    n_genes_input = int(adata.n_vars)
    genes = adata.var_names.astype(str).tolist()

    cond_series = adata.obs[condition_col].astype(str)
    ctrl_mask = cond_series == str(control_key)
    if not bool(ctrl_mask.any()):
        raise ValueError(f"No control cells found with {condition_col} == '{control_key}'")

    # Validate query drugs
    parsed_queries: list[dict[str, Any]] = []
    seen_q: set[str] = set()
    for q in query_drugs:
        for req_k in ("perturbation", "SMILES", "dose"):
            if req_k not in q:
                raise ValueError(f"Each query_drugs item must contain '{req_k}'")
        pname = str(q["perturbation"]).strip()
        if not pname or pname in seen_q:
            raise ValueError(f"Empty or duplicate query perturbation '{pname}'")
        seen_q.add(pname)
        dose_val = float(q["dose"])
        if not math.isfinite(dose_val) or dose_val <= 0.0:
            raise ValueError(f"Query dose for '{pname}' must be finite and > 0")
        smi_val = str(q["SMILES"]).strip()
        _validate_smiles([smi_val], comb_num=int(comb_num))
        ct_val = str(q.get("cell_type", adata.obs[cell_type_col].astype(str).iloc[0]))
        parsed_queries.append({"perturbation": pname, "SMILES": smi_val, "dose": dose_val, "cell_type": ct_val})

    # Split validation (zero cross-arm leakage)
    if custom_split is not None:
        tr_set = set(map(str, custom_split.get("train", [])))
        va_set = set(map(str, custom_split.get("val", [])))
        te_set = set(map(str, custom_split.get("test", [])))
        for arm_a, arm_b in ((tr_set, va_set), (tr_set, te_set), (va_set, te_set)):
            overlap = (arm_a & arm_b) - {str(control_key)}
            if overlap:
                raise ValueError(f"Cross-arm perturbation leakage detected in custom_split: {sorted(overlap)}")
        train_pert_mask = cond_series.isin(tr_set) & (~ctrl_mask)
    else:
        query_names = {q["perturbation"] for q in parsed_queries}
        train_pert_mask = (~ctrl_mask) & (~cond_series.isin(query_names))

    if not bool(train_pert_mask.any()):
        raise ValueError("Zero matching treated training cells after split filtering (refusing silent fallback)")

    train_treated = adata[train_pert_mask].copy()
    ctrl_adata = adata[ctrl_mask].copy()
    _validate_smiles(train_treated.obs[smiles_col].astype(str).tolist(), comb_num=int(comb_num))

    # Encode training SMILES + doses using official PRnet RDKit encoder
    train_fp = Drug_dose_encoder(
        train_treated.obs[smiles_col].astype(str).tolist(),
        train_treated.obs[dose_col].astype(float).tolist(),
        num_Bits=int(drug_dimension),
        comb_num=int(comb_num),
    ).astype(np.float32)

    # Deterministic pairing of each treated training cell to a same-cell-type control cell
    rng = np.random.default_rng(seed)
    X_ctrl_all = np.asarray(ctrl_adata.X, dtype=np.float32)
    ctrl_cts = ctrl_adata.obs[cell_type_col].astype(str).to_numpy()
    tr_cts = train_treated.obs[cell_type_col].astype(str).to_numpy()
    paired_ctrl_rows = np.empty_like(train_treated.X, dtype=np.float32)
    for i, ct in enumerate(tr_cts):
        cand = np.where(ctrl_cts == ct)[0]
        if cand.size == 0:
            raise ValueError(f"No control cells found for training cell_type '{ct}'")
        paired_ctrl_rows[i] = X_ctrl_all[cand[i % cand.size]]

    dev = torch.device(device or ("cuda" if torch.cuda.is_available() else "cpu"))
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)

    model = PRnet(
        adata=train_treated,
        x_dimension=n_genes_input,
        hidden_layer_sizes=list(hidden_layer_sizes),
        z_dimension=int(z_dimension),
        adaptor_layer_sizes=list(adaptor_layer_sizes),
        comb_dimension=int(comb_dimension),
        comb_num=int(comb_num),
        drug_dimension=int(drug_dimension),
        dr_rate=float(dr_rate),
    )
    pgm = model.get_PGM().to(dev)
    optimizer = torch.optim.Adam(pgm.parameters(), lr=float(lr), weight_decay=float(weight_decay))
    criterion = nn.GaussianNLLLoss()

    X_tr_ctrl_t = torch.tensor(paired_ctrl_rows, dtype=torch.float32, device=dev)
    X_tr_y_t = torch.tensor(np.asarray(train_treated.X, dtype=np.float32), dtype=torch.float32, device=dev)
    C_tr_t = torch.tensor(train_fp, dtype=torch.float32, device=dev)

    n_tr = X_tr_y_t.shape[0]
    bs = min(int(batch_size), n_tr)
    pgm.train()
    final_loss = float("nan")
    for _ in range(int(n_epochs)):
        perm = torch.randperm(n_tr, device=dev)
        epoch_losses: list[float] = []
        for start in range(0, n_tr, bs):
            idx = perm[start : start + bs]
            if idx.numel() < 2 and n_tr >= 2:
                continue  # BatchNorm1d inside PRnet PGM requires batch >= 2 during training
            xb = X_tr_ctrl_t[idx]
            yb = X_tr_y_t[idx]
            cb = C_tr_t[idx]
            nb = torch.randn((xb.shape[0], 10), device=dev)
            optimizer.zero_grad()
            pred = pgm(xb, cb, nb)
            mu = pred[:, :n_genes_input]
            var = F.softplus(pred[:, n_genes_input:]) + 1e-6
            loss = criterion(mu, yb, var)
            loss.backward()
            optimizer.step()
            epoch_losses.append(float(loss.detach().cpu().item()))
        if epoch_losses:
            final_loss = float(np.mean(epoch_losses))

    pgm.eval()
    rows: list[dict[str, Any]] = []
    with torch.no_grad():
        for q in parsed_queries:
            ct = q["cell_type"]
            ct_ctrl_mask = ctrl_cts == ct
            if not np.any(ct_ctrl_mask):
                raise ValueError(f"No control cells found for queried cell_type '{ct}'")
            X_c = X_ctrl_all[ct_ctrl_mask]
            ctrl_mean = X_c.mean(axis=0).astype(np.float64)

            q_fp = Drug_dose_encoder(
                [q["SMILES"]], [q["dose"]], num_Bits=int(drug_dimension), comb_num=int(comb_num)
            ).astype(np.float32)
            x_in = torch.tensor(X_c, dtype=torch.float32, device=dev)
            c_in = torch.tensor(np.repeat(q_fp, X_c.shape[0], axis=0), dtype=torch.float32, device=dev)

            mc_preds = []
            for _ in range(int(n_mc_samples)):
                n_in = torch.randn((X_c.shape[0], 10), device=dev)
                out_raw = pgm(x_in, c_in, n_in)
                mc_preds.append(out_raw[:, :n_genes_input].detach().cpu().numpy())
            stacked = np.stack(mc_preds, axis=0)  # (MC, n_ctrl, G)
            pred_mean = stacked.mean(axis=(0, 1)).astype(np.float64)
            pred_std = stacked.std(axis=(0, 1), ddof=0).astype(np.float64)
            delta_pred = pred_mean - ctrl_mean

            # Check held-out ground truth if present in input AnnData
            obs_mask = (cond_series == q["perturbation"]) & (adata.obs[cell_type_col].astype(str) == ct)
            if bool(obs_mask.any()):
                obs_mean = np.asarray(adata[obs_mask].X, dtype=np.float64).mean(axis=0)
                delta_obs = obs_mean - ctrl_mean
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
                        "ctrl_mean": float(ctrl_mean[gi]),
                        "delta_pred": float(delta_pred[gi]),
                        "obs_mean": float(obs_mean[gi]) if math.isfinite(obs_mean[gi]) else np.nan,
                        "delta_obs": float(delta_obs[gi]) if math.isfinite(delta_obs[gi]) else np.nan,
                        "pred_std": float(pred_std[gi]),
                        "gi_synergy_score": np.nan,
                        "cell_type": ct,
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
        "adaptor_layer_sizes": [int(x) for x in adaptor_layer_sizes],
        "anndata_version": _pkg_version("anndata"),
        "batch_size_effective": int(bs),
        "batch_size_requested": int(batch_size),
        "boundary_note": BOUNDARY_NOTE,
        "comb_dimension": int(comb_dimension),
        "comb_num": int(comb_num),
        "condition_col": str(condition_col),
        "control_key": str(control_key),
        "cuda_available": bool(torch.cuda.is_available()),
        "device_used": str(dev),
        "dose_col": str(dose_col),
        "dr_rate": float(dr_rate),
        "drug_dimension": int(drug_dimension),
        "estimator": "prnet_pgm_smiles_fcfp4_dose_gaussian_nll",
        "estimator_scope": "chemical_perturbation_response_prediction",
        "hidden_layer_sizes": [int(x) for x in hidden_layer_sizes],
        "lr": float(lr),
        "method_id": str(method_id),
        "n_cells_ctrl": int(ctrl_adata.n_obs),
        "n_cells_effective": int(train_treated.n_obs + ctrl_adata.n_obs),
        "n_cells_input": n_cells_input,
        "n_cells_train_treated": int(train_treated.n_obs),
        "n_epochs": int(n_epochs),
        "n_genes_effective": n_genes_input,
        "n_genes_input": n_genes_input,
        "n_mc_samples": int(n_mc_samples),
        "n_queries_effective": len(parsed_queries),
        "n_queries_input": len(query_drugs),
        "prnet_upstream_repo": "Perturbation-Response-Prediction/PRnet",
        "python_version": sys.version.splitlines()[0],
        "rdkit_version": _pkg_version("rdkit"),
        "seed": int(seed),
        "smiles_col": str(smiles_col),
        "torch_version": torch.__version__,
        "train_loss_final": float(final_loss),
        "weight_decay": float(weight_decay),
        "z_dimension": int(z_dimension),
    }
    _write_json(params_used, out_path / "params_used.json")
    return {"table": df, "params": params_used, "csv_path": csv_path, "tsv_path": tsv_path}
