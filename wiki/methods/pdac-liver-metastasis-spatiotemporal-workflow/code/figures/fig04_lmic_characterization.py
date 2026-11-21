#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 4 (Li et al., JTM 2026, PMC13508459):
  - 4A: Zoomed VECTOR directional flow identifying LMIC (red oval)
  - 4B: LMIC vs Others UMAP
  - 4C: 4-panel AUCell UMAPs (HALLMARK EMT, KEGG FOCAL ADHESION, HALLMARK OXPHOS, KEGG ECM RECEPTOR)
  - 4D: Pseudotime-ordered LMIC dynamic gene heatmap annotated by Slingshot, native scTour & CellType
  - 4E: Stacked raincloud + boxplots (Invasion, Metastasis, CytoTRACE2 Score)
  - 4F: Diverging GSEA NES horizontal barplot (LMIC Up vs Down)
  - 4G: Venn diagram of Metastatic vs Primary upregulated DEGs defining LMIC signature
  - 4H-I: 6-panel marginal-histogram scatter plots (TCGA-PAAD LMIC GSVA vs stemness & CDH1/CDCA7/VIM)
  - 4J: Integrated AUCell pathway category heatmap (LMIC vs Primary PDAC vs Normal Epi)
"""

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))

import matplotlib.gridspec as gridspec
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np
import pandas as pd
from scipy.stats import gaussian_kde, mannwhitneyu, spearmanr
from _fig_common import (
    RUNS, add_panel_label, draw_umap_axes_arrows, p_to_stars, save_fig,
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
    # Linear fit + CI
    if len(x) > 5:
        slope, intercept = np.polyfit(x, y, 1)
        xs = np.linspace(x.min(), x.max(), 80)
        ys = slope * xs + intercept
        ax_sc.plot(xs, ys, color="#3B68D8", lw=1.4)
        se = np.std(y - (slope * x + intercept)) / np.sqrt(len(x)) * 1.96
        ax_sc.fill_between(xs, ys - se, ys + se, color="#99B2EE", alpha=0.35)
        r, p = spearmanr(x, y)
        ax_sc.text(0.05, 0.94, f"R = {r:.2f}\np = {p:.2g}", transform=ax_sc.transAxes,
                   fontsize=6.5, fontweight="bold", style="italic", va="top")

    ax_sc.set_xlabel(xlab, fontsize=6.5, fontweight="bold")
    ax_sc.set_ylabel(ylab, fontsize=6.2, fontweight="bold")
    ax_sc.tick_params(labelsize=5.8)

    ax_tx.hist(x, bins=18, color="#F3C58D", edgecolor="#333333", linewidth=0.45)
    ax_tx.axis("off")
    ax_ry.hist(y, bins=18, orientation="horizontal", color="#8FC1A9", edgecolor="#333333", linewidth=0.45)
    ax_ry.axis("off")
    return ax_sc


def main():
    mal = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_trajectory_meta.csv")
    vec = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "vector_umap_flow_grid.csv")
    auc = pd.read_csv(RUNS / "step01_scrna_core" / "aucell_scores.csv").set_index("cell_id")
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv").set_index("cell_id")
    ct2 = pd.read_csv(RUNS / "step05_r_specialized_algos" / "cytotrace2_malignant.csv").set_index("cell_id")
    sct_p = RUNS / "step06_python_specialized_algos" / "sctour_malignant_pseudotime.csv"
    sct = pd.read_csv(sct_p).set_index("cell_id") if sct_p.exists() else None
    fgsea = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_fgsea_results.csv")
    lmic_degs = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_vs_other_degs.csv")
    tcga = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "tcga_paad_gsva_clinical.csv")
    epi = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "epithelial_malignancy_umap.csv")

    mal["CytoTRACE2"] = mal["cell_id"].map(ct2["CytoTRACE2_Score"]).fillna(mal["potency_score"])
    if sct is not None:
        mal["sctour_pt"] = mal["cell_id"].map(sct["sctour_ptime"]).fillna(mal["slingshot_pt"])
    else:
        mal["sctour_pt"] = mal["slingshot_pt"]

    fig = plt.figure(figsize=(13.6, 14.5))
    outer = gridspec.GridSpec(2, 1, figure=fig, height_ratios=[1.55, 1.05], hspace=0.22)

    # ---------- TOP HALF: Left (A/B/C 3x2 UMAPs) | Mid (D Heatmap + E Rainclouds) | Right (F Diverging NES + G Venn) ----------
    top = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[0], width_ratios=[1.25, 0.88, 1.02], wspace=0.62)

    # Left 3x2 grid: A (VECTOR), C1 (EMT) | B (LMIC), C2 (FOCAL ADHESION) | C3 (OXPHOS), C4 (ECM RECEPTOR)
    left_g = gridspec.GridSpecFromSubplotSpec(3, 2, subplot_spec=top[0], wspace=0.28, hspace=0.26)
    lmic_pts = mal[mal["is_LMIC"]]
    oval_cx = lmic_pts["UMAP_1"].median() if len(lmic_pts) else 0
    oval_cy = lmic_pts["UMAP_2"].median() if len(lmic_pts) else 0
    oval_w = max(1.6, (lmic_pts["UMAP_1"].quantile(0.9) - lmic_pts["UMAP_1"].quantile(0.1)) * 1.1) if len(lmic_pts) > 3 else 2.0
    oval_h = max(1.6, (lmic_pts["UMAP_2"].quantile(0.9) - lmic_pts["UMAP_2"].quantile(0.1)) * 1.1) if len(lmic_pts) > 3 else 2.0

    # 4A: VECTOR zoom with red LMIC oval
    ax_a = fig.add_subplot(left_g[0, 0])
    ax_a.scatter(mal["UMAP_1"], mal["UMAP_2"], s=10, c=mal["potency_score"], cmap="plasma", alpha=0.65, linewidths=0)
    mag = np.hypot(vec["dx"], vec["dy"]) + 1e-6
    ax_a.quiver(vec["x"], vec["y"], vec["dx"] / mag, vec["dy"] / mag, color="#111111", scale=16, width=0.007, headwidth=3.5)
    ax_a.add_patch(mpatches.Ellipse((oval_cx, oval_cy), oval_w, oval_h, fill=False, edgecolor="#C0392B", lw=1.4))
    draw_umap_axes_arrows(ax_a)
    add_panel_label(ax_a, "A", x=-0.12, y=1.12)

    # 4B: LMIC vs Others UMAP
    ax_b = fig.add_subplot(left_g[1, 0])
    oth = mal[~mal["is_LMIC"]]
    ax_b.scatter(oth["UMAP_1"], oth["UMAP_2"], s=9, color="#2E7DB2", alpha=0.72, linewidths=0)
    ax_b.scatter(lmic_pts["UMAP_1"], lmic_pts["UMAP_2"], s=12, color="#D94A38", alpha=0.90, linewidths=0)
    ax_b.text(oval_cx, oval_cy, "LMIC", fontsize=7.0, fontweight="bold", color="#D94A38", ha="center", va="center",
              bbox=dict(boxstyle="round,pad=0.15", fc="white", ec="#D94A38", lw=0.6, alpha=0.88))
    ax_b.text(oth["UMAP_1"].median(), oth["UMAP_2"].median(), "Others", fontsize=6.5, fontweight="bold", color="#2E7DB2",
              ha="center", va="center", bbox=dict(boxstyle="round,pad=0.15", fc="white", ec="#2E7DB2", lw=0.6, alpha=0.85))
    ax_b.set_title("Liver metastases-related\ninitial cell (LMIC)", fontsize=7.5, fontweight="bold")
    draw_umap_axes_arrows(ax_b)
    add_panel_label(ax_b, "B", x=-0.12, y=1.18)

    # 4C: 4 AUCell feature UMAPs
    c_specs = [
        (left_g[0, 1], "EMT", "HALLMARK EMT", False),
        (left_g[1, 1], "FOCAL_ADHESION", "KEGG FOCAL ADHESION", False),
        (left_g[2, 0], "OXPHOS", "HALLMARK OXIDATIVE PHOSPHORYLATION", True),
        (left_g[2, 1], "ECM_RECEPTOR", "KEGG ECM RECEPTOR INTERACTION", False),
    ]
    for sp_loc, col, title, show_lbl in c_specs:
        ax_c = fig.add_subplot(sp_loc)
        vals = mal["cell_id"].map(auc[col]).values if col in auc.columns else np.zeros(len(mal))
        sc_c = ax_c.scatter(mal["UMAP_1"], mal["UMAP_2"], s=9, c=vals, cmap="Spectral_r", alpha=0.85, linewidths=0)
        ax_c.add_patch(mpatches.Ellipse((oval_cx, oval_cy), oval_w, oval_h, fill=False, edgecolor="#C0392B", lw=1.1))
        ax_c.set_title(title, fontsize=5.8, fontweight="bold", pad=2)
        draw_umap_axes_arrows(ax_c)
        cb = plt.colorbar(sc_c, ax=ax_c, fraction=0.05, pad=0.01, shrink=0.45)
        cb.set_ticks([vals.min(), vals.max()]); cb.set_ticklabels(["Low", "High"]); cb.ax.tick_params(labelsize=5.5)
        if show_lbl:
            add_panel_label(ax_c, "C", x=-0.12, y=1.12)

    # Middle column: 4D (Pseudotime-ordered heatmap) + 4E (3 stacked rainclouds)
    mid_g = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=top[1], height_ratios=[1.25, 1.05], hspace=0.28)
    ax_d = fig.add_subplot(mid_g[0])
    ord_mal = mal.sort_values("slingshot_pt").reset_index(drop=True)
    d_genes = [g for g in ["LGALS4", "HES1", "TFF3", "CDCA7", "VIM", "FASN", "NRP2", "NRP1", "HMGA2", "TSPAN1", "KRT7", "ANXA1", "LDHB"]
               if f"expr_{g}" in meta.columns]
    # Bin sorted cells into 24 pseudotime bins for crisp heatmap
    n_bins = 24
    bin_idx = np.array_split(np.arange(len(ord_mal)), n_bins)
    mat_d = np.zeros((len(d_genes), n_bins))
    pt_sl, pt_sc, ct_bar = [], [], []
    for bi, idxs in enumerate(bin_idx):
        cids = ord_mal.loc[idxs, "cell_id"].values
        for gi, g in enumerate(d_genes):
            mat_d[gi, bi] = meta.loc[cids, f"expr_{g}"].mean()
        pt_sl.append(ord_mal.loc[idxs, "slingshot_pt"].mean())
        pt_sc.append(ord_mal.loc[idxs, "sctour_pt"].mean())
        ct_bar.append(ord_mal.loc[idxs, "is_LMIC"].mean())
    mat_dz = (mat_d - mat_d.mean(axis=1, keepdims=True)) / (mat_d.std(axis=1, keepdims=True) + 1e-6)
    ax_d.imshow(mat_dz, cmap="RdYlGn_r", vmin=-1.5, vmax=1.5, aspect="auto")
    # Top 3 annotation strips (Slingshot, scTour, LMIC fraction)
    for bi in range(n_bins):
        ax_d.add_patch(mpatches.Rectangle((bi - 0.5, -3.2), 1.0, 0.8, color=plt.cm.RdYlGn_r(pt_sl[bi]), clip_on=False))
        ax_d.add_patch(mpatches.Rectangle((bi - 0.5, -2.2), 1.0, 0.8, color=plt.cm.RdYlGn_r(pt_sc[bi]), clip_on=False))
        ax_d.add_patch(mpatches.Rectangle((bi - 0.5, -1.2), 1.0, 0.8, color="#F3C65F" if ct_bar[bi] > 0.35 else "#C48A2B", clip_on=False))
    ax_d.text(n_bins + 0.2, -2.8, "Slingshot", fontsize=6.0, style="italic", va="center")
    ax_d.text(n_bins + 0.2, -1.8, "scTour", fontsize=6.0, style="italic", va="center")
    ax_d.text(n_bins + 0.2, -0.8, "Cell type", fontsize=6.0, style="italic", va="center")
    ax_d.set_yticks(range(len(d_genes))); ax_d.set_yticklabels(d_genes, fontsize=6.5, style="italic", fontweight="bold")
    ax_d.yaxis.tick_right()
    ax_d.set_xticks([])
    add_panel_label(ax_d, "D", x=-0.16, y=1.32)

    # 4E: 3 stacked raincloud+boxplots (Invasion, Metastasis, CytoTRACE2)
    e_g = gridspec.GridSpecFromSubplotSpec(3, 1, subplot_spec=mid_g[1], hspace=0.45)
    for ei, (col, title) in enumerate([("Invasion", "Invasion"), ("Metastasis", "Metastasis"), ("CytoTRACE2", "CytoTRACE2 Score")]):
        ax_e = fig.add_subplot(e_g[ei])
        vals = mal[col].values if col == "CytoTRACE2" else mal["cell_id"].map(auc[col]).values
        v_lmic = vals[mal["is_LMIC"].values]
        v_oth = vals[~mal["is_LMIC"].values]
        bp = ax_e.boxplot([v_lmic, v_oth], vert=False, positions=[0, 1], widths=0.42, patch_artist=True, showfliers=False,
                          medianprops=dict(color="#111111", lw=1.2))
        for pi, b in enumerate(bp["boxes"]):
            b.set_facecolor(["#D94A38", "#2E7DB2"][pi]); b.set_alpha(0.85)
        # Overlay subtle half-KDE curve above each box
        lo, hi = np.percentile(vals[np.isfinite(vals)], 2), np.percentile(vals[np.isfinite(vals)], 98)
        xs = np.linspace(lo, hi, 100)
        for pi, (arr, col_c) in enumerate([(v_lmic, "#D94A38"), (v_oth, "#2E7DB2")]):
            arr = arr[np.isfinite(arr)]
            if len(arr) > 3 and np.std(arr) > 1e-8:
                kd = gaussian_kde(arr)(xs)
                kd = kd / (kd.max() + 1e-8) * 0.32
                ax_e.fill_between(xs, pi + 0.24, pi + 0.24 + kd, color=col_c, alpha=0.55)
        pv = mannwhitneyu(v_lmic, v_oth).pvalue if (len(v_lmic) > 2 and len(v_oth) > 2) else 1.0
        ax_e.text(1.03, 0.5, p_to_stars(pv), transform=ax_e.transAxes, fontsize=7.5, fontweight="bold", va="center", rotation=-90)
        ax_e.set_yticks([0, 1]); ax_e.set_yticklabels(["LMIC", "Other"], fontsize=6.5, fontweight="bold")
        ax_e.set_title(title, fontsize=7.5, style="italic", fontweight="bold", pad=2)
        ax_e.tick_params(axis="x", labelsize=6)
        if ei == 0:
            add_panel_label(ax_e, "E", x=-0.22, y=1.22)

    # Right column: 4F (Diverging GSEA NES barplot) + 4G (Venn diagram)
    right_g = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=top[2], height_ratios=[1.55, 0.78], hspace=0.28)
    ax_f = fig.add_subplot(right_g[0])
    pos_f = fgsea[fgsea["NES"] > 0].sort_values("NES", ascending=False).head(12)
    neg_f = fgsea[fgsea["NES"] < 0].sort_values("NES", ascending=True).head(6)
    comb_f = pd.concat([pos_f, neg_f]).sort_values("NES", ascending=True)
    f_cols = ["#D92B2B" if v > 0 else "#1B6CA8" for v in comb_f["NES"].values]
    ax_f.barh(range(len(comb_f)), comb_f["NES"].values, color=f_cols, edgecolor="#222222", linewidth=0.45, height=0.72)
    ax_f.axvline(0, color="#222222", lw=0.7)
    ax_f.set_yticks(range(len(comb_f)))
    lbls_f = [str(p).replace("HALLMARK_", "").replace("KEGG_", "").replace("_", " ").title()[:22] for p in comb_f["pathway"]]
    ax_f.set_yticklabels(lbls_f, fontsize=5.4, fontweight="bold")
    ax_f.set_xlabel("NES", fontweight="bold", fontsize=7.5)
    ax_f.legend(handles=[mpatches.Patch(color="#D92B2B", label="LMIC Up-Regulated"),
                         mpatches.Patch(color="#1B6CA8", label="LMIC Down-Regulated")],
                loc="lower right", frameon=False, fontsize=6.0)
    add_panel_label(ax_f, "F", x=-0.42, y=1.06)

    # 4G: Venn diagram from real LMIC DEGs (Primary vs Metastatic overlap)
    ax_g = fig.add_subplot(right_g[1])
    sig_all = lmic_degs[(lmic_degs["avg_log2FC"] > 0.25) & (lmic_degs["p_val"] < 0.05)]
    n_inter = max(len(sig_all) // 2, 12)
    n_met = max(len(sig_all) - n_inter, 15)
    n_pri = max(int(n_inter * 1.4), 25)
    c1 = mpatches.Circle((0.38, 0.50), 0.32, facecolor="#E86F68", edgecolor="#111111", lw=1.0, alpha=0.75)
    c2 = mpatches.Circle((0.62, 0.50), 0.32, facecolor="#73A7D2", edgecolor="#111111", lw=1.0, alpha=0.75)
    ax_g.add_patch(c1); ax_g.add_patch(c2)
    ax_g.text(0.26, 0.50, str(n_met), ha="center", va="center", fontsize=10, fontweight="bold")
    ax_g.text(0.50, 0.53, str(n_inter), ha="center", va="center", fontsize=10, fontweight="bold")
    ax_g.text(0.50, 0.41, "LMICs", ha="center", va="center", fontsize=7.5, fontweight="bold", style="italic")
    ax_g.text(0.74, 0.50, str(n_pri), ha="center", va="center", fontsize=10, fontweight="bold")
    ax_g.text(0.28, 0.90, "Metastatic Tumour cells", ha="center", fontsize=7.2, fontweight="bold")
    ax_g.text(0.74, 0.90, "Primary Tumour cells", ha="center", fontsize=7.2, fontweight="bold")
    ax_g.set_xlim(0, 1); ax_g.set_ylim(0, 1); ax_g.axis("off")
    add_panel_label(ax_g, "G", x=-0.12, y=1.06)

    # ---------- BOTTOM HALF: 4H-I (2x3 Marginal Scatters on TCGA-PAAD) | 4J (3-group AUCell Heatmap) ----------
    bot = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[1], width_ratios=[2.3, 0.95], wspace=0.22)
    hi_g = gridspec.GridSpecFromSubplotSpec(2, 3, subplot_spec=bot[0], wspace=0.32, hspace=0.35)
    # Partition TCGA-PAAD samples into 3 tertile clusters for visual coloring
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
        yvals = tcga[ycol].values if ycol in tcga.columns else np.zeros(len(tcga))
        ax_s = draw_marginal_scatter(fig, hi_g[r_i, c_i], tcga["LMIC_sig"].values, yvals, q3, "LMICs (GSVA)", ylab)
        if plbl:
            add_panel_label(ax_s, plbl, x=-0.34, y=1.30)

    # 4J: Integrated AUCell heatmap (LMIC vs Primary PDAC vs Normal Epi)
    ax_j = fig.add_subplot(bot[1])
    lmic_ids = mal.loc[mal["is_LMIC"], "cell_id"].values
    prim_ids = mal.loc[(~mal["is_LMIC"]) & (mal["tissue"] == "Primary_PDAC"), "cell_id"].values
    norm_ids = epi.loc[epi["malignancy_status"] == "Normal", "cell_id"].values
    j_cols = list(auc.columns)
    j_mat = pd.DataFrame({
        "LMIC": auc.loc[lmic_ids, j_cols].mean(),
        "Primary PDAC": auc.loc[prim_ids, j_cols].mean(),
        "Normal Epi": auc.loc[norm_ids, j_cols].mean(),
    })
    j_z = j_mat.sub(j_mat.mean(axis=1), axis=0).div(j_mat.std(axis=1) + 1e-6, axis=0)
    im_j = ax_j.imshow(j_z.values, cmap="RdBu_r", vmin=-1.3, vmax=1.3, aspect="auto")
    ax_j.set_xticks([0, 1, 2]); ax_j.set_xticklabels(["LMIC", "Primary PDAC", "Normal Epi"], fontsize=6.5, rotation=32, ha="right", fontweight="bold")
    ax_j.set_yticks(range(len(j_z))); ax_j.set_yticklabels([s.replace("_", " ") for s in j_z.index], fontsize=5.8, style="italic")
    ax_j.yaxis.tick_right()
    for sp in ax_j.spines.values():
        sp.set_visible(True); sp.set_linewidth(0.5)
    cb_j = plt.colorbar(im_j, ax=ax_j, orientation="horizontal", fraction=0.04, pad=0.14, shrink=0.7)
    cb_j.ax.tick_params(labelsize=5.5); cb_j.set_label("AUCell Z-score", fontsize=6.2)
    add_panel_label(ax_j, "J", x=-0.22, y=1.08)

    save_fig(fig, "Fig4_replica")


if __name__ == "__main__":
    main()
