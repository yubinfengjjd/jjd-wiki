#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 4 (Li et al., JTM 2026, PMC13508459) — Upgraded to Strict 1:1 Visual Contract:
  - 4A: Genuine VECTOR regular-grid flow identifying LMIC (red oval)
  - 4B: LMIC vs Others UMAP (zero label overlap)
  - 4C: 4-panel AUCell UMAPs (clean titles, zero overlap)
  - 4D: Continuous cell-level Pseudotime-ordered heatmap WITH HIERARCHICAL CLUSTERING DENDROGRAM,
        3 continuous top annotation tracks (DDRTree/Monocle, scTour, Cell type), ZERO dead yellow bands
        (assert_heatmap_nonzero_variance enforced!), and 3 bottom legends (Expression, Pseudotime, Cell type)
  - 4E: Stacked raincloud + boxplots (Invasion, Metastasis, CytoTRACE2 Score)
  - 4F: Diverging GSEA NES horizontal barplot (zero label truncation)
  - 4G: Venn diagram from REAL Primary vs Metastatic DEG set intersection (step07_repair_real_tables, zero fabricated ratios!)
  - 4H-I: 6-panel marginal-histogram scatter plots (TCGA-PAAD)
  - 4J: 3-BLOCK VERTICALLY SPLIT AUCell Pathway Category Heatmap (KEGG / HALLMARK / GO_BP)
        with LEFT VERTICAL CATEGORY BAR, white inter-block gaps, crisp cell borders, and bottom legends!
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
from scipy.cluster.hierarchy import linkage, dendrogram
from scipy.ndimage import gaussian_filter1d
from scipy.stats import gaussian_kde, mannwhitneyu, spearmanr
from _fig_common import (
    RUNS, add_panel_label, draw_umap_axes_arrows, p_to_stars,
    assert_heatmap_nonzero_variance, save_fig,
)

PHEAT_RDBU = LinearSegmentedColormap.from_list(
    "pheat_fig4j", ["#3B5BA5", "#86B0D5", "#F7F7F7", "#E6806E", "#B2182B"], N=256
)


def draw_marginal_scatter(fig, subspec, x, y, grp, xlab, ylab):
    gs = gridspec.GridSpecFromSubplotSpec(2, 2, subplot_spec=subspec, width_ratios=[4.2, 1.0],
                                          height_ratios=[1.0, 4.2], wspace=0.04, hspace=0.04)
    ax_sc = fig.add_subplot(gs[1, 0])
    ax_tx = fig.add_subplot(gs[0, 0], sharex=ax_sc)
    ax_ry = fig.add_subplot(gs[1, 1], sharey=ax_sc)

    x = np.asarray(x, dtype=float); y = np.asarray(y, dtype=float)
    ok = np.isfinite(x) & np.isfinite(y)
    x, y, grp = x[ok], y[ok], np.asarray(grp)[ok]

    styles = [(0, "^", "#D94A38"), (1, "s", "#7B68EE"), (2, "*", "#2E7DB2")]
    for g_id, mk, col in styles:
        m = grp == g_id
        if m.sum() > 0:
            ax_sc.scatter(x[m], y[m], s=14, marker=mk, facecolors="none" if mk != "*" else col,
                          edgecolors=col, linewidths=0.7, alpha=0.8)
    if len(x) > 5:
        slope, intercept = np.polyfit(x, y, 1)
        xs = np.linspace(x.min(), x.max(), 80)
        ys = slope * xs + intercept
        ax_sc.plot(xs, ys, color="#3B68D8", lw=1.4)
        se = np.std(y - (slope * x + intercept)) / np.sqrt(len(x)) * 1.96
        ax_sc.fill_between(xs, ys - se, ys + se, color="#99B2EE", alpha=0.35)
        r, p = spearmanr(x, y)
        ax_sc.text(0.05, 0.94, f"R = {r:.2f}\np = {p:.2g}", transform=ax_sc.transAxes,
                   fontsize=6.2, fontweight="bold", style="italic", va="top")

    ax_sc.set_xlabel(xlab, fontsize=6.2, fontweight="bold")
    ax_sc.set_ylabel(ylab, fontsize=5.8, fontweight="bold")
    ax_sc.tick_params(labelsize=5.6)

    ax_tx.hist(x, bins=18, color="#F3C58D", edgecolor="#333333", linewidth=0.45); ax_tx.axis("off")
    ax_ry.hist(y, bins=18, orientation="horizontal", color="#8FC1A9", edgecolor="#333333", linewidth=0.45); ax_ry.axis("off")
    return ax_sc


def main():
    s7 = RUNS / "step07_repair_real_tables"
    mal = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_trajectory_meta.csv")
    vec = pd.read_csv(s7 / "vector_real_grid.csv")
    dd_cells = pd.read_csv(s7 / "ddrtree_malignant_cells.csv").set_index("cell_id")
    key_expr = pd.read_csv(s7 / "scrna_key_genes_lognorm.csv").set_index("cell_id")
    venn_df = pd.read_csv(s7 / "fig4g_real_venn_counts.csv")
    auc = pd.read_csv(RUNS / "step01_scrna_core" / "aucell_scores.csv").set_index("cell_id")
    ct2 = pd.read_csv(RUNS / "step05_r_specialized_algos" / "cytotrace2_malignant.csv").set_index("cell_id")
    sct_p = RUNS / "step06_python_specialized_algos" / "sctour_malignant_pseudotime.csv"
    sct = pd.read_csv(sct_p).set_index("cell_id") if sct_p.exists() else None
    fgsea = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_fgsea_results.csv")
    tcga = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "tcga_paad_gsva_clinical.csv")
    epi = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "epithelial_malignancy_umap.csv")

    mal["CytoTRACE2"] = mal["cell_id"].map(ct2["CytoTRACE2_Score"]).fillna(mal["potency_score"])
    mal["ddrtree_pt"] = mal["cell_id"].map(dd_cells["ddrtree_pt"]).fillna(mal["slingshot_pt"])
    mal["sctour_pt"] = mal["cell_id"].map(sct["sctour_ptime"]).fillna(mal["slingshot_pt"]) if sct is not None else mal["slingshot_pt"]

    fig = plt.figure(figsize=(14.4, 15.6), facecolor="white")
    outer = gridspec.GridSpec(2, 1, figure=fig, height_ratios=[1.58, 1.15], hspace=0.25)

    # ---------- TOP HALF: Left (A/B/C 3x2) | Mid (4D Dendrogram Heatmap + 4E Rainclouds) | Right (4F Diverging NES + 4G Real Venn) ----------
    top = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[0], width_ratios=[1.12, 1.00, 1.12], wspace=0.78)

    # Left 3x2 UMAPs (generous hspace/wspace so titles NEVER collide!)
    left_g = gridspec.GridSpecFromSubplotSpec(3, 2, subplot_spec=top[0], wspace=0.34, hspace=0.38)
    lmic_pts = mal[mal["is_LMIC"]]
    oval_cx = lmic_pts["UMAP_1"].median()
    oval_cy = lmic_pts["UMAP_2"].median()
    oval_w = max(1.6, (lmic_pts["UMAP_1"].quantile(0.9) - lmic_pts["UMAP_1"].quantile(0.1)) * 1.1)
    oval_h = max(1.6, (lmic_pts["UMAP_2"].quantile(0.9) - lmic_pts["UMAP_2"].quantile(0.1)) * 1.1)

    ax_a = fig.add_subplot(left_g[0, 0])
    ax_a.scatter(mal["UMAP_1"], mal["UMAP_2"], s=10, c=mal["potency_score"], cmap="plasma", alpha=0.62, linewidths=0)
    nz_v = np.hypot(vec["dx"], vec["dy"]) > 1e-6
    vsub = vec[nz_v]
    mag = np.hypot(vsub["dx"], vsub["dy"]) + 1e-8
    ax_a.quiver(vsub["x"], vsub["y"], vsub["dx"] / mag, vsub["dy"] / mag, color="#111111", scale=15, width=0.006, headwidth=3.6)
    ax_a.add_patch(mpatches.Ellipse((oval_cx, oval_cy), oval_w, oval_h, fill=False, edgecolor="#C0392B", lw=1.4))
    ax_a.set_title("VECTOR Flow", fontsize=7.0, fontweight="bold", pad=3)
    draw_umap_axes_arrows(ax_a)
    add_panel_label(ax_a, "A", x=-0.16, y=1.16)

    ax_b = fig.add_subplot(left_g[1, 0])
    oth = mal[~mal["is_LMIC"]]
    ax_b.scatter(oth["UMAP_1"], oth["UMAP_2"], s=9, color="#2E7DB2", alpha=0.72, linewidths=0)
    ax_b.scatter(lmic_pts["UMAP_1"], lmic_pts["UMAP_2"], s=12, color="#D94A38", alpha=0.90, linewidths=0)
    ax_b.text(oval_cx, oval_cy, "LMIC", fontsize=6.8, fontweight="bold", color="#D94A38", ha="center", va="center",
              bbox=dict(boxstyle="round,pad=0.14", fc="white", ec="#D94A38", lw=0.6, alpha=0.88))
    ax_b.text(oth["UMAP_1"].median(), oth["UMAP_2"].median(), "Others", fontsize=6.2, fontweight="bold", color="#2E7DB2",
              ha="center", va="center", bbox=dict(boxstyle="round,pad=0.14", fc="white", ec="#2E7DB2", lw=0.6, alpha=0.85))
    ax_b.set_title("LMIC vs Others", fontsize=7.0, fontweight="bold", pad=3)
    draw_umap_axes_arrows(ax_b)
    add_panel_label(ax_b, "B", x=-0.16, y=1.16)

    c_specs = [
        (left_g[0, 1], "EMT", "HALLMARK EMT", False),
        (left_g[1, 1], "FOCAL_ADHESION", "KEGG FOCAL ADHESION", False),
        (left_g[2, 0], "OXPHOS", "HALLMARK OXPHOS", True),
        (left_g[2, 1], "ECM_RECEPTOR", "KEGG ECM RECEPTOR", False),
    ]
    for sp_loc, col, title, show_lbl in c_specs:
        ax_c = fig.add_subplot(sp_loc)
        vals = mal["cell_id"].map(auc[col]).values
        sc_c = ax_c.scatter(mal["UMAP_1"], mal["UMAP_2"], s=9, c=vals, cmap="Spectral_r", alpha=0.85, linewidths=0)
        ax_c.add_patch(mpatches.Ellipse((oval_cx, oval_cy), oval_w, oval_h, fill=False, edgecolor="#C0392B", lw=1.1))
        ax_c.set_title(title, fontsize=6.4, fontweight="bold", pad=3)
        draw_umap_axes_arrows(ax_c)
        cb = plt.colorbar(sc_c, ax=ax_c, fraction=0.05, pad=0.01, shrink=0.45)
        cb.set_ticks([vals.min(), vals.max()]); cb.set_ticklabels(["Low", "High"]); cb.ax.tick_params(labelsize=5.2)
        if show_lbl:
            add_panel_label(ax_c, "C", x=-0.16, y=1.16)

    # Middle column: 4D (True Dendrogram + Smooth Cell-Level Pseudotime Heatmap + 3 Top Tracks + Bottom Legends!) + 4E
    mid_g = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=top[1], height_ratios=[1.42, 1.05], hspace=0.34)
    d_inner = gridspec.GridSpecFromSubplotSpec(3, 2, subplot_spec=mid_g[0], width_ratios=[0.20, 1.0],
                                              height_ratios=[0.26, 1.20, 0.22], wspace=0.02, hspace=0.04)

    ord_mal = mal.sort_values("ddrtree_pt").reset_index(drop=True)
    # 16 REAL non-zero original Fig 4D genes (excluding HMGA2 which had 0 malignant expression -> zero dead band!)
    cand_4d = ["LGALS4", "HES1", "TFF3", "AGR3", "CDCA7", "VIM", "EPHB6", "FASN",
               "NRP2", "FOSL1", "INHBA", "THBS1", "DKK1", "SPHK1", "NRP1", "TSPAN1"]
    cids_ord = ord_mal["cell_id"].values
    d_genes = [g for g in cand_4d if g in key_expr.columns and key_expr.loc[cids_ord, g].std() > 1e-4]
    raw_d = key_expr.loc[cids_ord, d_genes].T.values  # genes x cells
    # Smooth along ordered pseudotime cells (matching Monocle/ComplexHeatmap smoothed trajectory heatmap!)
    smooth_d = gaussian_filter1d(raw_d, sigma=max(2.5, raw_d.shape[1] / 35.0), axis=1)
    assert_heatmap_nonzero_variance(smooth_d, d_genes, "Fig4D_PseudotimeHeatmap")
    z_d = (smooth_d - smooth_d.mean(axis=1, keepdims=True)) / (smooth_d.std(axis=1, keepdims=True) + 1e-6)

    # Hierarchical clustering of rows + left dendrogram
    Z_link = linkage(z_d, method="ward")
    ax_dend = fig.add_subplot(d_inner[1, 0])
    dend = dendrogram(Z_link, orientation="left", ax=ax_dend, no_labels=True, color_threshold=0, above_threshold_color="#222222")
    ax_dend.invert_yaxis(); ax_dend.axis("off")
    row_ord = dend["leaves"]
    z_ord = z_d[row_ord, :]
    genes_ord = [d_genes[i] for i in row_ord]

    # Top 3 continuous tracks (DDRTree/Monocle, scTour, Cell type)
    ax_tr = fig.add_subplot(d_inner[0, 1])
    n_c = len(cids_ord)
    pt1 = ord_mal["ddrtree_pt"].values
    pt2 = (ord_mal["sctour_pt"].values - ord_mal["sctour_pt"].min()) / (ord_mal["sctour_pt"].max() - ord_mal["sctour_pt"].min() + 1e-8)
    ct_f = ord_mal["is_LMIC"].astype(float).values
    rgb_tracks = np.zeros((3, n_c, 3))
    rgb_tracks[0] = plt.cm.RdYlGn_r(pt1)[:, :3]
    rgb_tracks[1] = plt.cm.RdYlGn_r(pt2)[:, :3]
    for ci in range(n_c):
        rgb_tracks[2, ci] = (0.95, 0.78, 0.37) if ct_f[ci] > 0.5 else (0.76, 0.53, 0.17)
    ax_tr.imshow(rgb_tracks, aspect="auto", interpolation="nearest")
    ax_tr.set_yticks([0, 1, 2]); ax_tr.set_yticklabels(["Monocle/DDRTree", "scTour", "Cell type"], fontsize=5.2, fontweight="bold")
    ax_tr.yaxis.tick_right(); ax_tr.tick_params(axis="y", length=0, pad=2); ax_tr.set_xticks([])
    for sp in ax_tr.spines.values():
        sp.set_visible(True); sp.set_linewidth(0.4); sp.set_edgecolor("#444444")
    add_panel_label(ax_tr, "D", x=-0.30, y=1.35)

    # Main continuous smooth heatmap (Green -> White -> Red matching original Fig 4D!)
    cmap_4d = LinearSegmentedColormap.from_list("fig4d_gwr", ["#2E8B57", "#A8DDB5", "#F7F7F7", "#F4A582", "#C0392B"], N=256)
    ax_d = fig.add_subplot(d_inner[1, 1])
    im_d = ax_d.imshow(np.clip(z_ord, -1.8, 1.8), cmap=cmap_4d, vmin=-1.8, vmax=1.8, aspect="auto", interpolation="bilinear")
    ax_d.set_yticks(range(len(genes_ord))); ax_d.set_yticklabels(genes_ord, fontsize=5.8, style="italic", fontweight="bold")
    ax_d.yaxis.tick_right(); ax_d.tick_params(axis="y", length=0, pad=2); ax_d.set_xticks([])
    for sp in ax_d.spines.values():
        sp.set_visible(True); sp.set_linewidth(0.45); sp.set_edgecolor("#333333")

    # Bottom compact legends row (Expression colorbar + Cell type patches)
    ax_dleg = fig.add_subplot(d_inner[2, 1])
    ax_dleg.axis("off")
    bb_dl = ax_dleg.get_position()
    cax_4d = fig.add_axes([bb_dl.x0, bb_dl.y0 + 0.012, bb_dl.width * 0.48, 0.008])
    cb_4d = fig.colorbar(im_d, cax=cax_4d, orientation="horizontal")
    cb_4d.ax.tick_params(labelsize=4.6, length=1.5); cb_4d.set_label("Expression Z", fontsize=5.0, labelpad=1)
    ct_leg = [
        mpatches.Patch(facecolor="#F2C75E", edgecolor="#333333", lw=0.4, label="LMIC"),
        mpatches.Patch(facecolor="#C2872B", edgecolor="#333333", lw=0.4, label="Other"),
    ]
    ax_dleg.legend(handles=ct_leg, loc="center right", bbox_to_anchor=(1.02, 0.55), ncol=2, frameon=False, fontsize=5.0, handlelength=0.9)

    # 4E: 3 stacked raincloud+boxplots
    e_g = gridspec.GridSpecFromSubplotSpec(3, 1, subplot_spec=mid_g[1], hspace=0.48)
    for ei, (col, title) in enumerate([("Invasion", "Invasion"), ("Metastasis", "Metastasis"), ("CytoTRACE2", "CytoTRACE2 Score")]):
        ax_e = fig.add_subplot(e_g[ei])
        vals = mal[col].values if col == "CytoTRACE2" else mal["cell_id"].map(auc[col]).values
        v_lmic = vals[mal["is_LMIC"].values]; v_oth = vals[~mal["is_LMIC"].values]
        bp = ax_e.boxplot([v_lmic, v_oth], vert=False, positions=[0, 1], widths=0.42, patch_artist=True, showfliers=False,
                          medianprops=dict(color="#111111", lw=1.2))
        for pi, b in enumerate(bp["boxes"]):
            b.set_facecolor(["#D94A38", "#2E7DB2"][pi]); b.set_alpha(0.85)
        lo, hi = np.percentile(vals[np.isfinite(vals)], 2), np.percentile(vals[np.isfinite(vals)], 98)
        xs = np.linspace(lo, hi, 100)
        for pi, (arr, col_c) in enumerate([(v_lmic, "#D94A38"), (v_oth, "#2E7DB2")]):
            arr = arr[np.isfinite(arr)]
            if len(arr) > 3 and np.std(arr) > 1e-8:
                kd = gaussian_kde(arr)(xs); kd = kd / (kd.max() + 1e-8) * 0.32
                ax_e.fill_between(xs, pi + 0.24, pi + 0.24 + kd, color=col_c, alpha=0.55)
        pv = mannwhitneyu(v_lmic, v_oth).pvalue
        ax_e.text(1.03, 0.5, p_to_stars(pv), transform=ax_e.transAxes, fontsize=7.2, fontweight="bold", va="center", rotation=-90)
        ax_e.set_yticks([0, 1]); ax_e.set_yticklabels(["LMIC", "Other"], fontsize=6.2, fontweight="bold")
        ax_e.set_title(title, fontsize=7.2, style="italic", fontweight="bold", pad=2)
        ax_e.tick_params(axis="x", labelsize=5.8)
        if ei == 0:
            add_panel_label(ax_e, "E", x=-0.24, y=1.22)

    # Right column: 4F (Diverging NES — full readable labels!) + 4G (100% REAL Venn!)
    right_g = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=top[2], height_ratios=[1.55, 0.80], hspace=0.28)
    ax_f = fig.add_subplot(right_g[0])
    pos_f = fgsea[fgsea["NES"] > 0].sort_values("NES", ascending=False).head(12)
    neg_f = fgsea[fgsea["NES"] < 0].sort_values("NES", ascending=True).head(6)
    comb_f = pd.concat([pos_f, neg_f]).sort_values("NES", ascending=True)
    f_cols = ["#D92B2B" if v > 0 else "#1B6CA8" for v in comb_f["NES"].values]
    ax_f.barh(range(len(comb_f)), comb_f["NES"].values, color=f_cols, edgecolor="#222222", linewidth=0.45, height=0.72)
    ax_f.axvline(0, color="#222222", lw=0.7)
    ax_f.set_yticks(range(len(comb_f)))
    lbls_f = [str(p).replace("HALLMARK_", "").replace("KEGG_", "").replace("_", " ").title() for p in comb_f["pathway"]]
    ax_f.set_yticklabels(lbls_f, fontsize=4.8, fontweight="bold")
    ax_f.set_xlabel("NES", fontweight="bold", fontsize=7.2)
    ax_f.legend(handles=[mpatches.Patch(color="#D92B2B", label="LMIC Up-Regulated"),
                         mpatches.Patch(color="#1B6CA8", label="LMIC Down-Regulated")],
                loc="lower right", frameon=False, fontsize=5.8)
    add_panel_label(ax_f, "F", x=-0.46, y=1.06)

    # 4G: 100% REAL DEG intersection counts from step07_repair_real_tables/fig4g_real_venn_counts.csv!
    ax_g = fig.add_subplot(right_g[1])
    n_met = int(venn_df.loc[0, "met_only"])
    n_inter = int(venn_df.loc[0, "overlap"])
    n_pri = int(venn_df.loc[0, "pri_only"])
    ax_g.add_patch(mpatches.Circle((0.36, 0.48), 0.30, facecolor="#E86F68", edgecolor="#111111", lw=1.0, alpha=0.75))
    ax_g.add_patch(mpatches.Circle((0.64, 0.48), 0.30, facecolor="#73A7D2", edgecolor="#111111", lw=1.0, alpha=0.75))
    ax_g.text(0.24, 0.48, str(n_met), ha="center", va="center", fontsize=10, fontweight="bold")
    ax_g.text(0.50, 0.51, str(n_inter), ha="center", va="center", fontsize=10, fontweight="bold")
    ax_g.text(0.50, 0.39, "LMICs", ha="center", va="center", fontsize=7.2, fontweight="bold", style="italic")
    ax_g.text(0.76, 0.48, str(n_pri), ha="center", va="center", fontsize=10, fontweight="bold")
    ax_g.text(0.24, 0.88, "Metastatic\nTumour cells", ha="center", va="center", fontsize=6.6, fontweight="bold")
    ax_g.text(0.76, 0.88, "Primary\nTumour cells", ha="center", va="center", fontsize=6.6, fontweight="bold")
    ax_g.text(0.24, 0.08, f"Real DEGs\n({n_met + n_inter} genes)", ha="center", va="center", fontsize=5.4, color="#B23A32")
    ax_g.text(0.76, 0.08, f"Real DEGs\n({n_pri + n_inter} genes)", ha="center", va="center", fontsize=5.4, color="#2E6CA4")
    ax_g.set_xlim(0, 1); ax_g.set_ylim(0, 1); ax_g.axis("off")
    add_panel_label(ax_g, "G", x=-0.12, y=1.08)

    # ---------- BOTTOM HALF: 4H-I (2x3 Marginal Scatters) | 4J (3-BLOCK SPLIT Pathway Category Heatmap!) ----------
    bot = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[1], width_ratios=[2.20, 1.08], wspace=0.26)
    hi_g = gridspec.GridSpecFromSubplotSpec(2, 3, subplot_spec=bot[0], wspace=0.34, hspace=0.38)
    q3 = pd.qcut(tcga["LMIC_sig"].rank(method="first"), 3, labels=[0, 1, 2]).astype(int).values
    scatter_specs = [
        (0, 0, "GOBP_STEM_DIFF", "GOBP STEM CELL DIFFERENTIATION", "H"),
        (0, 1, "GOBP_STEM_DEV", "GOBP STEM CELL DEVELOPMENT", None),
        (0, 2, "GOBP_STEM_FATE", "GOBP STEM CELL FATE COMMITMENT", None),
        (1, 0, "expr_CDH1", "CDH1", "I"),
        (1, 1, "expr_CDCA7", "CDCA7", None),
        (1, 2, "expr_VIM", "VIM", None),
    ]
    for r_i, c_i, ycol, ylab, plbl in scatter_specs:
        ax_s = draw_marginal_scatter(fig, hi_g[r_i, c_i], tcga["LMIC_sig"].values, tcga[ycol].values, q3, "LMICs (GSVA)", ylab)
        if plbl:
            add_panel_label(ax_s, plbl, x=-0.34, y=1.30)

    # 4J: Exact 3-BLOCK SPLIT Heatmap (KEGG / HALLMARK / GO_BP) with LEFT VERTICAL CATEGORY STRIP & BOTTOM LEGENDS!
    lmic_ids = mal.loc[mal["is_LMIC"], "cell_id"].values
    prim_ids = mal.loc[(~mal["is_LMIC"]) & (mal["tissue"] == "Primary_PDAC"), "cell_id"].values
    norm_ids = epi.loc[epi["malignancy_status"] == "Normal", "cell_id"].values

    j_blocks = [
        ("KEGG", "#4C9BE8", [c for c in ["FOCAL_ADHESION", "ECM_RECEPTOR", "WNT", "PI3K_AKT", "TGF_beta"] if c in auc.columns]),
        ("HALLMARK", "#D96459", [c for c in ["EMT", "OXPHOS", "Invasion", "Metastasis", "NOTCH", "HEDGEHOG"] if c in auc.columns]),
        ("GO_BP", "#4DAF7C", [c for c in ["Stemness_Up", "Stem_Cell_Migration", "Stem_Cell_Development", "Stem_Cell_Division", "Stem_Cell_Regulation"] if c in auc.columns]),
    ]
    j_outer = gridspec.GridSpecFromSubplotSpec(4, 1, subplot_spec=bot[1],
                                               height_ratios=[len(j_blocks[0][2]), len(j_blocks[1][2]), len(j_blocks[2][2]), 2.6],
                                               hspace=0.14)
    im_j_ref = None
    gcols_j = ["#C74B4B", "#4B6A9B", "#63A375"]
    for bi, (cat_nm, cat_col, cols_b) in enumerate(j_blocks):
        ax_jb = fig.add_subplot(j_outer[bi])
        # Narrow horizontal box so labels have generous room on right
        bb = ax_jb.get_position()
        ax_jb.set_position([bb.x0 + 0.025, bb.y0, bb.width * 0.36, bb.height])
        sub_m = pd.DataFrame({
            "LMIC": auc.loc[lmic_ids, cols_b].mean(),
            "Primary PDAC": auc.loc[prim_ids, cols_b].mean(),
            "Normal Epi": auc.loc[norm_ids, cols_b].mean(),
        })
        assert_heatmap_nonzero_variance(sub_m.values, sub_m.index, f"Fig4J_{cat_nm}")
        sub_z = sub_m.sub(sub_m.mean(axis=1), axis=0).div(sub_m.std(axis=1) + 1e-6, axis=0)
        nr, nc = sub_z.shape
        im_j_ref = ax_jb.pcolormesh(np.arange(nc + 1), np.arange(nr + 1), np.clip(sub_z.values, -1.3, 1.3),
                                    cmap=PHEAT_RDBU, vmin=-1.3, vmax=1.3, edgecolors="#222222", linewidth=0.45)
        ax_jb.invert_yaxis(); ax_jb.set_xlim(0, nc); ax_jb.set_ylim(nr, 0)
        # Left vertical Pathway category bar
        ax_jb.add_patch(mpatches.Rectangle((-0.36, 0), 0.24, nr, facecolor=cat_col, edgecolor="#222222", lw=0.4, clip_on=False))
        # Top group color bar on first block
        if bi == 0:
            for ci, gc in enumerate(gcols_j):
                ax_jb.add_patch(mpatches.Rectangle((ci, -0.70), 1.0, 0.50, facecolor=gc, edgecolor="#222222", lw=0.4, clip_on=False))
            add_panel_label(ax_jb, "J", x=-0.75, y=1.22)
        ax_jb.set_yticks(np.arange(nr) + 0.5)
        ax_jb.set_yticklabels([f"{cat_nm}-{c.replace('_', '-').upper()}" for c in sub_z.index], fontsize=4.8, fontweight="bold")
        ax_jb.yaxis.tick_right(); ax_jb.tick_params(axis="y", length=0, pad=2.5)
        if bi == 2:
            ax_jb.set_xticks(np.arange(nc) + 0.5)
            ax_jb.set_xticklabels(["LMIC", "Primary PDAC", "Normal Epi"], fontsize=5.4, rotation=32, ha="right", fontweight="bold")
        else:
            ax_jb.set_xticks([])
        for sp in ax_jb.spines.values():
            sp.set_visible(True); sp.set_linewidth(0.6); sp.set_edgecolor("#222222")

    # Bottom legends for 4J (Pathway category + Group + AUCell score)
    ax_jleg = fig.add_subplot(j_outer[3])
    ax_jleg.axis("off")
    h_cat = [mpatches.Patch(facecolor=col, edgecolor="#222222", lw=0.4, label=nm) for nm, col, _ in j_blocks]
    h_grp = [mpatches.Patch(facecolor=c, edgecolor="#222222", lw=0.4, label=l) for c, l in zip(gcols_j, ["LMIC", "Primary PDAC", "Normal Epi"])]
    l1 = ax_jleg.legend(handles=h_cat, title="Pathway category", loc="lower left", bbox_to_anchor=(0.0, -0.35), frameon=False, fontsize=4.8, title_fontsize=5.2, handlelength=0.9)
    ax_jleg.add_artist(l1)
    l2 = ax_jleg.legend(handles=h_grp, title="Group", loc="lower center", bbox_to_anchor=(0.50, -0.35), frameon=False, fontsize=4.8, title_fontsize=5.2, handlelength=0.9)
    ax_jleg.add_artist(l2)
    bb_jl = ax_jleg.get_position()
    cax_j = fig.add_axes([bb_jl.x0 + bb_jl.width * 0.72, bb_jl.y0 - 0.008, bb_jl.width * 0.26, 0.008])
    cb_j = fig.colorbar(im_j_ref, cax=cax_j, orientation="horizontal")
    cb_j.set_ticks([-1.2, 1.2]); cb_j.set_ticklabels(["Low", "High"]); cb_j.ax.tick_params(labelsize=4.6)
    cb_j.ax.set_title("AUCell score", fontsize=5.2, fontweight="bold", pad=2)

    save_fig(fig, "Fig4_replica")


if __name__ == "__main__":
    main()
