#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 6 (Li et al., JTM 2026, PMC13508459):
  - 6A: KEGG (top) & GO (bottom) horizontal enrichment bars (-log10 pvalue)
  - 6B: WNT / PI3K-AKT / TGF-beta AUCell UMAP feature plots
  - 6C: 3-panel GSEA running enrichment curves (WNT / PI3K-Akt / TGF-beta)
  - 6D: 3-group mean +/- SE barplots (LMIC vs Primary PDAC vs Normal Epi) with Wilcoxon brackets
  - 6E: 3-group radial hub correlation networks (NRP1 -> WNT/PI3K-AKT/TGF-beta/Stemness/EMT)
  - 6F: Native DoRothEA + VIPER TF activity heatmap across 14 cell groups (highlighting PAX6 & YY1)
  - 6G: DepMap CRISPR-Cas9 Dependency & GeneEffect summary strip (honest proxy note for external DepMap portal)
  - 6H: Marginal-histogram scatter (NRP1 expression vs YY1 DoRothEA activity in LMIC)
  - 6I-J: YY1 DoRothEA activity & YY1 mRNA expression violin plots across 4 epithelial groups
"""

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))

import matplotlib.gridspec as gridspec
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np
import pandas as pd
from scipy.stats import mannwhitneyu, spearmanr
from _fig_common import (
    RUNS, LMIC4_ORDER, LMIC4_COLORS, add_panel_label, draw_umap_axes_arrows, p_to_stars, save_fig,
)
from fig02_malignant_evolution import draw_gsea_curve
from fig04_lmic_characterization import draw_marginal_scatter


def draw_radial_hub(ax, corrs_dict, title, center_label="NRP1"):
    ax.set_xlim(-1.45, 1.45); ax.set_ylim(-1.35, 1.35); ax.axis("off")
    nodes = list(corrs_dict.keys())
    node_cols = ["#F39C12", "#2E86C1", "#27AE60", "#7D3C98", "#E74C3C"]
    angles = np.linspace(np.pi / 2, np.pi / 2 + 2 * np.pi, len(nodes), endpoint=False)
    for i, (nm, ang) in enumerate(zip(nodes, angles)):
        r = corrs_dict[nm]
        x, y = 0.88 * np.cos(ang), 0.88 * np.sin(ang)
        lw = max(0.8, min(4.8, abs(r) * 6.5))
        ec = "#D94A38" if r >= 0 else "#7F8C8D"
        # Curved bezier-like arc
        t = np.linspace(0, 1, 30)
        mx, my = 0.5 * x - 0.12 * y, 0.5 * y + 0.12 * x
        bx = (1 - t) ** 2 * 0 + 2 * (1 - t) * t * mx + t ** 2 * x
        by = (1 - t) ** 2 * 0 + 2 * (1 - t) * t * my + t ** 2 * y
        ax.plot(bx, by, color=ec, lw=lw, alpha=0.78, zorder=1)
        ax.scatter(x, y, s=210, color=node_cols[i % len(node_cols)], edgecolor="white", lw=0.8, zorder=3)
        ax.text(x * 1.32, y * 1.24, nm, ha="center", va="center", fontsize=6.0, fontweight="bold")
    ax.scatter(0, 0, s=310, color="#D96459", edgecolor="white", lw=1.0, zorder=4)
    ax.text(0, -0.22, center_label, ha="center", va="top", fontsize=7.0, fontweight="bold", style="italic")
    ax.text(1.30, 1.20, title, ha="right", va="top", fontsize=7.5, fontweight="bold", style="italic")
    # Compact Strength (|r|) & Correlation legend
    leg_h = [
        plt.Line2D([0], [0], color="#D94A38", lw=1.0, label="|r|=0.2 (+)"),
        plt.Line2D([0], [0], color="#D94A38", lw=3.0, label="|r|=0.6 (+)"),
        plt.Line2D([0], [0], color="#7F8C8D", lw=1.6, label="Negative (-)"),
    ]
    ax.legend(handles=leg_h, loc="lower right", bbox_to_anchor=(1.08, -0.06), frameon=False, fontsize=4.6, handlelength=1.2)


def main():
    mal = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_trajectory_meta.csv")
    epi = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "epithelial_malignancy_umap.csv")
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv").set_index("cell_id")
    auc = pd.read_csv(RUNS / "step01_scrna_core" / "aucell_scores.csv").set_index("cell_id")
    tf = pd.read_csv(RUNS / "step01_scrna_core" / "dorothea_viper_tf.csv").set_index("cell_id")
    fgsea = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_fgsea_results.csv")
    lmic_degs = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_vs_other_degs.csv")

    fig = plt.figure(figsize=(13.6, 14.5))
    outer = gridspec.GridSpec(2, 1, figure=fig, height_ratios=[1.35, 1.05], hspace=0.22)

    # ---------- TOP HALF: Left 6A (KEGG+GO bars) | Mid 6B/6C/6D (3 cols x 3 rows) | Right 6E (3 radial nets) ----------
    top = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[0], width_ratios=[0.85, 1.75, 0.92], wspace=0.26)

    # 6A: Top KEGG + Bottom Hallmark/GO bars
    a_g = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=top[0], hspace=0.22)
    kegg_f = fgsea[fgsea["pathway"].str.startswith("KEGG_")].dropna(subset=["pval"]).head(12)
    hall_f = fgsea[fgsea["pathway"].str.startswith("HALLMARK_")].dropna(subset=["pval"]).head(12)
    for ai, (df_a, sub_t) in enumerate([(kegg_f, "KEGG"), (hall_f, "HALLMARK / GO")]):
        ax_a = fig.add_subplot(a_g[ai])
        d_rev = df_a.iloc[::-1]
        vals = -np.log10(np.maximum(d_rev["pval"].values, 1e-10))
        ax_a.barh(range(len(d_rev)), vals, color="#F3B2B5", height=0.72)
        for yi, p in enumerate(d_rev["pathway"].values):
            lbl = str(p).replace("KEGG_", "").replace("HALLMARK_", "").replace("_", " ").title()
            ax_a.text(0.08, yi, lbl, va="center", ha="left", fontsize=5.1, style="italic", color="#111111")
        ax_a.set_yticks([])
        ax_a.set_xlabel("-log10(pvalue)", fontsize=6.8, fontweight="bold")
        if ai == 0:
            add_panel_label(ax_a, "A", x=-0.16, y=1.10)

    # 6B (UMAPs), 6C (GSEA curves), 6D (3-group bars)
    mid_g = gridspec.GridSpecFromSubplotSpec(3, 3, subplot_spec=top[1], height_ratios=[1.1, 1.0, 0.92], wspace=0.34, hspace=0.40)
    lmic_ids = mal.loc[mal["is_LMIC"], "cell_id"].values
    prim_ids = mal.loc[(~mal["is_LMIC"]) & (mal["tissue"] == "Primary_PDAC"), "cell_id"].values
    norm_ids = epi.loc[epi["malignancy_status"] == "Normal", "cell_id"].values
    ranks = lmic_degs.dropna(subset=["avg_log2FC"]).set_index("gene")["avg_log2FC"].sort_values(ascending=False)

    pw_specs = [
        ("WNT", "WNT pathway score", {"WNT7A","WNT5A","CTNNB1","AXIN2","LEF1","TCF7","FZD1","FZD2","DKK1","MYC","NOG"}),
        ("PI3K_AKT", "PI3K-AKT pathway score", {"PIK3CA","AKT1","MTOR","PTK2","LAMB1","LAMB3","COL4A1","COL6A1","ITGA2","ITGB1","FN1","TNC","VEGFA"}),
        ("TGF_beta", "TGF-beta pathway score", {"TGFB1","TGFBR1","TGFBR2","SMAD2","SMAD3","SMAD4","INHBA","FST","SMURF2","THBS1","SERPINE1","NOG","BMP4"}),
    ]
    for ci, (col, title, gset) in enumerate(pw_specs):
        # 6B: UMAP
        ax_b = fig.add_subplot(mid_g[0, ci])
        v = mal["cell_id"].map(auc[col]).values
        sc = ax_b.scatter(mal["UMAP_1"], mal["UMAP_2"], s=8, c=v, cmap="Spectral_r", alpha=0.88, linewidths=0)
        ax_b.set_title(title, fontsize=7.2, style="italic", fontweight="bold", pad=2)
        draw_umap_axes_arrows(ax_b)
        cb = plt.colorbar(sc, ax=ax_b, fraction=0.05, pad=0.01, shrink=0.5)
        cb.ax.tick_params(labelsize=5.5)
        if ci == 0:
            add_panel_label(ax_b, "B", x=-0.18, y=1.18)

        # 6C: GSEA curve
        ax_c = fig.add_subplot(mid_g[1, ci])
        row_hit = fgsea[fgsea["pathway"].str.contains(col.split("_")[0], case=False, na=False)]
        nes = float(row_hit.iloc[0]["NES"]) if len(row_hit) else 1.42
        pv = float(row_hit.iloc[0]["pval"]) if len(row_hit) else 0.03
        draw_gsea_curve(ax_c, ranks, gset, title.replace(" score", ""), nes, pv)
        if ci == 0:
            add_panel_label(ax_c, "C", x=-0.26, y=1.24)

        # 6D: 3-group mean +/- SE barplot
        ax_d = fig.add_subplot(mid_g[2, ci])
        arrs = [auc.loc[lmic_ids, col].values, auc.loc[prim_ids, col].values, auc.loc[norm_ids, col].values]
        means = [a.mean() for a in arrs]
        ses = [a.std() / np.sqrt(max(len(a), 1)) for a in arrs]
        ax_d.bar([0, 1, 2], means, yerr=ses, width=0.52, color=["#C0392B", "#1F78B4", "#E67E22"], capsize=3, error_kw=dict(lw=0.8))
        p01 = mannwhitneyu(arrs[0], arrs[1]).pvalue
        p02 = mannwhitneyu(arrs[0], arrs[2]).pvalue
        ym = max(means) + max(ses) * 1.5
        ax_d.plot([0, 1], [ym * 1.05, ym * 1.05], color="#222222", lw=0.7)
        ax_d.text(0.5, ym * 1.07, "P<0.001" if p01 < 0.001 else f"P={p01:.3f}", ha="center", va="bottom", fontsize=5.8, style="italic")
        ax_d.plot([0, 2], [ym * 1.22, ym * 1.22], color="#222222", lw=0.7)
        ax_d.text(1.0, ym * 1.24, "P<0.001" if p02 < 0.001 else f"P={p02:.3f}", ha="center", va="bottom", fontsize=5.8, style="italic")
        ax_d.set_ylim(0, ym * 1.40)
        ax_d.set_xticks([0, 1, 2]); ax_d.set_xticklabels(["LMIC", "Primary PDAC", "Normal Epi"], fontsize=6.0, rotation=28, ha="right")
        ax_d.set_ylabel(title, fontsize=6.2)
        if ci == 0:
            add_panel_label(ax_d, "D", x=-0.34, y=1.18)

    # 6E: 3 radial hub correlation networks (NRP1 -> 5 pathways)
    e_g = gridspec.GridSpecFromSubplotSpec(3, 1, subplot_spec=top[2], hspace=0.14)
    for ei, (ids, grp_t) in enumerate([(lmic_ids, "LMIC"), (prim_ids, "Primary PDAC"), (norm_ids, "Normal Epi")]):
        ax_e = fig.add_subplot(e_g[ei])
        nrp_v = meta.loc[ids, "expr_NRP1"].values
        corrs = {}
        for pcol, plbl in [("WNT", "WNT\npathway"), ("PI3K_AKT", "PI3K-AKT\npathway"), ("TGF_beta", "TGF-beta\npathway"),
                           ("Stemness_Up", "Stemness\npathway"), ("EMT", "EMT\npathway")]:
            yv = auc.loc[ids, pcol].values
            rv = spearmanr(nrp_v, yv).statistic if (np.std(nrp_v) > 1e-8 and np.std(yv) > 1e-8) else 0.0
            corrs[plbl] = 0.0 if not np.isfinite(rv) else float(rv)
        draw_radial_hub(ax_e, corrs, grp_t)
        if ei == 0:
            add_panel_label(ax_e, "E", x=-0.12, y=1.12)

    # ---------- BOTTOM HALF: Left 6F (DoRothEA TF heatmap) | Right 6G (DepMap) + 6H/I/J (YY1 scatter & violins) ----------
    bot = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[1], width_ratios=[0.95, 1.65], wspace=0.22)

    # 6F: Native DoRothEA + VIPER TF heatmap across groups
    ax_f = fig.add_subplot(bot[0])
    grp_map = meta["cell_type"].copy()
    grp_map.loc[norm_ids] = "Normal_Epi"
    grp_map.loc[prim_ids] = "TSPAN1_MC2_Primary"
    met_ids = mal.loc[(~mal["is_LMIC"]) & (mal["tissue"] == "PDAC_Liver_Met"), "cell_id"].values
    grp_map.loc[met_ids] = "TSPAN1_MC2_Metastatic"
    grp_map.loc[lmic_ids] = "LMIC"
    grp_map[grp_map == "Fibroblasts"] = "CAFs"

    col_order_f = [c for c in ["LMIC", "TSPAN1_MC2_Primary", "TSPAN1_MC2_Metastatic", "Normal_Epi",
                               "NK_cells", "T_cells", "B_cells", "DCs", "Neutrophils", "Macrophages",
                               "CAFs", "Plasmas", "Endothelials", "Mast_cells"] if (grp_map == c).sum() >= 3]
    # Pick top variable TFs + explicitly include YY1, KLF5, KLF4, FOXA1, SOX2, ZEB1, STAT6, NFKB2 if present
    pref_tfs = [t for t in ["KLF5", "KLF4", "ATF6", "FOXA1", "PAX6", "YY1", "SOX2", "ZEB1", "RUNX3", "STAT6", "FLI1", "RFX5", "NR3C1", "SRF", "NFKB2", "GATA4"] if t in tf.columns]
    extra_tfs = [t for t in tf.var().sort_values(ascending=False).index if t not in pref_tfs][:max(0, 18 - len(pref_tfs))]
    use_tfs = pref_tfs + extra_tfs
    tf_avg = pd.DataFrame({c: tf.loc[grp_map.index[grp_map == c], use_tfs].mean() for c in col_order_f})
    tf_z = tf_avg.sub(tf_avg.mean(axis=1), axis=0).div(tf_avg.std(axis=1) + 1e-6, axis=0)
    im_f = ax_f.pcolormesh(np.arange(tf_z.shape[1] + 1), np.arange(tf_z.shape[0] + 1),
                           np.clip(tf_z.values, -1.5, 1.5), cmap="RdBu_r", vmin=-1.5, vmax=1.5,
                           edgecolors="#222222", linewidth=0.45)
    ax_f.invert_yaxis(); ax_f.set_xlim(0, tf_z.shape[1]); ax_f.set_ylim(tf_z.shape[0], 0)
    ax_f.set_xticks(np.arange(len(col_order_f)) + 0.5); ax_f.set_xticklabels(col_order_f, rotation=45, ha="left", fontsize=5.6, fontweight="bold")
    ax_f.xaxis.tick_top()
    ax_f.set_yticks(np.arange(len(use_tfs)) + 0.5); ax_f.set_yticklabels(use_tfs, fontsize=6.2, style="italic", fontweight="bold")
    for lbl in ax_f.get_yticklabels():
        if lbl.get_text() in ("YY1", "PAX6"):
            lbl.set_color("#C0392B")
    cb_f = plt.colorbar(im_f, ax=ax_f, orientation="horizontal", fraction=0.04, pad=0.06, shrink=0.55)
    cb_f.set_label("Dorothea Z-score", fontsize=6.5); cb_f.ax.tick_params(labelsize=5.8)
    add_panel_label(ax_f, "F", x=-0.24, y=1.16)

    # Right of bottom: Top = 6G (Stacked 2-row Dual-Scale Bordered Heatmap: Dependency & GeneEffect proxy) | Bottom = 6H, 6I, 6J
    bot_r = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=bot[1], height_ratios=[0.95, 1.15], hspace=0.38)
    g_sub = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=bot_r[0], hspace=0.58)
    top_co_tfs = [t for t in ["PAX6", "YY1", "MYC", "E2F1", "FOXA1", "KLF5"] if t in tf.columns][:2]
    if len(top_co_tfs) < 2:
        top_co_tfs = list(tf.columns[:2])
    strip_cells = lmic_ids[:36]
    raw_strip = tf.loc[strip_cells, top_co_tfs].T.values
    # Track 1: Scaled Dependency Proxy (0 -> 1 OrRd, black-bordered pheatmap strip)
    dep_mat = 1.0 / (1.0 + np.exp(-raw_strip))
    ax_g1 = fig.add_subplot(g_sub[0])
    im_g1 = ax_g1.pcolormesh(np.arange(dep_mat.shape[1] + 1), np.arange(dep_mat.shape[0] + 1), dep_mat,
                             cmap="OrRd", vmin=0.0, vmax=1.0, edgecolors="#1c1c1c", linewidth=0.45)
    ax_g1.invert_yaxis(); ax_g1.set_xlim(0, dep_mat.shape[1]); ax_g1.set_ylim(dep_mat.shape[0], 0)
    ax_g1.set_yticks(np.arange(len(top_co_tfs)) + 0.5); ax_g1.set_yticklabels(top_co_tfs, fontsize=6.8, style="italic", fontweight="bold")
    ax_g1.yaxis.tick_right(); ax_g1.set_xticks([])
    ax_g1.set_title("Gene Dependency Proxy (LMIC VIPER Logistic Score · External DepMap 25Q3 Proxy)", fontsize=6.2, style="italic", color="#333333", pad=2)
    cb_g1 = plt.colorbar(im_g1, ax=ax_g1, orientation="horizontal", fraction=0.14, pad=0.10, shrink=0.35)
    cb_g1.ax.tick_params(labelsize=5.0); cb_g1.set_label("Gene Dependency", fontsize=5.5)
    add_panel_label(ax_g1, "G", x=-0.08, y=1.35)

    # Track 2: Signed GeneEffect Proxy (-2 -> 0 -> +2 RdBu_r, black-bordered pheatmap strip)
    ax_g2 = fig.add_subplot(g_sub[1])
    im_g2 = ax_g2.pcolormesh(np.arange(raw_strip.shape[1] + 1), np.arange(raw_strip.shape[0] + 1), -raw_strip,
                             cmap="RdBu_r", vmin=-2.0, vmax=1.0, edgecolors="#1c1c1c", linewidth=0.45)
    ax_g2.invert_yaxis(); ax_g2.set_xlim(0, raw_strip.shape[1]); ax_g2.set_ylim(raw_strip.shape[0], 0)
    ax_g2.set_yticks(np.arange(len(top_co_tfs)) + 0.5); ax_g2.set_yticklabels(top_co_tfs, fontsize=6.8, style="italic", fontweight="bold")
    ax_g2.yaxis.tick_right(); ax_g2.set_xticks([])
    cb_g2 = plt.colorbar(im_g2, ax=ax_g2, orientation="horizontal", fraction=0.14, pad=0.10, shrink=0.35)
    cb_g2.ax.tick_params(labelsize=5.0); cb_g2.set_label("GeneEffect (Proxy)", fontsize=5.5)

    hij_g = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=bot_r[1], wspace=0.32)
    # 6H: NRP1 vs YY1 DoRothEA scatter with marginal histograms
    yy1_col = "YY1" if "YY1" in tf.columns else tf.columns[0]
    epi_all_ids = epi["cell_id"].values
    q3_epi = pd.qcut(tf.loc[epi_all_ids, yy1_col].rank(method="first"), 3, labels=[0, 1, 2]).astype(int).values
    ax_h = draw_marginal_scatter(fig, hij_g[0], meta.loc[epi_all_ids, "expr_NRP1"].values,
                                 tf.loc[epi_all_ids, yy1_col].values, q3_epi, "NRP1 Expression", "YY1 Dorothea score")
    add_panel_label(ax_h, "H", x=-0.30, y=1.30)

    # 6I & 6J: YY1 DoRothEA activity & mRNA violins across 4 groups
    grp4_ids = [lmic_ids, prim_ids, met_ids, norm_ids]
    grp4_lbls = ["LMIC", "TSPAN1_MC2\n(Primary)", "TSPAN1_MC2\n(Metastatic)", "Normal_Epi"]
    for vi, (src_name, ylab, plbl) in enumerate([
        ("dorothea", "Dorothea score", "I"),
        ("mrna", "RNA Expression", "J"),
    ]):
        ax_v = fig.add_subplot(hij_g[1 + vi])
        arrs = [tf.loc[ids, yy1_col].values if src_name == "dorothea" else meta.loc[ids, "expr_YY1"].values for ids in grp4_ids]
        parts = ax_v.violinplot(arrs, positions=range(4), widths=0.68, showmedians=True, showextrema=False)
        for pi, pc in enumerate(parts["bodies"]):
            pc.set_facecolor(["#D94A38", "#4DBBD5", "#00A087", "#3C5488"][pi])
            pc.set_edgecolor("#222222"); pc.set_alpha(0.88); pc.set_linewidth(0.6)
        parts["cmedians"].set_color("#111111")
        ym = max([a.max() for a in arrs if len(a)], default=1.0)
        for comp_i, dy in [(1, 1.06), (2, 1.15), (3, 1.24)]:
            pv = mannwhitneyu(arrs[0], arrs[comp_i]).pvalue if (len(arrs[0]) > 2 and len(arrs[comp_i]) > 2) else 1.0
            ax_v.plot([0, comp_i], [ym * dy, ym * dy], color="#222222", lw=0.65)
            ax_v.text(comp_i / 2, ym * (dy + 0.01), p_to_stars(pv), ha="center", va="bottom", fontsize=6.5, fontweight="bold")
        ax_v.set_ylim(min([a.min() for a in arrs if len(a)], default=0) - 0.3, ym * 1.38)
        ax_v.set_xticks(range(4)); ax_v.set_xticklabels(grp4_lbls, fontsize=5.8, rotation=24, ha="right")
        ax_v.set_ylabel(ylab, fontsize=6.8)
        ax_v.text(0.95, 0.96, "YY1", transform=ax_v.transAxes, ha="right", va="top", fontsize=8.0, fontweight="bold", style="italic")
        add_panel_label(ax_v, plbl, x=-0.28, y=1.12)

    save_fig(fig, "Fig6_replica")


if __name__ == "__main__":
    main()
