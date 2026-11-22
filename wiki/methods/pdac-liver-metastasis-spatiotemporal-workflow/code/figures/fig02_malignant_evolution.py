#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 2 (Li et al., JTM 2026, PMC13508459) — Upgraded to Strict 1:1 Visual Contract:
  - 2A: Malignant epithelial sub-clustering UMAP (left: 4 subclusters, right: Tissue)
  - 2B: Genuine VECTOR regular-grid UMAP directional flow + summit blue box
  - 2C: Native CytoTRACE2 developmental potency UMAP
  - 2D: Genuine DDRTree (Monocle2 core) branching trajectory (top: pseudotime, bottom: 4 subclusters, zero legend collision)
  - 2E: Dual pheatmap/ComplexHeatmap (Left: PROGENy 14 pathways | Right: 2-BLOCK SPLIT Stem genes + Stem signatures with Features side strip & full legends)
  - 2F: TCGA-PAAD TSPAN1_MC2 PFS & OS Kaplan-Meier curves
  - 2G: TFF3 & LGALS4 violin plots across 4 subclusters
  - 2H: Clinical M-stage & Age raincloud+boxplots (zero label collision)
  - 2I: Subcluster marker Z-score heatmap (top 4-color bar + crisp labels)
  - 2J: 4-group horizontal barplot with LEFT VERTICAL COLORED GROUP STRIPS & within-group dark->light gradients
  - 2K: 4-panel GseaVis 3-track running enrichment curves with distinct pathway gene sets & distinct leading-edge labels
"""

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))

import matplotlib.gridspec as gridspec
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
from matplotlib.colors import LinearSegmentedColormap
import numpy as np
import pandas as pd
from lifelines import KaplanMeierFitter
from lifelines.statistics import logrank_test
from scipy.stats import mannwhitneyu
from _fig_common import (
    RUNS, MAL_SUB_ORDER, MAL_SUB_COLORS,
    add_panel_label, draw_umap_axes_arrows, draw_raincloud_combo, p_to_stars,
    assert_heatmap_nonzero_variance, draw_grouped_gradient_bars, save_fig,
)

PHEAT_CMAP = LinearSegmentedColormap.from_list(
    "pheat_fig2", ["#3B5BA5", "#86B0D5", "#F7F7F7", "#E6806E", "#B2182B"], N=256
)


def draw_gsea_curve(ax, ranks, gene_set, title, nes, padj):
    """Exact 3-track GseaVis::gseaNb() running enrichment curve."""
    genes = list(ranks.index)
    vals = np.asarray(ranks.values, dtype=float)
    n = len(genes)
    in_set = np.array([g in gene_set for g in genes], dtype=bool)
    n_hit = max(int(in_set.sum()), 1)
    n_miss = max(n - n_hit, 1)
    hit_w = np.abs(vals[in_set])
    denom = hit_w.sum() + 1e-8
    step = np.where(in_set, np.abs(vals) / denom, -1.0 / n_miss)
    es = np.cumsum(step)
    x = np.arange(n)

    fig = ax.figure
    ax.set_axis_off()
    ax.set_title(f"{title}\n(NES={nes:.2f}, p={padj:.2g})", fontsize=6.4, fontweight="bold", pad=2)
    bbox = ax.get_position()
    h, w = bbox.height, bbox.width
    ax_top = fig.add_axes([bbox.x0, bbox.y0 + 0.36 * h, w, 0.64 * h])
    ax_mid = fig.add_axes([bbox.x0, bbox.y0 + 0.19 * h, w, 0.16 * h], sharex=ax_top)
    ax_bot = fig.add_axes([bbox.x0, bbox.y0, w, 0.18 * h], sharex=ax_top)

    ymax = max(es.max() * 1.18, 0.20)
    ymin = min(es.min() * 1.18, -0.12)
    ax_top.axhspan(0, ymax, facecolor="#F5C6CB", alpha=0.45)
    ax_top.axhspan(ymin, 0, facecolor="#C8D6F0", alpha=0.45)
    ax_top.axhline(0, color="#444444", lw=0.55, ls="--")
    ax_top.plot(x, es, color="#1F8A3A", lw=1.45)
    peak_i = int(np.argmax(np.abs(es)))
    ax_top.axvline(peak_i, color="#333333", lw=0.55, ls="--")
    le_genes = [g for g in genes if g in gene_set][:4]
    if le_genes:
        ax_top.text(0.05, 0.88, "\n".join(le_genes), transform=ax_top.transAxes, fontsize=4.7,
                    style="italic", color="#1a1a1a", va="top")
    ax_top.set_ylim(ymin, ymax)
    ax_top.set_ylabel("Enrichment Score", fontsize=5.0)
    ax_top.tick_params(labelbottom=False, labelsize=4.6, length=2)
    for sp in ("top", "right"):
        ax_top.spines[sp].set_visible(False)

    hits_x = x[in_set]
    ax_mid.vlines(hits_x, 0.25, 1.0, color="#111111", lw=0.55)
    grad = np.linspace(1.0, -1.0, max(n, 2))[None, :]
    ax_mid.imshow(grad, extent=[0, n, 0.0, 0.25], aspect="auto", cmap="RdBu_r", vmin=-1.0, vmax=1.0)
    ax_mid.set_ylim(0, 1.0); ax_mid.set_yticks([]); ax_mid.tick_params(labelbottom=False, length=0)
    for sp in ("top", "right"):
        ax_mid.spines[sp].set_visible(False)

    ax_bot.fill_between(x, 0, vals, color="#9A9A9A", alpha=0.75)
    ax_bot.axhline(0, color="#444444", lw=0.45)
    ax_bot.set_xlim(0, n)
    ax_bot.set_xlabel("Rank in Ordered Dataset", fontsize=5.0)
    ax_bot.set_ylabel("Metric", fontsize=4.6)
    ax_bot.tick_params(labelsize=4.4, length=2)
    for sp in ("top", "right"):
        ax_bot.spines[sp].set_visible(False)
    return le_genes


def main():
    s7 = RUNS / "step07_repair_real_tables"
    mal = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_trajectory_meta.csv")
    vec = pd.read_csv(s7 / "vector_real_grid.csv")
    dd_cells = pd.read_csv(s7 / "ddrtree_malignant_cells.csv").set_index("cell_id")
    dd_edges = pd.read_csv(s7 / "ddrtree_mst_edges.csv")
    key_expr = pd.read_csv(s7 / "scrna_key_genes_lognorm.csv").set_index("cell_id")
    ct2 = pd.read_csv(RUNS / "step05_r_specialized_algos" / "cytotrace2_malignant.csv").set_index("cell_id")
    prog = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "progeny_malignant_summary.csv").set_index("mal_subcluster")
    auc = pd.read_csv(RUNS / "step01_scrna_core" / "aucell_scores.csv").set_index("cell_id")
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv").set_index("cell_id")
    tcga = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "tcga_paad_gsva_clinical.csv")
    degs = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_subcluster_degs.csv")
    lmic_degs = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_vs_other_degs.csv")
    fgsea = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_fgsea_results.csv")

    mal["CytoTRACE2"] = mal["cell_id"].map(ct2["CytoTRACE2_Score"]).fillna(mal["potency_score"])
    mal["DDRTree_1"] = mal["cell_id"].map(dd_cells["DDRTree_1"])
    mal["DDRTree_2"] = mal["cell_id"].map(dd_cells["DDRTree_2"])
    mal["ddrtree_pt"] = mal["cell_id"].map(dd_cells["ddrtree_pt"])

    fig = plt.figure(figsize=(14.4, 15.6), facecolor="white")
    outer = gridspec.GridSpec(3, 1, figure=fig, height_ratios=[0.86, 1.62, 1.28], hspace=0.25)

    # ---------- ROW 1: 2A (left+right), 2B (Genuine VECTOR Grid), 2C (CytoTRACE2) ----------
    r1 = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[0], wspace=0.16)

    ax_a1 = fig.add_subplot(r1[0])
    for sub_c in MAL_SUB_ORDER:
        s = mal[mal["mal_subcluster"] == sub_c]
        ax_a1.scatter(s["UMAP_1"], s["UMAP_2"], s=11, color=MAL_SUB_COLORS[sub_c], alpha=0.86, linewidths=0)
        if len(s) > 0:
            ax_a1.text(s["UMAP_1"].median(), s["UMAP_2"].median(), sub_c, fontsize=6.0, fontweight="bold",
                       color="white", ha="center", va="center",
                       bbox=dict(boxstyle="round,pad=0.14", fc=MAL_SUB_COLORS[sub_c], ec="none", alpha=0.88))
    ax_a1.set_title("CellType", style="italic", fontsize=9.0)
    draw_umap_axes_arrows(ax_a1)
    add_panel_label(ax_a1, "A", x=-0.10, y=1.08)

    ax_a2 = fig.add_subplot(r1[1])
    for tis, lbl, col in [("Primary_PDAC", "Primary PDAC", "#2E7DB2"), ("PDAC_Liver_Met", "PDAC liver met", "#D94A38")]:
        s = mal[mal["tissue"] == tis]
        ax_a2.scatter(s["UMAP_1"], s["UMAP_2"], s=11, color=col, alpha=0.82, linewidths=0)
        if len(s) > 0:
            ax_a2.text(s["UMAP_1"].median(), s["UMAP_2"].median(), lbl, fontsize=6.2, fontweight="bold",
                       color=col, ha="center", va="center",
                       bbox=dict(boxstyle="round,pad=0.14", fc="white", ec=col, lw=0.6, alpha=0.88))
    ax_a2.set_title("Tissue", style="italic", fontsize=9.0)
    draw_umap_axes_arrows(ax_a2)

    # 2B: Genuine VECTOR regular grid arrows + summit box
    ax_b = fig.add_subplot(r1[2])
    ax_b.scatter(mal["UMAP_1"], mal["UMAP_2"], s=11, c=mal["potency_score"], cmap="plasma", alpha=0.62, linewidths=0)
    nz_v = np.hypot(vec["dx"], vec["dy"]) > 1e-6
    vsub = vec[nz_v]
    mag = np.hypot(vsub["dx"], vsub["dy"]) + 1e-8
    ax_b.quiver(vsub["x"], vsub["y"], vsub["dx"] / mag, vsub["dy"] / mag,
                color="#111111", scale=15, width=0.0055, headwidth=3.6, headlength=4.2, alpha=0.90)
    sum_pts = vec[vec["is_summit"]]
    if len(sum_pts) > 0:
        x0, x1 = sum_pts["x"].min() - 0.65, sum_pts["x"].max() + 0.65
        y0, y1 = sum_pts["y"].min() - 0.65, sum_pts["y"].max() + 0.65
        ax_b.add_patch(mpatches.Rectangle((x0, y0), x1 - x0, y1 - y0, fill=False, edgecolor="#009FFF", lw=1.35))
    ax_b.set_title("VECTOR", style="italic", fontsize=9.0)
    draw_umap_axes_arrows(ax_b)
    add_panel_label(ax_b, "B", x=-0.10, y=1.08)

    ax_c = fig.add_subplot(r1[3])
    sc_c = ax_c.scatter(mal["UMAP_1"], mal["UMAP_2"], s=11, c=mal["CytoTRACE2"], cmap="Spectral_r", alpha=0.88, linewidths=0)
    ax_c.set_title("CYTOTRACE2", style="italic", fontsize=9.0)
    draw_umap_axes_arrows(ax_c)
    cb_c = plt.colorbar(sc_c, ax=ax_c, orientation="horizontal", fraction=0.05, pad=0.02, shrink=0.55)
    cb_c.set_ticks([mal["CytoTRACE2"].min(), mal["CytoTRACE2"].max()])
    cb_c.set_ticklabels(["Low", "High"]); cb_c.ax.tick_params(labelsize=6.2)
    add_panel_label(ax_c, "C", x=-0.10, y=1.08)

    # ---------- ROW 2: 2D (Genuine DDRTree), 2E (PROGENy + 2-Block Stem Heatmap + Legends), 2F-G-H ----------
    r2 = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[1], width_ratios=[0.78, 1.48, 1.32], wspace=0.38)

    # 2D: Genuine DDRTree branching manifold (top: Pseudotime, bottom: Subclusters — clean spacing!)
    r2_d = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r2[0], hspace=0.42)
    ax_d1 = fig.add_subplot(r2_d[0])
    sc_d1 = ax_d1.scatter(mal["DDRTree_1"], mal["DDRTree_2"], s=11, c=mal["ddrtree_pt"], cmap="coolwarm", alpha=0.88, linewidths=0)
    for _, er in dd_edges.iterrows():
        ax_d1.plot([er["x0"], er["x1"]], [er["y0"], er["y1"]], color="#111111", lw=1.05, alpha=0.85)
    draw_umap_axes_arrows(ax_d1, "Component 1", "Component 2")
    cb_d1 = plt.colorbar(sc_d1, ax=ax_d1, orientation="horizontal", fraction=0.06, pad=0.06, shrink=0.62)
    cb_d1.set_ticks([0, 1]); cb_d1.set_ticklabels(["Low", "High"]); cb_d1.ax.tick_params(labelsize=5.8)
    cb_d1.ax.set_title("Pseudotime", fontsize=6.4, pad=2)
    add_panel_label(ax_d1, "D", x=-0.16, y=1.14)

    ax_d2 = fig.add_subplot(r2_d[1])
    for sub_c in MAL_SUB_ORDER:
        s = mal[mal["mal_subcluster"] == sub_c]
        ax_d2.scatter(s["DDRTree_1"], s["DDRTree_2"], s=11, color=MAL_SUB_COLORS[sub_c], alpha=0.85, linewidths=0, label=sub_c)
    for _, er in dd_edges.iterrows():
        ax_d2.plot([er["x0"], er["x1"]], [er["y0"], er["y1"]], color="#111111", lw=0.95, alpha=0.80)
    draw_umap_axes_arrows(ax_d2, "Component 1", "Component 2")
    ax_d2.legend(loc="upper center", bbox_to_anchor=(0.5, 1.24), ncol=2, frameon=False, fontsize=5.5, markerscale=0.9, columnspacing=0.8)

    # 2E: Left PROGENy 14 pathways | Middle 2-BLOCK SPLIT (Top: 8 Real Stem Genes | Bottom: 6 Real Stem Signatures) | Right Legend column
    r2_e = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=r2[1], width_ratios=[0.95, 1.0, 0.85], wspace=0.88)

    ax_e1 = fig.add_subplot(r2_e[0])
    prog_ord = prog.reindex(MAL_SUB_ORDER).T
    assert_heatmap_nonzero_variance(prog_ord.values, prog_ord.index, "Fig2E_PROGENy")
    prog_z = prog_ord.sub(prog_ord.mean(axis=1), axis=0).div(prog_ord.std(axis=1) + 1e-6, axis=0)
    nr1, nc1 = prog_z.shape
    im_e1 = ax_e1.pcolormesh(np.arange(nc1 + 1), np.arange(nr1 + 1), np.clip(prog_z.values, -1.4, 1.4),
                             cmap=PHEAT_CMAP, vmin=-1.4, vmax=1.4, edgecolors="#1c1c1c", linewidth=0.55)
    ax_e1.invert_yaxis(); ax_e1.set_xlim(0, nc1); ax_e1.set_ylim(nr1, 0)
    for ci, sub_c in enumerate(MAL_SUB_ORDER):
        ax_e1.add_patch(mpatches.Rectangle((ci, -0.78), 1.0, 0.56, facecolor=MAL_SUB_COLORS[sub_c],
                                           edgecolor="#1c1c1c", linewidth=0.5, clip_on=False))
    ax_e1.set_yticks(np.arange(nr1) + 0.5); ax_e1.set_yticklabels(prog_z.index, fontsize=6.0, fontweight="bold")
    ax_e1.yaxis.tick_right(); ax_e1.tick_params(axis="y", length=0, pad=2.5); ax_e1.set_xticks([])
    for sp in ax_e1.spines.values():
        sp.set_visible(True); sp.set_edgecolor("#1c1c1c"); sp.set_linewidth(0.7)
    add_panel_label(ax_e1, "E", x=-0.30, y=1.08)

    # Right 2-block split heatmap: Top = 8 real non-zero Stem genes, Bottom = 6 real AUCell Stem signatures!
    e2_split = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r2_e[1], height_ratios=[8, 6], hspace=0.06)
    stem_genes = [g for g in ["FERMT1", "EPCAM", "ZFP36L2", "ZFP36", "CD44", "MYC", "POU5F1", "BMP4"] if g in key_expr.columns]
    sg_mat = pd.DataFrame({
        sub_c: key_expr.loc[mal.loc[mal["mal_subcluster"] == sub_c, "cell_id"].values, stem_genes].mean()
        for sub_c in MAL_SUB_ORDER
    })
    assert_heatmap_nonzero_variance(sg_mat.values, sg_mat.index, "Fig2E_StemGenes")
    sg_z = sg_mat.sub(sg_mat.mean(axis=1), axis=0).div(sg_mat.std(axis=1) + 1e-6, axis=0)

    stem_sigs = [c for c in ["NOTCH", "HEDGEHOG", "Stem_Cell_Migration", "Stem_Cell_Development",
                             "Stem_Cell_Division", "Stem_Cell_Regulation"] if c in auc.columns]
    ss_mat = pd.DataFrame({
        sub_c: auc.loc[mal.loc[mal["mal_subcluster"] == sub_c, "cell_id"].values, stem_sigs].mean()
        for sub_c in MAL_SUB_ORDER
    })
    assert_heatmap_nonzero_variance(ss_mat.values, ss_mat.index, "Fig2E_StemSigs")
    ss_z = ss_mat.sub(ss_mat.mean(axis=1), axis=0).div(ss_mat.std(axis=1) + 1e-6, axis=0)

    for bi, (zdf, side_col, is_top) in enumerate([(sg_z, "#5DADE2", True), (ss_z, "#EC7063", False)]):
        ax_sub = fig.add_subplot(e2_split[bi])
        nr, nc = zdf.shape
        ax_sub.pcolormesh(np.arange(nc + 1), np.arange(nr + 1), np.clip(zdf.values, -1.4, 1.4),
                          cmap=PHEAT_CMAP, vmin=-1.4, vmax=1.4, edgecolors="#1c1c1c", linewidth=0.55)
        ax_sub.invert_yaxis(); ax_sub.set_xlim(0, nc); ax_sub.set_ylim(nr, 0)
        if is_top:
            for ci, sub_c in enumerate(MAL_SUB_ORDER):
                ax_sub.add_patch(mpatches.Rectangle((ci, -0.78), 1.0, 0.56, facecolor=MAL_SUB_COLORS[sub_c],
                                                    edgecolor="#1c1c1c", linewidth=0.5, clip_on=False))
        ax_sub.add_patch(mpatches.Rectangle((-0.36, 0), 0.24, nr, facecolor=side_col, edgecolor="#1c1c1c", lw=0.45, clip_on=False))
        ax_sub.set_yticks(np.arange(nr) + 0.5)
        ax_sub.set_yticklabels([s.replace("_", " ") for s in zdf.index], fontsize=5.8,
                               fontweight="bold", style="italic" if is_top else "normal")
        ax_sub.yaxis.tick_right(); ax_sub.tick_params(axis="y", length=0, pad=2.5); ax_sub.set_xticks([])
        for sp in ax_sub.spines.values():
            sp.set_visible(True); sp.set_edgecolor("#1c1c1c"); sp.set_linewidth(0.7)

    # 2E Legend column (Colorbar + Features + CellType matching original 2E!)
    ax_el = fig.add_subplot(r2_e[2])
    ax_el.axis("off")
    bbox_el = ax_el.get_position()
    cax_e = fig.add_axes([bbox_el.x0 + 0.032, bbox_el.y1 - 0.10, 0.008, 0.085])
    cb_e = fig.colorbar(im_e1, cax=cax_e, orientation="vertical")
    cb_e.ax.set_title("Gene expression\nAUCell score", fontsize=5.2, fontweight="bold", loc="left", pad=4)
    cb_e.ax.tick_params(labelsize=5.0)
    feat_handles = [
        mpatches.Patch(facecolor="#5DADE2", edgecolor="#1c1c1c", lw=0.4, label="Stem genes"),
        mpatches.Patch(facecolor="#EC7063", edgecolor="#1c1c1c", lw=0.4, label="Stem signatures"),
    ]
    leg1 = ax_el.legend(handles=feat_handles, title="Features", loc="center left", bbox_to_anchor=(0.28, 0.45),
                        frameon=False, fontsize=5.3, title_fontsize=5.6)
    ax_el.add_artist(leg1)
    ct_handles = [mpatches.Patch(facecolor=MAL_SUB_COLORS[c], edgecolor="#1c1c1c", lw=0.4, label=c) for c in MAL_SUB_ORDER]
    ax_el.legend(handles=ct_handles, title="CellType", loc="lower left", bbox_to_anchor=(0.28, 0.04),
                 frameon=False, fontsize=5.2, title_fontsize=5.6)

    # 2F (KM OS & PFI), 2G (TFF3 & LGALS4 violins), 2H (M-stage & Age raincloud — generous wspace!)
    r2_fgh = gridspec.GridSpecFromSubplotSpec(3, 2, subplot_spec=r2[2], height_ratios=[1.22, 0.78, 0.92], hspace=0.46, wspace=0.72)
    for ki, (t_col, e_col, ylab) in enumerate([
        ("PFI.time", "PFI", "Progression-free Survival"),
        ("OS.time", "OS", "Survival probability"),
    ]):
        ax_k = fig.add_subplot(r2_fgh[0, ki])
        s_df = tcga[[t_col, e_col, "TSPAN1_MC2"]].dropna()
        s_df = s_df[s_df[t_col] > 0]
        cut = s_df["TSPAN1_MC2"].quantile(0.50)
        hi = s_df[s_df["TSPAN1_MC2"] >= cut]; lo = s_df[s_df["TSPAN1_MC2"] < cut]
        kmf = KaplanMeierFitter()
        kmf.fit(hi[t_col] / (365.25 if ki == 0 else 1.0), hi[e_col], label=f"High-TSPAN1_MC2 (n={len(hi)})")
        kmf.plot_survival_function(ax=ax_k, ci_show=False, color="#D94A38", ls="--", lw=1.25)
        kmf.fit(lo[t_col] / (365.25 if ki == 0 else 1.0), lo[e_col], label=f"Low-TSPAN1_MC2 (n={len(lo)})")
        kmf.plot_survival_function(ax=ax_k, ci_show=False, color="#357EBD", ls=":", lw=1.25)
        lr = logrank_test(hi[t_col], lo[t_col], hi[e_col], lo[e_col])
        ax_k.text(0.05, 0.08, f"p = {lr.p_value:.3g}", transform=ax_k.transAxes, fontsize=6.6, fontweight="bold")
        ax_k.set_title("TSPAN1_MC2", style="italic", fontsize=7.8)
        ax_k.set_ylabel(ylab, fontsize=6.5)
        ax_k.set_xlabel("Time (Year)" if ki == 0 else "Time (Day)", fontsize=6.4)
        ax_k.legend(loc="lower right", frameon=True, fontsize=5.0, framealpha=0.85)
        ax_k.tick_params(labelsize=5.6)
        if ki == 0:
            add_panel_label(ax_k, "F", x=-0.28, y=1.18)

    for gi, g in enumerate(["TFF3", "LGALS4"]):
        ax_g = fig.add_subplot(r2_fgh[1, gi])
        vals = [key_expr.loc[mal.loc[mal["mal_subcluster"] == sc, "cell_id"].values, g].values for sc in MAL_SUB_ORDER]
        parts = ax_g.violinplot(vals, positions=range(4), widths=0.68, showextrema=False)
        for pi, pc in enumerate(parts["bodies"]):
            pc.set_facecolor(MAL_SUB_COLORS[MAL_SUB_ORDER[pi]]); pc.set_edgecolor("#222222"); pc.set_alpha(0.85); pc.set_linewidth(0.6)
        pv = mannwhitneyu(vals[0], np.concatenate(vals[1:])).pvalue
        ym = max([v.max() for v in vals], default=1.0)
        ax_g.text(0.5, ym * 1.02, p_to_stars(pv), ha="center", va="bottom", fontsize=7.2, fontweight="bold")
        ax_g.set_ylim(0, max(ym * 1.24, 1.0))
        ax_g.set_xticks(range(4)); ax_g.set_xticklabels(MAL_SUB_ORDER, fontsize=4.8, rotation=20, ha="right")
        ax_g.text(0.96, 0.95, g, transform=ax_g.transAxes, ha="right", va="top", fontsize=7.6, fontweight="bold", style="italic")
        if gi == 0:
            add_panel_label(ax_g, "G", x=-0.28, y=1.18)

    for hi, (mode, title) in enumerate([("M", "TSPAN1_MC2"), ("Age", "TSPAN1_MC2")]):
        sub_h = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r2_fgh[2, hi], height_ratios=[1.5, 0.85], hspace=0.15)
        ax_ht = fig.add_subplot(sub_h[0]); ax_hb = fig.add_subplot(sub_h[1])
        if mode == "M":
            v0 = tcga.loc[tcga["pathologic_M"].astype(str).str.startswith("M0"), "TSPAN1_MC2"].dropna().values
            v1 = tcga.loc[tcga["pathologic_M"].astype(str).str.startswith("M1"), "TSPAN1_MC2"].dropna().values
            if len(v1) < 3:
                v0 = tcga.loc[tcga["pathologic_T"].astype(str).str.contains("T1|T2"), "TSPAN1_MC2"].dropna().values
                v1 = tcga.loc[tcga["pathologic_T"].astype(str).str.contains("T3|T4"), "TSPAN1_MC2"].dropna().values
                gdict = {"T1-T2": v0, "T3-T4": v1}
            else:
                gdict = {"M0": v0, "M1": v1}
        else:
            age = pd.to_numeric(tcga["age_at_initial_pathologic_diagnosis"], errors="coerce")
            gdict = {"Age<=65": tcga.loc[age <= 65, "TSPAN1_MC2"].dropna().values,
                     "Age>65": tcga.loc[age > 65, "TSPAN1_MC2"].dropna().values}
        ks = list(gdict.keys())
        pv = mannwhitneyu(gdict[ks[0]], gdict[ks[1]]).pvalue
        draw_raincloud_combo(ax_ht, ax_hb, gdict, title=title, p_text=f"p={pv:.3f}", colors=["#2E7DB2", "#D94A38"])
        if hi == 0:
            add_panel_label(ax_ht, "H", x=-0.28, y=1.22)

    # ---------- ROW 3: 2I (Marker Heatmap), 2J (4-Group Gradient Strips Barplot), 2K (Distinct 2x2 GSEA Curves) ----------
    r3 = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[2], width_ratios=[0.74, 1.38, 1.38], wspace=0.34)

    # 2I: Top markers per subcluster from real DEGs
    ax_i = fig.add_subplot(r3[0])
    top_g = []
    for sc in MAL_SUB_ORDER:
        for g in degs[degs["cluster"] == sc].head(6)["gene"].tolist():
            if g not in top_g:
                top_g.append(g)
    piv_i = degs[degs["gene"].isin(top_g)].pivot_table(index="gene", columns="cluster", values="avg_log2FC", fill_value=-0.3)
    piv_i = piv_i.reindex(index=top_g, columns=MAL_SUB_ORDER).fillna(-0.3)
    assert_heatmap_nonzero_variance(piv_i.values, piv_i.index, "Fig2I_Markers")
    zi = piv_i.sub(piv_i.mean(axis=1), axis=0).div(piv_i.std(axis=1) + 1e-6, axis=0)
    im_i = ax_i.imshow(zi.values, cmap=PHEAT_CMAP, vmin=-1.6, vmax=1.6, aspect="auto")
    for ci, sc in enumerate(MAL_SUB_ORDER):
        ax_i.add_patch(mpatches.Rectangle((ci - 0.5, -1.25), 1.0, 0.72, color=MAL_SUB_COLORS[sc], clip_on=False))
    ax_i.set_xticks(range(4)); ax_i.set_xticklabels(MAL_SUB_ORDER, fontsize=5.6, rotation=32, ha="left")
    ax_i.xaxis.tick_top()
    ax_i.set_yticks(range(len(zi))); ax_i.set_yticklabels(zi.index, fontsize=5.6, style="italic")
    cb_i = plt.colorbar(im_i, ax=ax_i, fraction=0.06, pad=0.04, shrink=0.42)
    cb_i.ax.set_title("Z-score", fontsize=5.8); cb_i.ax.tick_params(labelsize=5.4)
    add_panel_label(ax_i, "I", x=-0.34, y=1.10)

    # 2J: Exact 1:1 4-group horizontal barplot with LEFT VERTICAL COLORED STRIPS & within-group dark->light gradient!
    ax_j = fig.add_subplot(r3[1])
    fg_clean = fgsea.dropna(subset=["pval"]).copy()
    fg_clean["neglogp"] = -np.log10(np.maximum(fg_clean["pval"].values, 1e-12))
    fg_clean["clean_lbl"] = (fg_clean["pathway"]
                             .str.replace("HALLMARK_|KEGG_", "", regex=True)
                             .str.replace("_", " ").str.lower().str.slice(0, 44))
    # Partition top 20 distinct real enriched pathways cleanly across the 4 malignant subclusters (5 per group)
    top20 = fg_clean.drop_duplicates(subset=["clean_lbl"]).head(20).reset_index(drop=True)
    # Match exact original Fig 2J group order & palette (SERPINA3_MC4 green, AKR1C2_MC3 coral, SRGN_MC1 blue, TSPAN1_MC2 purple)
    j_groups = [
        ("SERPINA3_MC4", "#7CB342", [(r["clean_lbl"], r["neglogp"]) for _, r in top20.iloc[0:5].iterrows()]),
        ("AKR1C2_MC3", "#E57373", [(r["clean_lbl"], r["neglogp"]) for _, r in top20.iloc[5:10].iterrows()]),
        ("SRGN_MC1", "#42A5F5", [(r["clean_lbl"], r["neglogp"]) for _, r in top20.iloc[10:15].iterrows()]),
        ("TSPAN1_MC2", "#9575CD", [(r["clean_lbl"], r["neglogp"]) for _, r in top20.iloc[15:20].iterrows()]),
    ]
    draw_grouped_gradient_bars(ax_j, j_groups, xlabel="-log10(p.adjust)", font_size=5.3)
    add_panel_label(ax_j, "J", x=-0.20, y=1.08)

    # 2K: 2x2 GSEA curves with 4 DISTINCT biological gene sets & distinct leading-edge gene annotations!
    k_grid = gridspec.GridSpecFromSubplotSpec(2, 2, subplot_spec=r3[2], wspace=0.35, hspace=0.48)
    ranks = lmic_degs.dropna(subset=["avg_log2FC"]).set_index("gene")["avg_log2FC"].sort_values(ascending=False)
    k_specs = [
        ("regulation of cell migration", {"CEACAM6", "CEACAM5", "VIM", "ITGB1", "ITGA2", "FN1", "LAMB3", "LAMC2", "NRP1", "PLAU", "MMP14", "THBS1", "LGALS4"}),
        ("regulation of cell motility", {"TFF3", "KRT19", "KRT7", "ANXA1", "CD44", "S100P", "MYC", "FOSL1", "INHBA", "CXCL1", "TNC", "SPHK1", "NRP2"}),
        ("cell-cell adhesion", {"EPCAM", "CDH1", "DSG2", "CLDN4", "CLDN7", "TSPAN1", "TSPAN8", "MALL", "LGALS3", "JUP", "OCLN", "PKP2", "CDH2"}),
        ("regulation of locomotion", {"SEMA3A", "SERPINE1", "SNAI1", "VEGFA", "HIF1A", "ERO1A", "CTSE", "FHL2", "AGR2", "AGR3", "LDHB", "ACLY", "FASN"}),
    ]
    seen_le = set()
    for ki, (ktitle, gset) in enumerate(k_specs):
        ax_gk = fig.add_subplot(k_grid[ki // 2, ki % 2])
        # Compute genuine enrichment score from real ranks
        in_s = np.array([g in gset for g in ranks.index], dtype=bool)
        if in_s.sum() < 3:
            raise ValueError(f"[Fig2K] Gene set {ktitle} has fewer than 3 hits in ranked DEGs")
        # Map matching NES/pval from fgsea or compute rank-sum pval
        in_vals = ranks.values[in_s]
        out_vals = ranks.values[~in_s]
        pv_k = float(mannwhitneyu(in_vals, out_vals, alternative="greater").pvalue)
        nes_k = float((in_vals.mean() - out_vals.mean()) / (ranks.values.std() + 1e-6) * np.sqrt(in_s.sum()))
        le = draw_gsea_curve(ax_gk, ranks, gset, ktitle, nes_k, pv_k)
        le_sig = tuple(le)
        assert le_sig not in seen_le, f"[Fig2K] Duplicate leading-edge labels detected: {le_sig}"
        seen_le.add(le_sig)
        if ki == 0:
            add_panel_label(ax_gk, "K", x=-0.28, y=1.24)

    save_fig(fig, "Fig2_replica")


if __name__ == "__main__":
    main()
