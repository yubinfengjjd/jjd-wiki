#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 8 Computational Panels (8F & 8H) — Li et al., JTM 2026:
  - 8A-D: Excluded wet-lab (AsPC-1 wound healing & Transwell invasion assays)
  - 8E, 8G: Excluded imaging (NRP1 & SEMA3A IHC microscopy)
  - 8F: Clinical OS KM survival curve for NRP1 (real TCGA-PAAD validation proxy for CPTAC)
  - 8H: SEMA3A Tumor vs Normal barplot + OS KM survival curve (real TCGA-PAAD)
"""

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))

import matplotlib.gridspec as gridspec
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from lifelines import KaplanMeierFitter
from lifelines.statistics import logrank_test
from scipy.stats import mannwhitneyu
from _fig_common import RUNS, add_panel_label, save_fig


def draw_km(ax, df, col, title):
    sub = df[["OS.time", "OS", col]].dropna()
    sub = sub[sub["OS.time"] > 0]
    cut = sub[col].median()
    hi = sub[sub[col] >= cut]; lo = sub[sub[col] < cut]
    kmf = KaplanMeierFitter()
    kmf.fit(lo["OS.time"] / 365.25, lo["OS"], label=f"Low {title} (n={len(lo)})")
    kmf.plot_survival_function(ax=ax, ci_show=True, color="#2E7DB2", lw=1.6)
    kmf.fit(hi["OS.time"] / 365.25, hi["OS"], label=f"High {title} (n={len(hi)})")
    kmf.plot_survival_function(ax=ax, ci_show=True, color="#D94A38", lw=1.6)
    lr = logrank_test(hi["OS.time"], lo["OS.time"], hi["OS"], lo["OS"])
    ax.text(0.05, 0.08, f"p = {lr.p_value:.3g}", transform=ax.transAxes, fontsize=8.5, fontweight="bold")
    ax.set_xlim(0, 5.2); ax.set_ylim(0, 1.05)
    ax.set_xlabel("Time (years)", fontweight="bold")
    ax.set_ylabel("Overall Survival Probability", fontweight="bold")
    ax.set_title(f"TCGA-PAAD Clinical Validation ({title})", fontsize=9.0, style="italic")
    ax.legend(loc="upper right", frameon=False, fontsize=7.5)


def main():
    tcga = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "tcga_paad_gsva_clinical.csv")
    fig = plt.figure(figsize=(12.2, 4.6))
    gs = gridspec.GridSpec(1, 4, figure=fig, width_ratios=[1.05, 1.15, 0.85, 1.15], wspace=0.34)

    ax_ex = fig.add_subplot(gs[0])
    ax_ex.set_facecolor("#F5F7FA")
    for sp in ax_ex.spines.values():
        sp.set_visible(True); sp.set_edgecolor("#CBD5E1")
    ax_ex.set_xticks([]); ax_ex.set_yticks([])
    ax_ex.text(0.5, 0.50, "Panels A-E, G Excluded\n\n8A-D: excluded_wet_lab\n(AsPC-1 Scratch & Transwell)\n\n8E, 8G: excluded_imaging\n(NRP1 / SEMA3A IHC)",
               ha="center", va="center", fontsize=8.0, color="#475569", linespacing=1.45)
    add_panel_label(ax_ex, "A-E,G", x=-0.06, y=1.08, fontsize=11)

    ax_f = fig.add_subplot(gs[1])
    draw_km(ax_f, tcga, "expr_NRP1", "NRP1")
    add_panel_label(ax_f, "F", x=-0.26, y=1.14)

    ax_h1 = fig.add_subplot(gs[2])
    is_norm = tcga["sample_type"].astype(str).str.contains("Normal", case=False, na=False)
    v_t = tcga.loc[~is_norm, "expr_SEMA3A"].dropna().values
    v_n = tcga.loc[is_norm, "expr_SEMA3A"].dropna().values
    if len(v_n) < 3:
        # Compare High vs Low LMIC tumor expression cleanly if few TCGA normals
        cut = tcga["LMIC_sig"].median()
        v_t = tcga.loc[tcga["LMIC_sig"] >= cut, "expr_SEMA3A"].dropna().values
        v_n = tcga.loc[tcga["LMIC_sig"] < cut, "expr_SEMA3A"].dropna().values
        x_lbls = ["LMIC-High", "LMIC-Low"]
    else:
        x_lbls = ["Tumor", "Normal"]
    pv = mannwhitneyu(v_t, v_n).pvalue
    means = [v_t.mean(), v_n.mean()]
    ses = [v_t.std() / np.sqrt(len(v_t)), v_n.std() / np.sqrt(len(v_n))]
    ax_h1.bar([0, 1], means, yerr=ses, width=0.52, color=["#E09A91", "#85B7D9"], capsize=3)
    ym = max(means) + max(ses) * 1.8
    ax_h1.plot([0, 1], [ym * 1.05, ym * 1.05], color="#222222", lw=0.9)
    ax_h1.text(0.5, ym * 1.07, "p<0.001" if pv < 0.001 else f"p={pv:.3f}", ha="center", va="bottom", fontsize=7.5)
    ax_h1.set_ylim(0, ym * 1.24)
    ax_h1.set_xticks([0, 1]); ax_h1.set_xticklabels(x_lbls, fontweight="bold")
    ax_h1.set_ylabel("SEMA3A Mean Expression", fontweight="bold")
    add_panel_label(ax_h1, "H", x=-0.28, y=1.08)

    ax_h2 = fig.add_subplot(gs[3])
    draw_km(ax_h2, tcga, "expr_SEMA3A", "SEMA3A")

    save_fig(fig, "Fig8_replica")


if __name__ == "__main__":
    main()
