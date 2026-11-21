"""CellPhoneDB-style permutation statistical ligand-receptor communication test.

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 5A-top): evaluates sender-receiver
ligand-receptor co-expression with random cell-label permutation null distribution and >=5% expression gate.
"""
from __future__ import annotations

import numpy as np
import pandas as pd


DEFAULT_LR_PAIRS = [
    ("SEMA3A", "NRP1"), ("SEMA3A", "NRP2"), ("SEMA3A", "PLXNA1"), ("VEGFA", "NRP1"),
    ("VEGFA", "KDR"), ("TGFB1", "TGFBR1"), ("TGFB1", "TGFBR2"), ("COL1A1", "CD44"),
    ("COL1A2", "CD44"), ("COL1A1", "ITGB1"), ("COL4A1", "ITGA2"), ("FN1", "CD44"),
    ("FN1", "ITGB1"), ("MIF", "CD74"), ("MIF", "CXCR4"), ("SPP1", "CD44"), ("MDK", "NCL"),
]


def run_cellphonedb_perm_lr(
    counts_df: pd.DataFrame,
    meta_df: pd.DataFrame,
    *,
    group_col: str = "cell_type",
    lr_pairs: list[tuple[str, str]] | None = None,
    min_pct: float = 0.05,
    n_perm: int = 100,
    seed: int = 42,
) -> pd.DataFrame:
    if lr_pairs is None:
        lr_pairs = DEFAULT_LR_PAIRS
    raw = counts_df.to_numpy(dtype=float).T  # cells x genes
    lib = np.maximum(raw.sum(axis=1, keepdims=True), 1.0)
    X = np.log1p(raw / lib * 1e4)
    g2i = {g: i for i, g in enumerate(counts_df.index.astype(str))}
    groups = meta_df[group_col].astype(str).to_numpy()
    uniq_g = sorted(np.unique(groups).tolist())
    rng = np.random.default_rng(int(seed))
    perms = [rng.permutation(groups) for _ in range(int(n_perm))]

    rows = []
    for lig, rec in lr_pairs:
        if lig not in g2i or rec not in g2i:
            continue
        xl, xr = X[:, g2i[lig]], X[:, g2i[rec]]
        for s in uniq_g:
            ms = groups == s
            if (xl[ms] > 0).mean() < min_pct:
                continue
            mu_l = xl[ms].mean()
            for r in uniq_g:
                mr = groups == r
                if (xr[mr] > 0).mean() < min_pct:
                    continue
                obs = 0.5 * (mu_l + xr[mr].mean())
                ge = sum(1 for pg in perms if 0.5 * (xl[pg == s].mean() + xr[pg == r].mean()) >= obs)
                pval = (ge + 1.0) / (n_perm + 1.0)
                rows.append({
                    "sender": s, "receiver": r, "ligand": lig, "receptor": rec,
                    "mean_expr": round(float(obs), 4), "pval": round(float(pval), 4),
                    "significant": bool(pval < 0.05),
                })
    return pd.DataFrame(rows)
