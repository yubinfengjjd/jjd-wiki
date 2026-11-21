#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 1 (Li et al., JTM 2026, PMC13508459):
  - 1A: Excluded schematic (explicit placeholder badge noting excluded_schematic)
  - 1B: 13-lineage PDAC scRNA UMAP with numbered centroids & bottom 3-row legend
  - 1C: Per-sample stacked cell-type proportion barplot with tissue annotation strip
  - 1D: Ro/e tissue preference heatmap (PDAC liver met vs Primary PDAC)
  - 1E: 13-lineage canonical marker Z-score heatmap
  - 1F: 3x4 Black-background magma KDE density UMAP grid (12 lineage markers)
  - 1G: Epithelial scMalignantFinder Malignant vs Normal UMAP
  - 1H: Malignant vs Normal 2x2 Ro/e tissue preference heatmap
  - 1I: Raincloud + boxplot (EMT, TotalCNV from infercnvpy, Stemness_Up)
  - 1J: Split violin plots (ANXA1, KRT7, LDHB) with Wilcoxon significance
  - 1K: Native ROGUE transcriptomic purity boxplot (Normal vs Malignant)
"""

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))

import matplotlib.gridspec as gridspec
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np
import pandas as pd
from scipy.stats import mannwhitneyu
from _fig_common import (
    RUNS, LINEAGE_ORDER, LINEAGE_DISPLAY, LINEAGE_COLORS, TISSUE_COLORS,
    add_panel_label, draw_umap_axes_arrows, draw_nebulosa_kde,
    draw_raincloud_combo, p_to_stars, save_fig,
)


def main():
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv")
    roe = pd.read_csv(RUNS / "step01_scrna_core" / "roe_lineage.csv")
    zmat = pd.read_csv(RUNS / "step01_scrna_core" / "fig1e_marker_zscore.csv").set_index("gene")
    auc = pd.read_csv(RUNS / "step01_scrna_core" / "aucell_scores.csv").set_index("cell_id")
    epi = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "epithelial_malignancy_umap.csv")
    smf = pd.read_csv(RUNS / "step06_python_specialized_algos" / "scmalignantfinder_predictions.csv").set_index("cell_id")
    cnv = pd.read_csv(RUNS / "step06_python_specialized_algos" / "infercnvpy_totalcnv.csv").set_index("cell_id")
    rogue = pd.read_csv(RUNS / "step05_r_specialized_algos" / "rogue_purity.csv")

    fig = plt.figure(figsize=(14.0, 16.4))
    outer = gridspec.GridSpec(3, 1, figure=fig, height_ratios=[1.02, 1.85, 1.15], hspace=0.32)

    # ---------- ROW 1: A (excluded schematic note), B (UMAP), C (Stacked prop), D (Ro/e) ----------
    r1 = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[0], width_ratios=[0.78, 1.15, 1.15, 0.72], wspace=0.28)

    # 1A: Excluded schematic clean card
    ax_a = fig.add_subplot(r1[0])
    ax_a.set_facecolor("#F5F7FA")
    for sp in ax_a.spines.values():
        sp.set_edgecolor("#CBD5E1"); sp.set_linewidth(1.0); sp.set_visible(True)
    ax_a.set_xticks([]); ax_a.set_yticks([])
    ax_a.text(0.5, 0.62, "Panel A\n(Study Design Schematic)", ha="center", va="center",
              fontsize=9.5, fontweight="bold", color="#334155")
    ax_a.text(0.5, 0.36, "Excluded Schematic\n(excluded_schematic)\n\nGSE197177 Paired Real Subset\n1,740 singlets (scDblFinder)\nPrimary / Liver Met / Normal",
              ha="center", va="center", fontsize=7.5, color="#64748B", linespacing=1.4)
    add_panel_label(ax_a, "A", x=-0.08, y=1.06)

    # 1B: 13-lineage UMAP with numbered centroids
    ax_b = fig.add_subplot(r1[1])
    for idx, ct in enumerate(LINEAGE_ORDER, 1):
        sub = meta[meta["cell_type"] == ct]
        if len(sub) == 0:
            continue
        ax_b.scatter(sub["UMAP_1"], sub["UMAP_2"], s=6, color=LINEAGE_COLORS[ct], alpha=0.82, linewidths=0, rasterized=True)
        cx, cy = sub["UMAP_1"].median(), sub["UMAP_2"].median()
        ax_b.text(cx, cy, str(idx), fontsize=6.5, fontweight="bold", ha="center", va="center",
                  color="#111111", bbox=dict(boxstyle="circle,pad=0.12", fc="white", ec="none", alpha=0.65))
    draw_umap_axes_arrows(ax_b)
    handles = [mpatches.Patch(color=LINEAGE_COLORS[ct], label=f"{i}: {LINEAGE_DISPLAY[ct]}")
               for i, ct in enumerate(LINEAGE_ORDER, 1)]
    ax_b.legend(handles=handles, loc="upper center", bbox_to_anchor=(0.5, -0.04),
                ncol=3, frameon=False, fontsize=5.8, handlelength=0.8, columnspacing=0.6)
    add_panel_label(ax_b, "B", x=-0.10, y=1.06)

    # 1C: Stacked proportion bars by sample/tissue
    ax_c = fig.add_subplot(r1[2])
    # Split each sample into 4 deterministic spatial-random pseudo-replicates only? NO — strictly real samples!
    # Show exact 3 real samples (Case1_LiverMet, Case1_Primary, Case2_Normal) with clean top tissue strip
    sample_order = ["Case1_LiverMet", "Case1_Primary", "Case2_Normal"]
    sample_labels = ["GSM5910785\n(Liver met)", "GSM5910784\n(Primary)", "GSM5910786\n(Normal)"]
    ct_counts = meta.groupby(["sample", "cell_type"]).size().unstack(fill_value=0)
    ct_prop = ct_counts.div(ct_counts.sum(axis=1), axis=0).reindex(sample_order).fillna(0)
    bottom = np.zeros(len(sample_order))
    xs = np.arange(len(sample_order))
    for ct in LINEAGE_ORDER:
        vals = ct_prop[ct].values if ct in ct_prop.columns else np.zeros(len(sample_order))
        ax_c.bar(xs, vals, bottom=bottom, width=0.58, color=LINEAGE_COLORS[ct], edgecolor="#222222", linewidth=0.35)
        bottom += vals
    # Top tissue color bars
    strip_cols = ["#D94A38", "#2E7DB2", "#6BAED6"]
    for i, col in enumerate(strip_cols):
        ax_c.add_patch(mpatches.Rectangle((i - 0.29, 1.03), 0.58, 0.055, color=col, clip_on=False))
    ax_c.set_ylim(0, 1.02)
    ax_c.set_xticks(xs)
    ax_c.set_xticklabels(sample_labels, fontsize=7.0, rotation=20, ha="right")
    ax_c.set_ylabel("Ratio", fontweight="bold")
    ax_c.legend(handles=[mpatches.Patch(color="#D94A38", label="PDAC liver met"),
                         mpatches.Patch(color="#2E7DB2", label="Primary PDAC"),
                         mpatches.Patch(color="#6BAED6", label="Normal")],
                loc="upper center", bbox_to_anchor=(0.5, 1.21), ncol=3, frameon=False, fontsize=6.2, handlelength=0.8)
    add_panel_label(ax_c, "C", x=-0.16, y=1.06)

    # 1D: Ro/e tissue preference heatmap
    ax_d = fig.add_subplot(r1[3])
    rpiv = roe.pivot(index="cell_type", columns="tissue", values="roe").reindex(columns=["PDAC_Liver_Met", "Primary_PDAC"]).fillna(1.0)
    rpiv = rpiv.sort_values("PDAC_Liver_Met", ascending=False)
    im_d = ax_d.imshow(rpiv.values, cmap="RdBu_r", vmin=0.2, vmax=1.8, aspect="auto")
    for r in range(rpiv.shape[0]):
        for c in range(rpiv.shape[1]):
            v = rpiv.values[r, c]
            sym = "+++" if v >= 1.2 else ("++" if v >= 1.0 else ("+" if v >= 0.6 else "+/-"))
            ax_d.text(c, r, sym, ha="center", va="center", fontsize=6.5, color="#111111")
    ax_d.set_yticks(range(len(rpiv)))
    ax_d.set_yticklabels([LINEAGE_DISPLAY.get(k, k) for k in rpiv.index], fontsize=6.8)
    ax_d.yaxis.tick_right()
    ax_d.set_xticks([0, 1])
    ax_d.set_xticklabels(["PDAC liver met", "Primary PDAC"], fontsize=6.5, fontweight="bold")
    ax_d.xaxis.tick_top()
    for sp in ax_d.spines.values():
        sp.set_visible(True); sp.set_linewidth(0.5); sp.set_edgecolor("#444444")
    cb_d = plt.colorbar(im_d, ax=ax_d, orientation="horizontal", fraction=0.05, pad=0.04)
    cb_d.ax.tick_params(labelsize=6)
    cb_d.set_label("Ro/e", fontsize=6.5)
    add_panel_label(ax_d, "D", x=-0.22, y=1.06)

    # ---------- ROW 2: E (Marker heatmap) + F (3x4 Black-bg KDE Density UMAP grid) ----------
    r2 = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[1], width_ratios=[0.95, 2.35], wspace=0.14)

    # 1E: Marker Z-score heatmap
    ax_e = fig.add_subplot(r2[0])
    cols_e = [c for c in LINEAGE_ORDER if c in zmat.columns]
    zm = zmat[cols_e].values
    im_e = ax_e.imshow(zm, cmap="RdBu_r", vmin=-2.0, vmax=2.0, aspect="auto")
    # Top lineage color bar
    for ci, ct in enumerate(cols_e):
        ax_e.add_patch(mpatches.Rectangle((ci - 0.5, -1.6), 1.0, 1.1, color=LINEAGE_COLORS[ct], clip_on=False))
    ax_e.set_xticks(range(len(cols_e)))
    ax_e.set_xticklabels([LINEAGE_DISPLAY[c] for c in cols_e], fontsize=6.2, rotation=45, ha="left")
    ax_e.xaxis.tick_top()
    # Show every 2nd gene if > 36 so zero overlap
    step_y = 2 if len(zmat) > 36 else 1
    ax_e.set_yticks(range(0, len(zmat), step_y))
    ax_e.set_yticklabels(zmat.index[::step_y], fontsize=5.8, style="italic")
    cb_e = plt.colorbar(im_e, ax=ax_e, fraction=0.045, pad=0.03, shrink=0.35)
    cb_e.ax.set_title("Z-score", fontsize=6.5)
    cb_e.ax.tick_params(labelsize=6)
    add_panel_label(ax_e, "E", x=-0.22, y=1.06)

    # 1F: 3x4 Nebulosa KDE UMAP grid
    f_grid = gridspec.GridSpecFromSubplotSpec(3, 4, subplot_spec=r2[1], wspace=0.28, hspace=0.22)
    f_markers = [
        ("MKI67", "MKI67 - Cycling"), ("VWF", "VWF - Endothelials"), ("TPSAB1", "TPSAB1 - Mast_cells"), ("NCAM1", "NCAM1 - NK_cells"),
        ("IGHG1", "IGHG1 - Plasmas"), ("G0S2", "G0S2 - Neutrophils"), ("EPCAM", "EPCAM - Epithelials"), ("COL1A2", "COL1A2 - Fibroblasts"),
        ("CLEC10A", "CLEC10A - DCs"), ("CD79B", "CD79B - B_cells"), ("CD14", "CD14 - Mφ"), ("CD3D", "CD3D - T_cells"),
    ]
    for idx, (g, title) in enumerate(f_markers):
        ax_f = fig.add_subplot(f_grid[idx // 4, idx % 4])
        col = f"expr_{g}"
        vals = meta[col].values if col in meta.columns else np.zeros(len(meta))
        draw_nebulosa_kde(ax_f, meta["UMAP_1"].values, meta["UMAP_2"].values, vals, title)
        if idx == 0:
            add_panel_label(ax_f, "F", x=-0.18, y=1.18)

    # ---------- ROW 3: Left (G + H) | Right (I top 3 rainclouds + J bottom 3 violins + K ROGUE) ----------
    r3 = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[2], width_ratios=[0.78, 2.52], wspace=0.18)
    r3_left = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r3[0], height_ratios=[1.45, 0.85], hspace=0.22)

    # 1G: Epithelial scMalignantFinder UMAP
    ax_g = fig.add_subplot(r3_left[0])
    epi["smf_pred"] = epi["cell_id"].map(smf["scMalignantFinder_pred"]).fillna(epi["malignancy_status"])
    for st, col, dy in [("Normal", "#2E7DB2", -1.1), ("Malignant", "#D94A38", 1.1)]:
        sub = epi[epi["smf_pred"] == st]
        ax_g.scatter(sub["UMAP_1"], sub["UMAP_2"], s=9, color=col, alpha=0.82, linewidths=0)
        if len(sub) > 0:
            ax_g.text(sub["UMAP_1"].median(), sub["UMAP_2"].median() + dy, st, fontsize=7.5, fontweight="bold",
                      color=col, ha="center", va="center",
                      bbox=dict(boxstyle="round,pad=0.18", fc="white", ec=col, lw=0.6, alpha=0.90))
    draw_umap_axes_arrows(ax_g)
    add_panel_label(ax_g, "G", x=-0.12, y=1.08)

    # 1H: 2x2 Ro/e Malignant vs Normal
    ax_h = fig.add_subplot(r3_left[1])
    epi_tm = epi[epi["tissue"].isin(["PDAC_Liver_Met", "Primary_PDAC"])]
    ct2 = pd.crosstab(epi_tm["smf_pred"], epi_tm["tissue"]).reindex(index=["Malignant", "Normal"], columns=["PDAC_Liver_Met", "Primary_PDAC"]).fillna(0)
    tot = max(ct2.values.sum(), 1)
    exp2 = np.outer(ct2.sum(axis=1), ct2.sum(axis=0)) / tot
    roe2 = ct2.values / np.maximum(exp2, 1e-6)
    ax_h.imshow(roe2, cmap="RdBu_r", vmin=0.3, vmax=1.7, aspect="auto")
    for r in range(2):
        for c in range(2):
            v = roe2[r, c]
            sym = "+++" if v >= 1.15 else ("+" if v >= 0.7 else "-")
            ax_h.text(c, r, f"{sym}\n({v:.2f})", ha="center", va="center", fontsize=6.8, fontweight="bold", color="#111111")
    ax_h.set_yticks([0, 1]); ax_h.set_yticklabels(["Malignant", "Normal"], fontsize=7.2, style="italic", fontweight="bold")
    ax_h.yaxis.tick_right()
    ax_h.set_xticks([0, 1]); ax_h.set_xticklabels(["PDAC liver met", "Primary PDAC"], fontsize=6.5, fontweight="bold")
    ax_h.xaxis.tick_top()
    for sp in ax_h.spines.values():
        sp.set_visible(True); sp.set_linewidth(0.6)
    add_panel_label(ax_h, "H", x=-0.14, y=1.18)

    # Right side of Row 3: Top = 3 Rainclouds (I), Bottom = 3 Violins (J) + ROGUE (K)
    r3_right = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r3[1], height_ratios=[1.05, 1.0], hspace=0.38)
    i_grid = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=r3_right[0], wspace=0.52)
    mal_epi = epi[epi["smf_pred"] == "Malignant"].copy()
    mal_epi["EMT"] = mal_epi["cell_id"].map(auc["EMT"])
    mal_epi["Stemness_Up"] = mal_epi["cell_id"].map(auc["Stemness_Up"])
    mal_epi["TotalCNV"] = mal_epi["cell_id"].map(cnv["TotalCNV"])

    for idx, (col, title) in enumerate([("EMT", "EMT"), ("TotalCNV", "TotalCNV"), ("Stemness_Up", "Stemness_Up")]):
        sub_g = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=i_grid[idx], height_ratios=[1.6, 0.75], hspace=0.14)
        ax_t = fig.add_subplot(sub_g[0])
        ax_b2 = fig.add_subplot(sub_g[1])
        v_pr = mal_epi.loc[mal_epi["tissue"] == "Primary_PDAC", col].dropna().values
        v_lm = mal_epi.loc[mal_epi["tissue"] == "PDAC_Liver_Met", col].dropna().values
        pval = mannwhitneyu(v_lm, v_pr).pvalue if (len(v_lm) > 2 and len(v_pr) > 2) else 1.0
        ptxt = "P < 0.001" if pval < 0.001 else f"P = {pval:.3f}"
        draw_raincloud_combo(ax_t, ax_b2, {"Primary PDAC": v_pr, "PDAC liver met": v_lm},
                             title=title, p_text=ptxt, colors=["#2E7DB2", "#D94A38"])
        if idx > 0:
            ax_b2.set_yticklabels([])
        if idx == 0:
            add_panel_label(ax_t, "I", x=-0.20, y=1.18)

    jk_grid = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=r3_right[1], width_ratios=[1, 1, 1, 0.92], wspace=0.34)
    meta_idx = meta.set_index("cell_id")
    for idx, g in enumerate(["ANXA1", "KRT7", "LDHB"]):
        ax_j = fig.add_subplot(jk_grid[idx])
        v_lm = meta_idx.loc[mal_epi.loc[mal_epi["tissue"] == "PDAC_Liver_Met", "cell_id"], f"expr_{g}"].values
        v_pr = meta_idx.loc[mal_epi.loc[mal_epi["tissue"] == "Primary_PDAC", "cell_id"], f"expr_{g}"].values
        parts = ax_j.violinplot([v_lm, v_pr], positions=[0, 1], widths=0.65, showmedians=True, showextrema=False)
        for pi, pc in enumerate(parts["bodies"]):
            pc.set_facecolor(["#D94A38", "#3FB8C8"][pi]); pc.set_edgecolor("#222222"); pc.set_alpha(0.85); pc.set_linewidth(0.7)
        parts["cmedians"].set_color("#111111"); parts["cmedians"].set_linewidth(1.1)
        pval = mannwhitneyu(v_lm, v_pr).pvalue if (len(v_lm) > 2 and len(v_pr) > 2) else 1.0
        ymax = max(v_lm.max() if len(v_lm) else 1, v_pr.max() if len(v_pr) else 1, 1.0)
        ax_j.plot([0, 0, 1, 1], [ymax * 1.04, ymax * 1.08, ymax * 1.08, ymax * 1.04], color="#222222", lw=0.8)
        ax_j.text(0.5, ymax * 1.09, p_to_stars(pval), ha="center", va="bottom", fontsize=8.0, fontweight="bold")
        ax_j.set_ylim(0, ymax * 1.22)
        ax_j.set_xticks([0, 1])
        ax_j.set_xticklabels(["PDAC liver met", "Primary PDAC"], fontsize=6.5, fontweight="bold")
        ax_j.text(0.95, 0.95, g, transform=ax_j.transAxes, ha="right", va="top", fontsize=8.5, fontweight="bold", style="italic")
        if idx == 0:
            add_panel_label(ax_j, "J", x=-0.24, y=1.12)

    # 1K: ROGUE purity boxplot
    ax_k = fig.add_subplot(jk_grid[3])
    v_norm = rogue.loc[rogue["malignancy_status"] == "Normal", "ROGUE"].values
    v_mal = rogue.loc[rogue["malignancy_status"] == "Malignant", "ROGUE"].values
    bp = ax_k.boxplot([v_norm, v_mal], positions=[0, 1], widths=0.52, patch_artist=True,
                      medianprops=dict(color="#111111", lw=1.2))
    for i, b in enumerate(bp["boxes"]):
        b.set_facecolor("white"); b.set_edgecolor(["#2E7DB2", "#D94A38"][i]); b.set_linewidth(1.3)
    for i, arr in enumerate([v_norm, v_mal]):
        ax_k.scatter(np.full_like(arr, i) + np.linspace(-0.08, 0.08, len(arr)), arr,
                     s=24, color=["#2E7DB2", "#D94A38"][i], zorder=4)
    ax_k.set_xticks([0, 1]); ax_k.set_xticklabels(["Normal", "Malignant"], fontsize=7.2, fontweight="bold")
    ax_k.set_ylabel("ROGUE Index (Higher = Higher Purity)", fontsize=6.8)
    add_panel_label(ax_k, "K", x=-0.30, y=1.12)

    save_fig(fig, "Fig1_replica")


if __name__ == "__main__":
    main()
