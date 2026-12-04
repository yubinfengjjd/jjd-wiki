"""CellPhoneDB-style permutation statistical ligand-receptor communication test (simplified surrogate).

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 5A-top): evaluates sender-receiver
ligand-receptor mean co-expression with random cell-label permutation null distribution,
>=min_pct expression gate, and BH-FDR adjustment.
Three-layer governance compliant:
- Zero paper-hardcoded LR pairs as silent default: caller MUST pass explicit `lr_pairs`.
- Production default `n_perm=1000` (tests override explicitly), `alpha=0.05`.
- Symmetric dual-entry `cell_id`/index alignment, finite non-negative input guards,
  canonical sorting, honest `estimator='simplified_mean_expr_perm_lr_surrogate'`, and full `params_used`.
"""
from __future__ import annotations

import numpy as np
import pandas as pd


def _bh_adjust(pvals: np.ndarray) -> np.ndarray:
    p = np.asarray(pvals, dtype=float)
    n = len(p)
    if n == 0:
        return np.array([], dtype=float)
    order = np.argsort(p, kind="mergesort")
    ranked = p[order]
    adj = np.empty(n, dtype=float)
    adj[-1] = min(1.0, ranked[-1])
    for i in range(n - 2, -1, -1):
        adj[i] = min(adj[i + 1], ranked[i] * n / (i + 1))
    out = np.empty(n, dtype=float)
    out[order] = np.clip(adj, 0.0, 1.0)
    return out


def _align_meta(counts_df: pd.DataFrame, meta_df: pd.DataFrame, cell_id_col: str | None) -> tuple[pd.DataFrame, str]:
    if not isinstance(counts_df, pd.DataFrame) or counts_df.shape[0] < 2 or counts_df.shape[1] < 2:
        raise ValueError("counts_df must be a DataFrame with >= 2 genes and >= 2 cells")
    if not isinstance(meta_df, pd.DataFrame) or len(meta_df) == 0:
        raise ValueError("meta_df must be a non-empty DataFrame")

    cell_ids = counts_df.columns.tolist()
    if any(pd.isna(c) or not str(c).strip() for c in cell_ids):
        raise ValueError("counts_df contains missing or blank cell column names")
    cell_ids_str = [str(c) for c in cell_ids]
    if len(set(cell_ids_str)) != len(cell_ids_str):
        raise ValueError("counts_df contains duplicate cell column names")

    gene_ids = counts_df.index.tolist()
    if any(pd.isna(g) or not str(g).strip() for g in gene_ids):
        raise ValueError("counts_df contains missing or blank gene row names")
    if len(set(str(g) for g in gene_ids)) != len(gene_ids):
        raise ValueError("counts_df contains duplicate gene row names")

    try:
        arr = counts_df.to_numpy(dtype=float)
    except (ValueError, TypeError) as exc:
        raise ValueError("counts_df must contain numeric expression counts") from exc
    if not np.isfinite(arr).all():
        raise ValueError("counts_df contains non-finite values (NaN/Inf)")
    if (arr < 0).any():
        raise ValueError("counts_df contains negative count values")

    has_explicit_idx = not isinstance(meta_df.index, pd.RangeIndex)
    if cell_id_col is not None:
        if cell_id_col not in meta_df.columns:
            raise ValueError(f"Declared cell_id_col {cell_id_col!r} absent from meta_df")
        raw_ids = meta_df[cell_id_col]
        key_source = f"column:{cell_id_col}"
    elif "cell_id" in meta_df.columns:
        raw_ids = meta_df["cell_id"]
        key_source = "column:cell_id"
    elif has_explicit_idx:
        raw_ids = pd.Series(meta_df.index, index=meta_df.index)
        key_source = "index"
    else:
        raw_ids = None
        key_source = "positional"

    if raw_ids is not None and has_explicit_idx and key_source != "index":
        idx_s = pd.Series(meta_df.index)
        if idx_s.isna().any() or idx_s.astype(str).str.strip().eq("").any() or idx_s.astype(str).duplicated().any():
            raise ValueError(f"meta_df explicit index contains missing or duplicate cell IDs ({key_source})")
        idx_vals = idx_s.astype(str).tolist()
        if raw_ids.isna().any():
            raise ValueError(f"meta_df contains missing cell IDs ({key_source})")
        if idx_vals != raw_ids.astype(str).tolist():
            raise ValueError(f"meta_df explicit index disagrees with {key_source}; refusing ambiguous alignment")

    if raw_ids is not None:
        if raw_ids.isna().any() or raw_ids.astype(str).str.strip().eq("").any():
            raise ValueError(f"meta_df contains missing or blank cell IDs ({key_source})")
        id_vals = raw_ids.astype(str).tolist()
        if len(set(id_vals)) != len(id_vals):
            raise ValueError(f"meta_df contains duplicate cell IDs ({key_source})")
        id_set = set(id_vals)
        miss = [c for c in cell_ids_str if c not in id_set]
        if miss:
            raise ValueError(f"meta_df is missing {len(miss)} cell IDs present in counts_df ({key_source}; first: {miss[0]!r})")
        pos_map = {cid: i for i, cid in enumerate(id_vals)}
        aligned = meta_df.iloc[[pos_map[c] for c in cell_ids_str]].copy()
        aligned.index = pd.Index(cell_ids_str, name="cell_id")
    else:
        if len(meta_df) != counts_df.shape[1]:
            raise ValueError(f"meta_df row count ({len(meta_df)}) must equal counts_df columns ({counts_df.shape[1]})")
        aligned = meta_df.copy()
        aligned.index = pd.Index(cell_ids_str, name="cell_id")

    return aligned, key_source


def run_cellphonedb_perm_lr(
    counts_df: pd.DataFrame,
    meta_df: pd.DataFrame,
    *,
    group_col: str = "cell_type",
    lr_pairs: list[tuple[str, str]] | None = None,
    min_pct: float = 0.05,
    n_perm: int = 1000,
    seed: int = 42,
    alpha: float = 0.05,
    cell_id_col: str | None = None,
) -> dict:
    if lr_pairs is None or len(lr_pairs) == 0:
        raise ValueError("lr_pairs must be explicitly provided as a non-empty sequence of (ligand, receptor) pairs")
    if isinstance(n_perm, bool) or not isinstance(n_perm, (int, np.integer)) or int(n_perm) < 10:
        raise ValueError("n_perm must be an integer >= 10")
    if isinstance(seed, bool) or not isinstance(seed, (int, np.integer)):
        raise ValueError("seed must be an integer")
    if not isinstance(min_pct, (int, float, np.number)) or isinstance(min_pct, bool) or not np.isfinite(min_pct) or min_pct < 0 or min_pct > 1:
        raise ValueError("min_pct must be a finite number in [0, 1]")
    if not isinstance(alpha, (int, float, np.number)) or isinstance(alpha, bool) or not np.isfinite(alpha) or alpha <= 0 or alpha > 1:
        raise ValueError("alpha must be a finite number in (0, 1]")

    norm_pairs: list[tuple[str, str]] = []
    for item in lr_pairs:
        if not isinstance(item, (tuple, list)) or len(item) != 2:
            raise ValueError(f"Each entry in lr_pairs must be a 2-tuple (ligand, receptor); got {item!r}")
        lig, rec = str(item[0]).strip(), str(item[1]).strip()
        if not lig or not rec:
            raise ValueError(f"lr_pairs contains blank ligand/receptor: {item!r}")
        norm_pairs.append((lig, rec))

    aligned_meta, key_source = _align_meta(counts_df, meta_df, cell_id_col)
    if group_col not in aligned_meta.columns:
        raise ValueError(f"group_col {group_col!r} absent from meta_df")
    raw_grp = aligned_meta[group_col]
    if raw_grp.isna().any() or raw_grp.astype(str).str.strip().eq("").any():
        raise ValueError(f"meta_df[{group_col!r}] contains missing or blank group labels")

    raw = counts_df.to_numpy(dtype=float).T  # cells x genes
    lib = np.maximum(raw.sum(axis=1, keepdims=True), 1.0)
    X = np.log1p(raw / lib * 1e4)
    g2i = {str(g): i for i, g in enumerate(counts_df.index)}
    groups = raw_grp.astype(str).to_numpy()
    uniq_g = sorted(np.unique(groups).tolist())
    if len(uniq_g) < 2:
        raise ValueError(f"Need at least 2 distinct cell groups in {group_col!r}; found {len(uniq_g)}")

    rng = np.random.default_rng(int(seed))
    perms = [rng.permutation(groups) for _ in range(int(n_perm))]

    n_pairs_input = len(norm_pairs)
    matched_pairs = []
    skipped_pairs = []
    rows = []
    for lig, rec in norm_pairs:
        if lig not in g2i or rec not in g2i:
            skipped_pairs.append(f"{lig}_{rec}")
            continue
        matched_pairs.append(f"{lig}_{rec}")
        xl, xr = X[:, g2i[lig]], X[:, g2i[rec]]
        for s in uniq_g:
            ms = groups == s
            if (xl[ms] > 0).mean() < float(min_pct):
                continue
            mu_l = float(xl[ms].mean())
            for r in uniq_g:
                mr = groups == r
                if (xr[mr] > 0).mean() < float(min_pct):
                    continue
                obs = 0.5 * (mu_l + float(xr[mr].mean()))
                ge = sum(1 for pg in perms if 0.5 * (xl[pg == s].mean() + xr[pg == r].mean()) >= obs)
                pval = (ge + 1.0) / (int(n_perm) + 1.0)
                rows.append({
                    "sender": s,
                    "receiver": r,
                    "ligand": lig,
                    "receptor": rec,
                    "mean_expr": round(float(obs), 4),
                    "pval": round(float(pval), 6),
                    "significant": bool(pval < float(alpha)),
                })

    if rows:
        res_df = pd.DataFrame(rows)
        res_df["padj_bh"] = np.round(_bh_adjust(res_df["pval"].to_numpy(dtype=float)), 6)
        res_df["significant_bh"] = res_df["padj_bh"] < float(alpha)
        res_df = res_df.sort_values(
            ["pval", "padj_bh", "sender", "receiver", "ligand", "receptor"],
            ascending=[True, True, True, True, True, True],
            kind="mergesort",
        ).reset_index(drop=True)
    else:
        res_df = pd.DataFrame(columns=["sender", "receiver", "ligand", "receptor", "mean_expr", "pval", "padj_bh", "significant", "significant_bh"])

    params_used = {
        "group_col": group_col,
        "min_pct": float(min_pct),
        "n_perm": int(n_perm),
        "alpha": float(alpha),
        "seed": int(seed),
        "cell_id_alignment": key_source,
        "n_cells": int(counts_df.shape[1]),
        "n_genes": int(counts_df.shape[0]),
        "n_groups": int(len(uniq_g)),
        "n_pairs_input": int(n_pairs_input),
        "n_pairs_matched": int(len(matched_pairs)),
        "n_pairs_skipped": int(len(skipped_pairs)),
        "n_dyads_tested": int(len(res_df)),
        "n_sig_nominal": int(res_df["significant"].sum()) if len(res_df) else 0,
        "n_sig_bh": int(res_df["significant_bh"].sum()) if len(res_df) else 0,
        "numpy_version": np.__version__,
        "pandas_version": pd.__version__,
        "estimator": "simplified_mean_expr_perm_lr_surrogate",
    }
    return {"results": res_df, "params_used": params_used}
