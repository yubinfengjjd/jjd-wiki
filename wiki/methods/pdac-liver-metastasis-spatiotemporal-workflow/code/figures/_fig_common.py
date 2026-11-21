#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Shared palette, typography, data loaders, and publication-grade panel primitives
for 2026-li-pdac-lmic (JTM 2026, PMC13508459).
Zero hardcoded drive letters — always resolves paths from PAPER_ROOT.
"""

import os
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np
import pandas as pd
from scipy.stats import gaussian_kde, mannwhitneyu, kruskal, spearmanr

plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "font.size": 8.5,
    "axes.titlesize": 9.5,
    "axes.titleweight": "bold",
    "axes.labelsize": 8.5,
    "xtick.labelsize": 7.5,
    "ytick.labelsize": 7.5,
    "legend.fontsize": 7.5,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "savefig.dpi": 300,
    "figure.facecolor": "white",
    "axes.facecolor": "white",
})

ROOT = Path(os.environ.get("PAPER_ROOT", "."))
RUNS = ROOT / "runs"
EXTRACTED = ROOT / "extracted"
OUT_FIGS = ROOT / "review" / "figures"
OUT_PANELS = ROOT / "review" / "panels"
OUT_COMPARE = ROOT / "review" / "compare"
for _d in (OUT_FIGS, OUT_PANELS, OUT_COMPARE):
    _d.mkdir(parents=True, exist_ok=True)

# Exact paper palettes sampled from Fig 1-8
TISSUE_COLORS = {
    "PDAC_Liver_Met": "#D94A38",
    "PDAC liver met": "#D94A38",
    "Primary_PDAC": "#2E7DB2",
    "Primary PDAC": "#2E7DB2",
    "Normal_Pancreas": "#6BAED6",
    "Normal": "#2E7DB2",
    "Malignant": "#D94A38",
}

LINEAGE_ORDER = [
    "NK_cells", "T_cells", "B_cells", "DCs", "Macrophages", "Neutrophils",
    "Epithelials", "Fibroblasts", "Plasmas", "Cyclings_T", "Endothelials",
    "Cycling_Eps", "Mast_cells",
]
LINEAGE_DISPLAY = {k: ("Mφ" if k == "Macrophages" else k) for k in LINEAGE_ORDER}
LINEAGE_COLORS = {
    "NK_cells": "#4DBBD5",
    "T_cells": "#3C73A8",
    "B_cells": "#F2C14E",
    "DCs": "#77AC30",
    "Macrophages": "#8C96C6",
    "Neutrophils": "#E68A3E",
    "Epithelials": "#F4B183",
    "Fibroblasts": "#D94A38",
    "Plasmas": "#7E6148",
    "Cyclings_T": "#2F6690",
    "Endothelials": "#5BB381",
    "Cycling_Eps": "#C9B037",
    "Mast_cells": "#C0392B",
}

MAL_SUB_ORDER = ["TSPAN1_MC2", "SRGN_MC1", "AKR1C2_MC3", "SERPINA3_MC4"]
MAL_SUB_COLORS = {
    "TSPAN1_MC2": "#D94A38",
    "SRGN_MC1": "#357EBD",
    "AKR1C2_MC3": "#E69F00",
    "SERPINA3_MC4": "#4DAF4A",
}

LMIC4_ORDER = ["LMIC", "TSPAN1_MC2_Primary", "TSPAN1_MC2_Metastatic", "Normal_Eps"]
LMIC4_COLORS = {
    "LMIC": "#D94A38",
    "TSPAN1_MC2_Primary": "#5BB381",
    "TSPAN1_MC2_Metastatic": "#357EBD",
    "Normal_Eps": "#F4B183",
}


def add_panel_label(ax, label: str, x: float = -0.10, y: float = 1.07, fontsize: float = 13):
    ax.text(x, y, label, transform=ax.transAxes, fontsize=fontsize, fontweight="bold",
            va="top", ha="left", color="#111111")


def draw_umap_axes_arrows(ax, x_label="UMAP_1", y_label="UMAP_2"):
    ax.set_xticks([])
    ax.set_yticks([])
    for sp in ("top", "right", "bottom", "left"):
        ax.spines[sp].set_visible(False)
    ax.annotate("", xy=(0.22, 0.02), xytext=(0.02, 0.02), xycoords="axes fraction",
                arrowprops=dict(arrowstyle="-|>", color="#111111", lw=1.0))
    ax.annotate("", xy=(0.02, 0.22), xytext=(0.02, 0.02), xycoords="axes fraction",
                arrowprops=dict(arrowstyle="-|>", color="#111111", lw=1.0))
    ax.text(0.12, -0.02, x_label, transform=ax.transAxes, fontsize=6.5, ha="center", va="top")
    ax.text(-0.02, 0.12, y_label, transform=ax.transAxes, fontsize=6.5, ha="right", va="center", rotation=90)


def draw_nebulosa_kde(ax, x, y, val, title, cmap="magma", vmin=None, vmax=None):
    """Black-background weighted 2D KDE density UMAP (matching Fig 1F, 5B, 7E)."""
    ax.set_facecolor("#08040C")
    x = np.asarray(x, dtype=float)
    y = np.asarray(y, dtype=float)
    val = np.asarray(val, dtype=float)
    pos = np.maximum(val, 0.0)
    if pos.sum() > 1e-9 and len(x) > 10:
        # Weighted KDE via Gaussian kernel on 64x64 grid for crisp density contours
        gx = np.linspace(x.min() - 0.5, x.max() + 0.5, 64)
        gy = np.linspace(y.min() - 0.5, y.max() + 0.5, 64)
        bw_x = max(0.35, (x.max() - x.min()) * 0.055)
        bw_y = max(0.35, (y.max() - y.min()) * 0.055)
        # Evaluate weighted density at cell coordinates
        dx = (x[:, None] - x[None, :]) / bw_x
        dy = (y[:, None] - y[None, :]) / bw_y
        K = np.exp(-0.5 * (dx * dx + dy * dy))
        dens = (K @ pos) / (K.sum(axis=1) + 1e-8)
    else:
        dens = pos
    order = np.argsort(dens)
    sc = ax.scatter(x[order], y[order], c=dens[order], s=7.5, cmap=cmap,
                    vmin=0 if vmin is None else vmin, vmax=vmax, linewidths=0, rasterized=True)
    ax.set_title(title, fontsize=8.0, fontweight="bold", style="italic", pad=3)
    ax.set_xticks([]); ax.set_yticks([])
    for sp in ax.spines.values():
        sp.set_visible(False)
    cb = plt.colorbar(sc, ax=ax, fraction=0.05, pad=0.02, shrink=0.65)
    cb.ax.tick_params(labelsize=6)
    cb.ax.set_title("Density", fontsize=6, pad=2)
    return sc


def draw_raincloud_combo(ax_top, ax_bot, groups_dict, title="", p_text=None, colors=None):
    """Overlapping KDE density + rug on top, horizontal boxplots below (matching Fig 1I, 2H, 5C)."""
    names = list(groups_dict.keys())
    if colors is None:
        colors = ["#2E7DB2", "#D94A38", "#E69F00"]
    all_v = np.concatenate([np.asarray(v, dtype=float) for v in groups_dict.values() if len(v) > 0])
    all_v = all_v[np.isfinite(all_v)]
    lo, hi = np.percentile(all_v, 1), np.percentile(all_v, 99)
    pad = (hi - lo) * 0.12 + 1e-4
    xs = np.linspace(lo - pad, hi + pad, 200)
    for i, nm in enumerate(names):
        v = np.asarray(groups_dict[nm], dtype=float)
        v = v[np.isfinite(v)]
        if len(v) < 3 or np.std(v) < 1e-9:
            continue
        col = colors[i % len(colors)]
        kde = gaussian_kde(v)
        ys = kde(xs)
        ax_top.fill_between(xs, 0, ys, color=col, alpha=0.52, lw=0)
        ax_top.plot(xs, ys, color=col, lw=1.1)
        # Rug ticks
        sub_rug = v[::max(1, len(v) // 60)]
        ax_top.plot(sub_rug, np.full_like(sub_rug, -0.05 * ys.max()), "|", color=col, ms=3, alpha=0.6)
    ax_top.set_xlim(lo - pad, hi + pad)
    ax_top.set_yticks([])
    ax_top.spines["left"].set_visible(False)
    ax_top.set_title(title, fontsize=8.5, style="italic", fontweight="bold", pad=3)
    ax_top.tick_params(axis="x", labelsize=6.5)

    # Bottom horizontal boxplots
    data_list = [np.asarray(groups_dict[nm], dtype=float) for nm in names]
    bp = ax_bot.boxplot(data_list, vert=False, widths=0.55, patch_artist=True, showfliers=False,
                        medianprops=dict(color="white", lw=1.2))
    for i, patch in enumerate(bp["boxes"]):
        col = colors[i % len(colors)]
        patch.set_facecolor(col); patch.set_alpha(0.75); patch.set_edgecolor(col)
    for i, w in enumerate(bp["whiskers"]):
        col = colors[(i // 2) % len(colors)]
        w.set_color(col); w.set_lw(0.9)
    for i, c in enumerate(bp["caps"]):
        c.set_visible(False)
    ax_bot.set_xlim(lo - pad, hi + pad)
    ax_bot.set_yticks(range(1, len(names) + 1))
    ax_bot.set_yticklabels(names, fontsize=7.0, fontweight="bold")
    ax_bot.set_xticks([])
    for sp in ("top", "right", "bottom", "left"):
        ax_bot.spines[sp].set_visible(False)
    if p_text:
        ax_bot.text(1.02, 0.5, p_text, transform=ax_bot.transAxes, fontsize=7.0,
                    fontweight="bold", va="center", ha="left", rotation=-90)


def p_to_stars(p: float) -> str:
    if not np.isfinite(p):
        return "ns"
    if p < 1e-4:
        return "****"
    if p < 1e-3:
        return "***"
    if p < 1e-2:
        return "**"
    if p < 0.05:
        return "*"
    return "ns"


def save_fig(fig, stem: str, is_panel: bool = False):
    out_dir = OUT_PANELS if is_panel else OUT_FIGS
    png_p = out_dir / f"{stem}.png"
    fig.savefig(png_p, dpi=220, bbox_inches="tight", facecolor="white")
    plt.close(fig)
    print(f"  [saved] {png_p}", flush=True)
    return png_p
