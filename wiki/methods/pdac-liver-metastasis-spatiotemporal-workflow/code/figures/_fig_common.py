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


def assert_heatmap_nonzero_variance(mat, row_names, panel_name: str, min_std: float = 1e-6):
    """Hard gate: forbid zero-variance / all-zero dead color bands in any heatmap."""
    arr = np.asarray(mat, dtype=float)
    stds = np.nanstd(arr, axis=1)
    bad = [str(row_names[i]) for i, s in enumerate(stds) if (not np.isfinite(s)) or s <= min_std]
    if bad:
        raise ValueError(f"[{panel_name}] Heatmap dead-band gate FAILED: zero-variance rows={bad}")


def assert_series_distinct(arr_a, arr_b, panel_name: str):
    """Hard gate: forbid duplicating identical series across two supposedly distinct comparison panels."""
    a = np.asarray(arr_a, dtype=float)
    b = np.asarray(arr_b, dtype=float)
    if a.shape == b.shape and np.allclose(a, b, rtol=1e-5, atol=1e-6, equal_nan=True):
        raise ValueError(f"[{panel_name}] Duplicate-series gate FAILED: two comparison panels received identical data")


def draw_grouped_gradient_bars(ax, groups_spec, xlabel="-log10(p.adjust)", title_bottom=None, font_size=5.6):
    """
    Exact 1:1 horizontal barplot matching Fig 2J & Fig 3I/3J:
      - Left vertical colored group strips with rotated white/bold group labels
      - Within-group descending bars shaded from saturated (top) to light tint (bottom)
      - Full pathway names left-aligned starting cleanly at x=0 inside/across the bars
    groups_spec: list of (group_name, base_hex, [(label, score), ...]) ordered TOP -> BOTTOM.
    """
    from matplotlib.colors import to_rgb
    rows = []
    spans = []
    cur = 0
    for gname, ghex, items in groups_spec:
        items_sorted = sorted(items, key=lambda kv: kv[1], reverse=True)
        n = len(items_sorted)
        if n == 0:
            continue
        rgb = np.array(to_rgb(ghex))
        for k, (lbl, val) in enumerate(items_sorted):
            # Dark -> light lightness gradient within group
            t = 0.0 if n == 1 else (k / max(n - 1, 1)) * 0.58
            col = rgb * (1.0 - t) + np.ones(3) * t
            rows.append((lbl, float(val), tuple(col)))
        spans.append((cur, cur + n - 1, gname, ghex))
        cur += n + 0.45  # small clean gap between groups

    # Compute y positions (top at y=0, inverted)
    y_coords = []
    y_ptr = 0.0
    span_ys = []
    idx = 0
    for _, _, gname, ghex in spans:
        # find count
        pass
    # Cleaner single pass for exact y coords with inter-group gaps
    y_coords, labels, scores, colors, span_ys = [], [], [], [], []
    y_ptr = 0.0
    for gname, ghex, items in groups_spec:
        items_sorted = sorted(items, key=lambda kv: kv[1], reverse=True)
        n = len(items_sorted)
        if n == 0:
            continue
        rgb = np.array(to_rgb(ghex))
        y_start = y_ptr
        for k, (lbl, val) in enumerate(items_sorted):
            t = 0.0 if n == 1 else (k / max(n - 1, 1)) * 0.58
            col = tuple(rgb * (1.0 - t) + np.ones(3) * t)
            y_coords.append(y_ptr)
            labels.append(lbl)
            scores.append(float(val))
            colors.append(col)
            y_ptr += 1.0
        span_ys.append((y_start - 0.38, y_ptr - 0.62, gname, ghex))
        y_ptr += 0.55

    max_v = max(scores) if scores else 1.0
    ax.barh(y_coords, scores, color=colors, height=0.78, edgecolor="none")
    for y, lbl in zip(y_coords, labels):
        ax.text(max_v * 0.025, y, lbl, va="center", ha="left", fontsize=font_size, color="#111111", fontweight="medium")
    # Left vertical colored group strips
    strip_w = max_v * 0.11
    for y0, y1, gname, ghex in span_ys:
        rect = mpatches.FancyBboxPatch(
            (-strip_w * 1.15, y0), strip_w * 0.92, y1 - y0,
            boxstyle="round,pad=0.02,rounding_size=0.06",
            facecolor=ghex, edgecolor="none", clip_on=False,
        )
        ax.add_patch(rect)
        ax.text(-strip_w * 0.69, 0.5 * (y0 + y1), gname, ha="center", va="center",
                rotation=90, fontsize=font_size * 0.92, fontweight="bold", color="white", clip_on=False)

    ax.invert_yaxis()
    ax.set_xlim(0, max_v * 1.16)
    ax.set_ylim(y_ptr - 0.1, -0.75)
    ax.set_yticks([])
    ax.spines["left"].set_visible(False)
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.set_xlabel(xlabel, fontsize=7.0, fontweight="bold")
    ax.tick_params(axis="x", labelsize=6.0)
    if title_bottom:
        ax.text(0.98, 0.02, title_bottom, transform=ax.transAxes, ha="right", va="bottom",
                fontsize=6.4, fontweight="bold", style="italic")


def draw_seq_motif_logo(ax, ppm_dict, title="Motif Logo for MA0095.2 YY1"):
    """True proportional stacked-letter Sequence Motif Logo (ggseqlogo/logomaker style) via vector TextPath."""
    from matplotlib.textpath import TextPath
    from matplotlib.transforms import Affine2D
    from matplotlib.patches import PathPatch
    from matplotlib.font_manager import FontProperties

    bases = ["A", "C", "G", "T"]
    cols = {"A": "#E66155", "C": "#4C8AC6", "G": "#F2B632", "T": "#4DAF7C"}
    fp = FontProperties(family="DejaVu Sans", weight="bold")
    n_pos = len(ppm_dict["A"])
    for pos in range(n_pos):
        probs = np.array([ppm_dict[b][pos] for b in bases], dtype=float)
        probs = probs / np.maximum(probs.sum(), 1e-12)
        entropy = -np.sum(np.where(probs > 0, probs * np.log2(np.maximum(probs, 1e-12)), 0.0))
        ic = max(0.0, 2.0 - entropy)
        heights = probs * ic
        order = np.argsort(heights)  # shortest at bottom, tallest at top
        y_base = 0.0
        for idx in order:
            h = float(heights[idx])
            if h < 0.03:
                continue
            b = bases[idx]
            tp = TextPath((0, 0), b, size=1.0, prop=fp)
            bb = tp.get_extents()
            sx = 0.86 / max(bb.width, 1e-6)
            sy = h / max(bb.height, 1e-6)
            tr = (Affine2D()
                  .translate(-bb.x0, -bb.y0)
                  .scale(sx, sy)
                  .translate(pos + 1 - 0.43, y_base))
            ax.add_patch(PathPatch(tr.transform_path(tp), facecolor=cols[b], edgecolor="none", lw=0))
            y_base += h
    ax.set_xlim(0.35, n_pos + 0.65)
    ax.set_ylim(0, 2.08)
    ax.set_xticks(range(1, n_pos + 1))
    ax.set_xlabel("Position", fontsize=7.5, style="italic", fontweight="bold")
    ax.set_ylabel("Bits", fontsize=7.5, style="italic", fontweight="bold")
    ax.set_title(title, fontsize=8.8, fontweight="bold")
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)


def draw_chord_diagram(ax, edges, node_colors, title="SEMA3A-NRP1"):
    """True circular CellChat-style Chord Diagram with outer sector arcs & quadratic Bezier ribbons."""
    from matplotlib.path import Path as MplPath
    from matplotlib.patches import PathPatch, Wedge

    nodes = list(dict.fromkeys([u for u, v, w in edges] + [v for u, v, w in edges]))
    if not nodes:
        ax.axis("off")
        return
    # Total degree per node for sector arc width
    deg = {n: 0.0 for n in nodes}
    for u, v, w in edges:
        deg[u] += w
        deg[v] += w
    tot = sum(deg.values()) + 1e-9
    gap_deg = 4.5
    avail_deg = 360.0 - gap_deg * len(nodes)
    sectors = {}
    cur = 90.0
    for n in nodes:
        span = max(8.0, avail_deg * (deg[n] / tot))
        sectors[n] = (cur, cur + span)
        cur += span + gap_deg
    # Normalize back into 360
    scale = (360.0 - gap_deg * len(nodes)) / sum(s[1] - s[0] for s in sectors.values())
    cur = 90.0
    for n in nodes:
        span = (sectors[n][1] - sectors[n][0]) * scale
        sectors[n] = (cur, cur + span)
        cur += span + gap_deg

    # Draw outer sector wedges + radial labels
    for i, n in enumerate(nodes):
        a0, a1 = sectors[n]
        col = node_colors.get(n, plt.cm.tab20(i % 20))
        ax.add_patch(Wedge((0, 0), 1.0, a0, a1, width=0.075, facecolor=col, edgecolor="white", lw=0.6))
        mid = np.deg2rad(0.5 * (a0 + a1))
        lx, ly = 1.13 * np.cos(mid), 1.13 * np.sin(mid)
        rot = np.rad2deg(mid)
        if 90 < (rot % 360) < 270:
            rot += 180
        ax.text(lx, ly, n, ha="center", va="center", rotation=rot, fontsize=5.8, fontweight="bold")

    # Track consumed angle along each sector for non-overlapping ribbons
    cursor = {n: sectors[n][0] for n in nodes}
    for u, v, w in sorted(edges, key=lambda x: -x[2]):
        su = (sectors[u][1] - sectors[u][0]) * (w / max(deg[u], 1e-9))
        sv = (sectors[v][1] - sectors[v][0]) * (w / max(deg[v], 1e-9))
        u0, u1 = cursor[u], cursor[u] + su
        v0, v1 = cursor[v], cursor[v] + sv
        cursor[u] = u1
        cursor[v] = v1
        r = 0.915
        p0 = (r * np.cos(np.deg2rad(u0)), r * np.sin(np.deg2rad(u0)))
        p1 = (r * np.cos(np.deg2rad(u1)), r * np.sin(np.deg2rad(u1)))
        q0 = (r * np.cos(np.deg2rad(v0)), r * np.sin(np.deg2rad(v0)))
        q1 = (r * np.cos(np.deg2rad(v1)), r * np.sin(np.deg2rad(v1)))
        # Arc along source sector -> bezier through center -> arc along target sector -> bezier back
        verts = [p0, p1, (0.0, 0.0), q0, q1, (0.0, 0.0), p0]
        codes = [MplPath.MOVETO, MplPath.LINETO, MplPath.CURVE3, MplPath.CURVE3, MplPath.LINETO, MplPath.CURVE3, MplPath.CURVE3]
        col = node_colors.get(u, "#D94A38")
        ax.add_patch(PathPatch(MplPath(verts, codes), facecolor=col, edgecolor=col, alpha=0.58, lw=0.4))

    ax.set_xlim(-1.38, 1.38)
    ax.set_ylim(-1.38, 1.38)
    ax.set_aspect("equal")
    ax.axis("off")
    ax.set_title(title, fontsize=8.0, fontweight="bold", style="italic")


def save_fig(fig, stem: str, is_panel: bool = False):
    out_dir = OUT_PANELS if is_panel else OUT_FIGS
    png_p = out_dir / f"{stem}.png"
    fig.savefig(png_p, dpi=220, bbox_inches="tight", facecolor="white")
    plt.close(fig)
    print(f"  [saved] {png_p}", flush=True)
    return png_p
