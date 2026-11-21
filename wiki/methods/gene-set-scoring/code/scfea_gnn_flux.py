"""scFEA-style PyTorch metabolic flux & stoichiometry balance neural inference.

Adapted from Alghamdi et al. (scFEA, Genome Research 2021) & Li et al., JTM 2026 (Fig 7A):
learns non-negative module reaction fluxes from single-cell gene expression subject to
stoichiometric mass-balance and non-negativity constraints.
"""
from __future__ import annotations

import numpy as np
import pandas as pd
import torch
import torch.nn as nn


DEFAULT_MODULES = {
    "Glycolysis_G6P_Pyruvate": ["PKM", "GAPDH", "ENO1", "PGK1"],
    "Pyruvate_Lactate": ["LDHA", "LDHB"],
    "TCA_Citrate_2OG": ["CS", "IDH1", "IDH2"],
    "TCA_Succinate_Malate": ["SDHA", "FH", "MDH2"],
    "DeNovo_Lipogenesis_FA": ["ACLY", "ACACA", "FASN"],
    "Glutaminolysis": ["SLC1A5", "GLS"],
    "Serine_OneCarbon": ["PHGDH", "SHMT2", "MTHFD2"],
    "Methionine_SAM": ["MAT2A"],
    "Pentose_Phosphate": ["G6PD"],
    "Nucleotide_Synthesis": ["TYMS", "RRM1", "RRM2"],
}


class _ModuleFluxNet(nn.Module):
    def __init__(self, in_dims: list[int], hidden: int = 8):
        super().__init__()
        self.nets = nn.ModuleList([
            nn.Sequential(nn.Linear(d, hidden), nn.Tanh(), nn.Linear(hidden, 1), nn.Softplus())
            for d in in_dims
        ])

    def forward(self, xs: list[torch.Tensor]) -> torch.Tensor:
        return torch.cat([net(x) for net, x in zip(self.nets, xs)], dim=1)


def run_scfea_gnn_flux(
    counts_df: pd.DataFrame,
    *,
    modules: dict[str, list[str]] | None = None,
    epochs: int = 35,
    lr: float = 0.01,
    seed: int = 42,
) -> dict[str, pd.DataFrame]:
    torch.manual_seed(int(seed))
    np.random.seed(int(seed))
    if modules is None:
        modules = DEFAULT_MODULES

    raw = counts_df.to_numpy(dtype=np.float32).T
    lib = np.maximum(raw.sum(axis=1, keepdims=True), 1.0)
    lognorm = np.log1p(raw / lib * 1e4)
    g2i = {g: i for i, g in enumerate(counts_df.index.astype(str))}

    active_mods, xs, target_scale = [], [], []
    for mname, glist in modules.items():
        idxs = [g2i[g] for g in glist if g in g2i]
        if not idxs:
            continue
        sub = lognorm[:, idxs]
        active_mods.append(mname)
        xs.append(torch.tensor(sub, dtype=torch.float32))
        target_scale.append(sub.mean(axis=1))

    if len(active_mods) < 2:
        raise ValueError("Fewer than 2 metabolic modules matched expression matrix genes")

    target_t = torch.tensor(np.column_stack(target_scale), dtype=torch.float32)
    # Stoichiometric coupling matrix (n_metabolites x n_modules): chain balance across core carbon hubs
    n_m = len(active_mods)
    S = np.zeros((max(2, n_m - 1), n_m), dtype=np.float32)
    for k in range(S.shape[0]):
        S[k, k] = 1.0
        S[k, k + 1] = -1.0
    S_t = torch.tensor(S, dtype=torch.float32)

    model = _ModuleFluxNet([x.shape[1] for x in xs])
    opt = torch.optim.Adam(model.parameters(), lr=float(lr))
    for _ in range(int(epochs)):
        opt.zero_grad()
        flux = model(xs)
        bal = flux @ S_t.T
        loss_bal = (bal ** 2).mean()
        loss_expr = ((flux - target_t) ** 2).mean()
        loss = loss_expr + 0.25 * loss_bal
        loss.backward()
        opt.step()

    with torch.no_grad():
        flux_np = model(xs).numpy()
        bal_np = (flux_np @ S.T)

    flux_df = pd.DataFrame(flux_np, columns=active_mods)
    flux_df.insert(0, "cell_id", counts_df.columns.astype(str))
    bal_cols = [f"Balance_{i+1}" for i in range(bal_np.shape[1])]
    bal_df = pd.DataFrame(bal_np, columns=bal_cols)
    bal_df.insert(0, "cell_id", counts_df.columns.astype(str))
    return {"flux": flux_df, "balance": bal_df}
