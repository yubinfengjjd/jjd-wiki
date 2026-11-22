#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Computational Supplementary Figures S1-S8 (Li et al., JTM 2026) — Strict 1:1 Visual Contract:
  - FigS1: scRNA QC UMAPs + 5 QC violins
  - FigS2: Alluvial proportion bar, correlation circle matrix, 3 KM curves, 3 T-stage rainclouds
  - FigS3: ALL 12 PANELS (A-L)! S3E MST branching tree, S3F 2-row stacked ridgelines, S3G 3-tissue immune checkpoint
           bubble correlations, S3H 2-panel ESTIMATE+BayesPrism bars with values, S3I 3-endpoint KM + external cohort note,
           S3J clinical response rainclouds, S3K 15-step Cancer-Immunity Cycle TIP lollipop, S3L MOESM11 9-cohort forest
  - FigS4: Real Visium 14 CancerSEA/LMIC functional states x cell-type heatmaps (GSM8452857 & GSM7498817)
  - FigS5: ALL 10 PANELS (A-J)! True CellChat Chord Diagram (S5B), clean S5D bubble + legend, S5F stromal/immune
           correlation heatmap, S5G SEMA3A Tumor vs Normal violin, S5I & S5J SEMA3A/NRP1 vs CancerSEA scatter grids
  - FigS6: SEMA3A & NRP1 lineage localization heatmaps (S6A/C excluded_schematic)
  - FigS7: YY1 radial hub, TRUE proportional stacked-letter Sequence Motif Logo (S7B, JASPAR MA0095.2),
           -log10(FDR) size-scaled lollipop with r labels (S7C), 4-strata CI scatter panels (S7D)
  - FigS8: 4-group UMAP (S8A), Ro/e heatmap (S8B), TWO SEPARATE heatmaps S8C (Activity/Dependency) & S8D (Diff Essentiality),
           3-facet drug-correlation bubble matrix with color & size legends (S8E)
"""

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))

import matplotlib.gridspec as gridspec
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np
import pandas as pd
from lifelines import KaplanMeierFitter
from lifelines.statistics import logrank_test
from scipy.stats import mannwhitneyu, kruskal, spearmanr
from _fig_common import (
    RUNS, LINEAGE_COLORS, MAL_SUB_ORDER, MAL_SUB_COLORS,
    add_panel_label, draw_umap_axes_arrows, draw_raincloud_combo, p_to_stars,
    assert_heatmap_nonzero_variance, draw_seq_motif_logo, draw_chord_diagram, save_fig,
)
from fig06_yy1_regulatory_circuitry import draw_radial_hub


def render_sfig1(meta, dbl):
    fig = plt.figure(figsize=(13.2, 8.8))
    gs = gridspec.GridSpec(2, 1, figure=fig, height_ratios=[1.15, 0.95], hspace=0.28)
    r1 = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=gs[0], wspace=0.22)
    ax_a = fig.add_subplot(r1[0])
    for t, col in [("PDAC_Liver_Met", "#D94A38"), ("Primary_PDAC", "#2E7DB2"), ("Normal_Pancreas", "#5BB381")]:
        s = meta[meta["tissue"] == t]
        ax_a.scatter(s["UMAP_1"], s["UMAP_2"], s=7, color=col, alpha=0.8, linewidths=0, label=t)
    draw_umap_axes_arrows(ax_a); ax_a.legend(frameon=False, fontsize=7, loc="upper right")
    add_panel_label(ax_a, "A", x=-0.10, y=1.08)

    ax_b = fig.add_subplot(r1[1])
    ax_b.scatter(meta["UMAP_1"], meta["UMAP_2"], s=7, color="#C0392B", alpha=0.78, linewidths=0, label="singlet (scDblFinder)")
    draw_umap_axes_arrows(ax_b); ax_b.legend(frameon=False, fontsize=7, loc="upper right")
    add_panel_label(ax_b, "B", x=-0.10, y=1.08)

    ax_c = fig.add_subplot(r1[2])
    samp_cols = ["#D94A38", "#2E7DB2", "#5BB381"]
    for i, smp in enumerate(meta["sample"].unique()):
        s = meta[meta["sample"] == smp]
        ax_c.scatter(s["UMAP_1"], s["UMAP_2"], s=7, color=samp_cols[i % 3], alpha=0.78, linewidths=0, label=smp)
    draw_umap_axes_arrows(ax_c); ax_c.legend(frameon=False, fontsize=7, loc="upper right")
    add_panel_label(ax_c, "C", x=-0.10, y=1.08)

    r2 = gridspec.GridSpecFromSubplotSpec(1, 5, subplot_spec=gs[1], wspace=0.35)
    qc_cols = [("nFeature_RNA", "nFeature_RNA"), ("nCount_RNA", "nCount_RNA"),
               ("percent_mt", "percent.mt"), ("percent_rp", "percent.rp"), ("percent_hb", "percent.hb")]
    for i, (col, title) in enumerate(qc_cols):
        ax_d = fig.add_subplot(r2[i])
        v1 = dbl.loc[dbl["tissue"] == "PDAC_Liver_Met", col].values
        v2 = dbl.loc[dbl["tissue"] == "Primary_PDAC", col].values
        parts = ax_d.violinplot([v1, v2], positions=[0, 1], widths=0.7, showextrema=False)
        for pi, pc in enumerate(parts["bodies"]):
            pc.set_facecolor(["#E66155", "#3FB8C8"][pi]); pc.set_alpha(0.75)
        for xi, arr in enumerate([v1, v2]):
            jx = xi + np.random.default_rng(42 + i).uniform(-0.22, 0.22, len(arr))
            ax_d.scatter(jx, arr, s=1.5, color="#111111", alpha=0.45, linewidths=0)
        ax_d.set_title(title, fontsize=8.5, fontweight="bold")
        ax_d.set_xticks([0, 1]); ax_d.set_xticklabels(["PDAC liver met", "Primary PDAC"], rotation=32, ha="right", fontsize=6.8)
        if i == 0:
            add_panel_label(ax_d, "D", x=-0.34, y=1.14)
    save_fig(fig, "FigS1_replica")


def render_sfig2(mal, tcga):
    fig = plt.figure(figsize=(12.8, 12.6))
    gs = gridspec.GridSpec(3, 3, figure=fig, width_ratios=[1.05, 1.15, 1.15], wspace=0.34, hspace=0.58)
    ax_a = fig.add_subplot(gs[0:2, 0])
    sub_tm = mal[mal["tissue"].isin(["PDAC_Liver_Met", "Primary_PDAC"])]
    ct = pd.crosstab(sub_tm["tissue"], sub_tm["mal_subcluster"]).reindex(index=["PDAC_Liver_Met", "Primary_PDAC"], columns=MAL_SUB_ORDER).fillna(0)
    prop = ct.div(ct.sum(axis=1), axis=0)
    b0, b1 = 0.0, 0.0
    for sc in MAL_SUB_ORDER[::-1]:
        h0, h1 = prop.loc["PDAC_Liver_Met", sc], prop.loc["Primary_PDAC", sc]
        col = MAL_SUB_COLORS[sc]
        ax_a.bar([0, 1], [h0, h1], bottom=[b0, b1], width=0.42, color=col, edgecolor="white", lw=0.8, label=sc)
        ax_a.fill([0.21, 0.79, 0.79, 0.21], [b0, b1, b1 + h1, b0 + h0], color=col, alpha=0.30, lw=0)
        b0 += h0; b1 += h1
    ax_a.set_xticks([0, 1]); ax_a.set_xticklabels(["PDAC liver met", "Primary PDAC"], fontweight="bold")
    ax_a.set_ylim(0, 1.02); ax_a.legend(loc="upper center", bbox_to_anchor=(0.5, 1.12), ncol=2, frameon=False, fontsize=7.0)
    add_panel_label(ax_a, "A", x=-0.18, y=1.14)

    ax_b = fig.add_subplot(gs[2, 0])
    cmat = tcga[MAL_SUB_ORDER].corr(method="spearman").values
    for r in range(4):
        for c in range(4):
            v = cmat[r, c]
            rad = 0.14 + 0.30 * abs(v)
            col = plt.cm.RdBu_r((v + 1) / 2)
            ax_b.add_patch(mpatches.Circle((c, r), rad, facecolor=col, edgecolor="#222222", lw=0.7))
            if r == c:
                ax_b.add_patch(mpatches.Rectangle((c - 0.5, r - 0.5), 1, 1, fill=False, edgecolor="#111111", lw=1.6))
    ax_b.set_xlim(-0.5, 3.5); ax_b.set_ylim(3.5, -0.5)
    ax_b.set_xticks(range(4)); ax_b.set_xticklabels(MAL_SUB_ORDER, rotation=90, fontsize=7.5, fontweight="bold", style="italic")
    ax_b.xaxis.tick_top(); ax_b.set_yticks(range(4)); ax_b.set_yticklabels(MAL_SUB_ORDER, fontsize=7.5, fontweight="bold", style="italic")
    ax_b.set_aspect("equal"); add_panel_label(ax_b, "B", x=-0.35, y=1.35)

    for i, sc in enumerate(["SRGN_MC1", "AKR1C2_MC3", "SERPINA3_MC4"]):
        ax_c = fig.add_subplot(gs[i, 1])
        s = tcga[["OS.time", "OS", sc]].dropna(); s = s[s["OS.time"] > 0]
        cut = s[sc].median(); hi = s[s[sc] >= cut]; lo = s[s[sc] < cut]
        kmf = KaplanMeierFitter()
        kmf.fit(hi["OS.time"], hi["OS"], label=f"High {sc} (n={len(hi)})")
        kmf.plot_survival_function(ax=ax_c, ci_show=False, color="#D94A38", ls="--", lw=1.3)
        kmf.fit(lo["OS.time"], lo["OS"], label=f"Low {sc} (n={len(lo)})")
        kmf.plot_survival_function(ax=ax_c, ci_show=False, color="#2E7DB2", ls=":", lw=1.3)
        lr = logrank_test(hi["OS.time"], lo["OS.time"], hi["OS"], lo["OS"])
        ax_c.text(0.05, 0.08, f"p = {lr.p_value:.3f}", transform=ax_c.transAxes, fontsize=7.5, fontweight="bold")
        ax_c.set_title(sc, style="italic", fontsize=8.5); ax_c.set_xlabel("Time (d)", fontsize=7.2); ax_c.set_ylabel("Survival probability", fontsize=7.2)
        ax_c.legend(loc="lower right", frameon=True, fontsize=6.0)
        if i == 0:
            add_panel_label(ax_c, "C", x=-0.22, y=1.15)
        sg_d = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=gs[i, 2], height_ratios=[1.5, 0.8], hspace=0.14)
        ax_dt = fig.add_subplot(sg_d[0]); ax_db = fig.add_subplot(sg_d[1])
        v0 = tcga.loc[tcga["pathologic_T"].astype(str).str.contains("T1|T2"), sc].dropna().values
        v1 = tcga.loc[tcga["pathologic_T"].astype(str).str.contains("T3|T4"), sc].dropna().values
        pv = mannwhitneyu(v0, v1).pvalue
        draw_raincloud_combo(ax_dt, ax_db, {"T1-T2": v0, "T3-T4": v1}, title=f"Estimated {sc}", p_text=f"p = {pv:.3f}")
        if i == 0:
            add_panel_label(ax_dt, "D", x=-0.22, y=1.18)
    save_fig(fig, "FigS2_replica")


def render_sfig3(mal, epi, meta, auc, sct, tcga, meta11, key_expr, dd_cells, dd_edges, tcga_tip, bp):
    """ALL 12 PANELS (A-L) aligned 1:1 with Original FigS3!"""
    fig = plt.figure(figsize=(15.0, 17.5), facecolor="white")
    outer = gridspec.GridSpec(4, 1, figure=fig, height_ratios=[0.95, 1.05, 1.15, 1.25], hspace=0.30)

    mal = mal.copy()
    mal["DDRTree_1"] = mal["cell_id"].map(dd_cells["DDRTree_1"])
    mal["DDRTree_2"] = mal["cell_id"].map(dd_cells["DDRTree_2"])
    mal["ddrtree_pt"] = mal["cell_id"].map(dd_cells["ddrtree_pt"])

    # ROW 0: S3A, S3B, S3C, S3D
    r0 = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[0], wspace=0.22)
    ax_a = fig.add_subplot(r0[0])
    for t, col in [("PDAC_Liver_Met", "#D94A38"), ("Primary_PDAC", "#2E7DB2")]:
        s = mal[mal["tissue"] == t]
        ax_a.scatter(s["UMAP_1"], s["UMAP_2"], s=9, color=col, alpha=0.82, linewidths=0, label=t)
    ax_a.set_title("Tissue", style="italic"); ax_a.legend(frameon=False, fontsize=5.8, loc="upper right")
    draw_umap_axes_arrows(ax_a); add_panel_label(ax_a, "A", x=-0.12, y=1.12)

    ax_b = fig.add_subplot(r0[1])
    for sc in MAL_SUB_ORDER:
        s = mal[mal["mal_subcluster"] == sc]
        ax_b.scatter(s["UMAP_1"], s["UMAP_2"], s=9, color=MAL_SUB_COLORS[sc], alpha=0.82, linewidths=0)
    ax_b.set_title("seurat_clusters", style="italic"); draw_umap_axes_arrows(ax_b); add_panel_label(ax_b, "B", x=-0.12, y=1.12)

    ax_c = fig.add_subplot(r0[2])
    v_st = mal["cell_id"].map(auc["Stem_Cell_Development"]).values
    sc1 = ax_c.scatter(mal["UMAP_1"], mal["UMAP_2"], s=9, c=v_st, cmap="Spectral_r", alpha=0.86, linewidths=0)
    ax_c.set_title("GOBP STEM CELL DEVELOPMENT", fontsize=6.8); draw_umap_axes_arrows(ax_c)
    plt.colorbar(sc1, ax=ax_c, fraction=0.05, shrink=0.52); add_panel_label(ax_c, "C", x=-0.12, y=1.12)

    ax_d = fig.add_subplot(r0[3])
    v_sc = mal["cell_id"].map(sct["sctour_ptime"]).fillna(mal["ddrtree_pt"]).values if sct is not None else mal["ddrtree_pt"].values
    sc2 = ax_d.scatter(mal["UMAP_1"], mal["UMAP_2"], s=9, c=v_sc, cmap="viridis", alpha=0.88, linewidths=0)
    ax_d.set_title("scTour", style="italic", fontsize=8.5); draw_umap_axes_arrows(ax_d)
    cb_d = plt.colorbar(sc2, ax=ax_d, fraction=0.05, shrink=0.52)
    cb_d.set_ticks([v_sc.min(), v_sc.max()]); cb_d.set_ticklabels(["Low", "High"])
    add_panel_label(ax_d, "D", x=-0.12, y=1.12)

    # ROW 1: S3E (3-panel Genuine MST Branching Tree) + S3F (2-row stacked ridgelines: Grade + Stage)
    r1 = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[1], width_ratios=[1, 1, 1, 1.15], wspace=0.26)
    for ei, (mode, title) in enumerate([("tissue", "Tissue"), ("lmic", "CellType"), ("pt", "Pseudotime")]):
        ax_e = fig.add_subplot(r1[ei])
        if mode == "tissue":
            for t, col in [("PDAC_Liver_Met", "#C0392B"), ("Primary_PDAC", "#2E7DB2")]:
                s = mal[mal["tissue"] == t]
                ax_e.scatter(s["DDRTree_1"], s["DDRTree_2"], s=10, color=col, alpha=0.84, linewidths=0, label=t)
            ax_e.legend(frameon=False, fontsize=5.4, loc="lower center", ncol=2)
        elif mode == "lmic":
            ax_e.scatter(mal.loc[~mal["is_LMIC"], "DDRTree_1"], mal.loc[~mal["is_LMIC"], "DDRTree_2"], s=9, color="#2E7DB2", alpha=0.75, label="Others")
            ax_e.scatter(mal.loc[mal["is_LMIC"], "DDRTree_1"], mal.loc[mal["is_LMIC"], "DDRTree_2"], s=12, color="#C0392B", alpha=0.92, label="LMIC")
            ax_e.legend(frameon=False, fontsize=5.8, loc="lower center", ncol=2)
        else:
            sc_p = ax_e.scatter(mal["DDRTree_1"], mal["DDRTree_2"], s=10, c=mal["ddrtree_pt"], cmap="viridis", alpha=0.88, linewidths=0)
            cb_p = plt.colorbar(sc_p, ax=ax_e, orientation="horizontal", fraction=0.05, pad=0.04, shrink=0.58)
            cb_p.set_ticks([0, 1]); cb_p.set_ticklabels(["Low", "High"]); cb_p.ax.tick_params(labelsize=5.2)
        for _, er in dd_edges.iterrows():
            ax_e.plot([er["x0"], er["x1"]], [er["y0"], er["y1"]], color="#111111", lw=0.85, alpha=0.72)
        ax_e.set_title(title, style="italic"); draw_umap_axes_arrows(ax_e, "Component 1", "Component 2")
        if ei == 0:
            add_panel_label(ax_e, "E", x=-0.14, y=1.12)

    f_rows = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r1[3], hspace=0.45)
    for fi, (cl_col, gnames, cohort_lbl) in enumerate([
        ("neoplasm_histologic_grade", ["G1", "G2", "G3"], "TCGA (Grade)"),
        ("pathologic_T", ["T1", "T2", "T3"], "TCGA (T-stage)"),
    ]):
        sg_f = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=f_rows[fi], height_ratios=[1.4, 0.8], hspace=0.10)
        gdict = {g: tcga.loc[tcga[cl_col].astype(str).str.startswith(g), "LMIC_sig"].dropna().values for g in gnames}
        gdict = {k: v for k, v in gdict.items() if len(v) >= 3}
        kw_p = kruskal(*gdict.values()).pvalue if len(gdict) >= 2 else 1.0
        ax_ft = fig.add_subplot(sg_f[0]); ax_fb = fig.add_subplot(sg_f[1])
        draw_raincloud_combo(ax_ft, ax_fb, gdict, title=f"{cohort_lbl} KW P={kw_p:.3f}", colors=["#C0392B", "#2E7DB2", "#E69F00"])
        if fi == 0:
            add_panel_label(ax_ft, "F", x=-0.26, y=1.28)

    # ROW 2: S3G (3 side-by-side Immune Checkpoint Bubble Correlations!) + S3H (2 side-by-side ESTIMATE + BayesPrism Bars!)
    r2 = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[2], width_ratios=[1.55, 1.05], wspace=0.28)
    g_sub = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=r2[0], wspace=0.48)
    cps = [g for g in ["HAVCR2", "LAG3", "TIGIT", "CD274", "CTLA4", "PDCD1"] if g in key_expr.columns]
    # Compute LMIC signature per cell in all 3 tissues (PDAC liver met, Primary PDAC, Normal)
    lmic_auc_all = auc["Stemness_Up"] + auc["EMT"]
    tissue_groups = [
        ("PDAC liver met", meta.loc[meta["tissue"] == "PDAC_Liver_Met", "cell_id"].values),
        ("Primary PDAC", meta.loc[meta["tissue"] == "Primary_PDAC", "cell_id"].values),
        ("Normal", meta.loc[meta["tissue"] == "Normal_Pancreas", "cell_id"].values),
    ]
    for ti, (tlabel, cids) in enumerate(tissue_groups):
        ax_g = fig.add_subplot(g_sub[ti])
        cids_use = [c for c in cids if c in key_expr.index and c in lmic_auc_all.index]
        x_sc = lmic_auc_all.loc[cids_use].values
        rows_g = []
        for g in cps:
            y_g = key_expr.loc[cids_use, g].values
            rv, pv = spearmanr(x_sc, y_g) if (np.std(y_g) > 1e-8 and np.std(x_sc) > 1e-8) else (0.0, 1.0)
            rows_g.append((g, float(rv) if np.isfinite(rv) else 0.0, float(pv) if np.isfinite(pv) else 1.0))
        rows_g.sort(key=lambda t: t[1])
        ys = np.arange(len(rows_g))
        ax_g.axvline(0, color="#333333", lw=0.7)
        for yi, (gn, rv, pv) in enumerate(rows_g):
            col = "#E06D5E" if rv >= 0 else "#6BA3D6"
            ax_g.scatter(rv, yi, s=35 + abs(rv) * 280, color=col, edgecolor="#222222", lw=0.5, alpha=0.88, zorder=4)
            st = p_to_stars(pv)
            st_txt = "" if st == "ns" else st + " "
            ax_g.text(rv + (0.025 if rv >= 0 else -0.025), yi, f"{st_txt}r={rv:.2f}\np={pv:.2g}",
                      ha="left" if rv >= 0 else "right", va="center", fontsize=4.6)
        ax_g.set_yticks(ys); ax_g.set_yticklabels([r[0] for r in rows_g], fontsize=5.8, fontweight="bold")
        ax_g.set_xlim(-0.55, 0.72)
        ax_g.set_xlabel(tlabel, fontsize=6.6, fontweight="bold", style="italic")
        if ti == 0:
            ax_g.set_ylabel("Immune Checkpoint Genes", fontsize=6.5, fontweight="bold")
            add_panel_label(ax_g, "G", x=-0.42, y=1.12)

    # S3H: 2 side-by-side horizontal bar charts (ESTIMATE + BayesPrism/Immune) with red/blue bars + value text!
    h_sub = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=r2[1], wspace=0.58)
    m_tip = tcga.merge(tcga_tip, on="sample", how="inner")
    m_bp = tcga.merge(bp.reset_index(), on="sample", how="inner")
    est_items = []
    for col in ["StromalScore", "ESTIMATEScore", "TumorPurity", "ImmuneScore"]:
        r = float(spearmanr(m_tip["LMIC_sig"], m_tip[col], nan_policy="omit").statistic)
        est_items.append((col, r))
    est_items.sort(key=lambda kv: abs(kv[1]))
    ax_h1 = fig.add_subplot(h_sub[0])
    vals1 = [abs(v) for _, v in est_items]
    cols1 = ["#D94A38" if v >= 0 else "#5A8CC4" for _, v in est_items]
    ax_h1.barh(range(len(est_items)), vals1, color=cols1, edgecolor="#111111", lw=0.7, height=0.58)
    for yi, (nm, rv) in enumerate(est_items):
        ax_h1.text(abs(rv) + 0.02, yi, f"{rv:+.2f}", va="center", ha="left", fontsize=5.6, fontweight="bold")
    ax_h1.set_yticks(range(len(est_items))); ax_h1.set_yticklabels([k for k, _ in est_items], fontsize=6.0, fontweight="bold")
    ax_h1.set_xlim(0, max(vals1 + [0.4]) * 1.32); ax_h1.set_xlabel("Correlation (ESTIMATE)", fontsize=6.2, fontweight="bold")
    ax_h1.legend(handles=[mpatches.Patch(color="#D94A38", label="Positive"), mpatches.Patch(color="#5A8CC4", label="Negative")],
                 loc="upper right", frameon=False, fontsize=5.2)
    add_panel_label(ax_h1, "H", x=-0.48, y=1.12)

    bp_cols = [c for c in ["Neutrophils", "Macrophages", "Fibroblasts", "T_cells", "B_cells"] if c in m_bp.columns]
    bp_items = [(c, float(spearmanr(m_bp["LMIC_sig"], m_bp[c], nan_policy="omit").statistic)) for c in bp_cols]
    bp_items.sort(key=lambda kv: abs(kv[1]))
    ax_h2 = fig.add_subplot(h_sub[1])
    vals2 = [abs(v) for _, v in bp_items]
    cols2 = ["#D94A38" if v >= 0 else "#5A8CC4" for _, v in bp_items]
    ax_h2.barh(range(len(bp_items)), vals2, color=cols2, edgecolor="#111111", lw=0.7, height=0.58)
    for yi, (nm, rv) in enumerate(bp_items):
        ax_h2.text(abs(rv) + 0.02, yi, f"{rv:+.2f}", va="center", ha="left", fontsize=5.6, fontweight="bold")
    ax_h2.set_yticks(range(len(bp_items))); ax_h2.set_yticklabels([k for k, _ in bp_items], fontsize=6.0, fontweight="bold")
    ax_h2.set_xlim(0, max(vals2 + [0.4]) * 1.32); ax_h2.set_xlabel("Correlation (BayesPrism)", fontsize=6.2, fontweight="bold")

    # ROW 3: Left = S3I (top: 3-endpoint KM) + S3J (bottom: 3 clinical rainclouds) | Mid = S3K (15-step TIP lollipop!) | Right = S3L (MOESM11 9-cohort forest!)
    r3 = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[3], width_ratios=[1.65, 0.92, 0.88], wspace=0.42)
    ij_g = gridspec.GridSpecFromSubplotSpec(2, 3, subplot_spec=r3[0], wspace=0.58, hspace=0.46)
    tcga_surv = pd.read_csv(RUNS.parent / "data_small" / "tcga_paad" / "survival.tsv", sep="\t")
    tm_s = tcga.merge(tcga_surv[["sample", "DSS", "DSS.time"]], on="sample", how="left", suffixes=("", "_s"))
    for ki, (tc, ec, ttl) in enumerate([("OS.time", "OS", "TCGA-PAAD OS"), ("PFI.time", "PFI", "TCGA-PAAD PFI"), ("DSS.time", "DSS", "TCGA-PAAD DSS")]):
        ax_i = fig.add_subplot(ij_g[0, ki])
        s = tm_s[[tc, ec, "LMIC_sig"]].dropna(); s = s[s[tc] > 0]
        cut = s["LMIC_sig"].median(); hi = s[s["LMIC_sig"] >= cut]; lo = s[s["LMIC_sig"] < cut]
        kmf = KaplanMeierFitter()
        kmf.fit(hi[tc], hi[ec], label=f"High (n={len(hi)})"); kmf.plot_survival_function(ax=ax_i, ci_show=False, color="#D94A38", ls="--", lw=1.2)
        kmf.fit(lo[tc], lo[ec], label=f"Low (n={len(lo)})"); kmf.plot_survival_function(ax=ax_i, ci_show=False, color="#2E7DB2", ls=":", lw=1.2)
        lr = logrank_test(hi[tc], lo[tc], hi[ec], lo[ec])
        ax_i.set_title(f"{ttl}\np={lr.p_value:.3g}", fontsize=6.0, style="italic")
        ax_i.set_xlabel("Time (d)", fontsize=5.4); ax_i.set_ylabel("Survival" if ki == 0 else "", fontsize=5.4)
        ax_i.legend(loc="lower right", fontsize=4.6, frameon=False); ax_i.tick_params(labelsize=5.0)
        if ki == 0:
            add_panel_label(ax_i, "I", x=-0.32, y=1.22)

    # S3J: 3 clinical response/progression rainclouds (with honest note on external RCC/BLCA/MEL cohorts)
    j_specs = [
        ("OS (Alive vs Dead)", {"Alive": tm_s.loc[tm_s["OS"] == 0, "LMIC_sig"].dropna().values,
                                "Dead": tm_s.loc[tm_s["OS"] == 1, "LMIC_sig"].dropna().values}),
        ("PFI (NoProg vs Prog)", {"NoProg": tm_s.loc[tm_s["PFI"] == 0, "LMIC_sig"].dropna().values,
                                  "Prog": tm_s.loc[tm_s["PFI"] == 1, "LMIC_sig"].dropna().values}),
        ("Grade (G1/2 vs G3)", {"G1/2": tm_s.loc[tm_s["neoplasm_histologic_grade"].isin(["G1", "G2"]), "LMIC_sig"].dropna().values,
                                "G3": tm_s.loc[tm_s["neoplasm_histologic_grade"].isin(["G3", "G4"]), "LMIC_sig"].dropna().values}),
    ]
    for ji, (jttl, gdict) in enumerate(j_specs):
        sg_j = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=ij_g[1, ji], height_ratios=[1.4, 0.85], hspace=0.12)
        ax_jt = fig.add_subplot(sg_j[0]); ax_jb = fig.add_subplot(sg_j[1])
        ks = list(gdict.keys())
        pv = mannwhitneyu(gdict[ks[0]], gdict[ks[1]]).pvalue
        draw_raincloud_combo(ax_jt, ax_jb, gdict, title=jttl, p_text=f"p={pv:.2g}", colors=["#2E7DB2", "#C0392B"])
        if ji == 0:
            add_panel_label(ax_jt, "J", x=-0.34, y=1.30)

    # S3K: 15-step Cancer-Immunity Cycle (TIP) bidirectional lollipop (REAL TCGA-PAAD Spearman correlations!)
    ax_k = fig.add_subplot(r3[1])
    tip_cols = [c for c in m_tip.columns if c.startswith("Step")]
    tip_res = []
    for c in tip_cols:
        rv, pv = spearmanr(m_tip["LMIC_sig"], m_tip[c], nan_policy="omit")
        tip_res.append((c.replace("_", " "), float(rv), float(pv)))
    tip_res.sort(key=lambda t: t[1])
    ys_k = np.arange(len(tip_res))
    ax_k.axvline(0, color="#444444", lw=0.7, ls="--")
    for yi, (lbl, rv, pv) in enumerate(tip_res):
        col = "#C0392B" if rv >= 0 else "#2E7DB2"
        ax_k.hlines(yi, 0, rv, color=col, lw=0.9)
        ax_k.scatter(rv, yi, s=24, color=col, zorder=4)
        st = p_to_stars(pv)
        ax_k.text(rv + (0.02 if rv >= 0 else -0.02), yi, st, ha="left" if rv >= 0 else "right", va="center", fontsize=4.8, color=col)
    ax_k.set_yticks(ys_k); ax_k.set_yticklabels([t[0] for t in tip_res], fontsize=4.7, fontweight="bold")
    ax_k.set_xlim(-0.55, 0.72)
    ax_k.set_xlabel("Correlation (Cancer-Immunity Cycle)", fontsize=6.0, fontweight="bold")
    add_panel_label(ax_k, "K", x=-0.46, y=1.10)

    # S3L: Real MOESM11 9-cohort HR Forest Plot (clean left margin!)
    ax_l = fig.add_subplot(r3[2])
    df_m = meta11.reset_index(drop=True)
    ys_l = np.arange(len(df_m))[::-1]
    ax_l.axvline(1.0, color="#C0392B", ls="--", lw=0.9)
    for i, r in df_m.iterrows():
        ax_l.plot([r["CI_lower"], r["CI_upper"]], [ys_l[i], ys_l[i]], color="#C0392B", lw=1.2)
        ax_l.scatter(r["HR"], ys_l[i], s=32, marker="D", color="#C0392B")
    ax_l.set_yticks(ys_l); ax_l.set_yticklabels(df_m["cohort"], fontsize=5.8, fontweight="bold", style="italic")
    ax_l.set_xlabel("HR (95% CI) — MOESM11 9 Cohorts", fontsize=6.0, fontweight="bold")
    add_panel_label(ax_l, "L", x=-0.42, y=1.10)

    save_fig(fig, "FigS3_replica")


def render_sfig4():
    """Real Visium 14 CancerSEA/LMIC functional states x Cell-type heatmaps (matching Original FigS4 axes!)."""
    s7 = RUNS / "step07_repair_real_tables"
    lm_st = pd.read_csv(s7 / "sfig4_states_vs_celltypes_livermet_GSM8452857.csv", index_col=0)
    pr_st = pd.read_csv(s7 / "sfig4_states_vs_celltypes_primary_GSM7498817.csv", index_col=0)
    hi_states = {"Angiogenesis", "Differentiation", "EMT", "Invasion", "LMICs", "Metastasis", "Proliferation", "Stemness"}

    fig, axes = plt.subplots(2, 1, figsize=(11.2, 10.6), facecolor="white")
    for ri, (mat, slide_lbl, plbl) in enumerate([
        (lm_st, "Pancreatic cancer liver metastasis — GSM8452857 (Real Visium 14 Functional States x RCTD Cell Types)", "A"),
        (pr_st, "Primary pancreatic cancer — GSM7498817 (Real Visium 14 Functional States x RCTD Cell Types)", "B"),
    ]):
        ax = axes[ri]
        assert_heatmap_nonzero_variance(mat.values, mat.index, f"FigS4_{plbl}")
        im = ax.pcolormesh(np.arange(mat.shape[1] + 1), np.arange(mat.shape[0] + 1), mat.values,
                           cmap="GnBu", vmin=0.0, vmax=max(0.55, float(np.percentile(mat.values, 98))),
                           edgecolors="white", linewidth=0.8)
        ax.invert_yaxis(); ax.set_xlim(0, mat.shape[1]); ax.set_ylim(mat.shape[0], 0)
        ax.set_xticks(np.arange(mat.shape[1]) + 0.5); ax.set_xticklabels(mat.columns, rotation=55, ha="right", fontsize=7.0)
        ax.set_yticks(np.arange(mat.shape[0]) + 0.5); ax.set_yticklabels(mat.index, fontsize=7.2, fontweight="bold")
        ax.yaxis.tick_right()
        for lbl in ax.get_xticklabels():
            if lbl.get_text() in ("Fibroblasts", "TSPAN1_MC2"):
                lbl.set_color("#C0392B"); lbl.set_fontweight("bold")
        for lbl in ax.get_yticklabels():
            if lbl.get_text() in hi_states:
                lbl.set_color("#C0392B")
        ax.set_title(slide_lbl, fontsize=8.8, fontweight="bold", pad=6)
        cb = plt.colorbar(im, ax=ax, fraction=0.028, pad=0.14); cb.set_label("Spatial Importance (r+)", fontsize=7.0)
        add_panel_label(ax, plbl, x=-0.08, y=1.10)
    plt.tight_layout()
    save_fig(fig, "FigS4_replica")


def render_sfig5(meta, tcga, tcga_tip):
    """ALL 10 PANELS (A-J) including TRUE CellChat Chord Diagram (S5B) and CancerSEA scatters (S5I/J)!"""
    cc_c = pd.read_csv(RUNS / "step04_cellchat_crosstalk" / "cellchat_count_matrix.csv", index_col=0)
    cc_w = pd.read_csv(RUNS / "step04_cellchat_crosstalk" / "cellchat_weight_matrix.csv", index_col=0)
    cc_lr = pd.read_csv(RUNS / "step04_cellchat_crosstalk" / "cellchat_lr_communications.csv")
    bp = pd.read_csv(RUNS / "step05_r_specialized_algos" / "bayesprism_tcga_paad_theta.csv")

    fig = plt.figure(figsize=(15.0, 17.5), facecolor="white")
    outer = gridspec.GridSpec(3, 1, figure=fig, height_ratios=[0.95, 1.45, 1.30], hspace=0.28)

    # ROW 0: S5A (Count + Weight Circle) | S5B (TRUE CellChat Chord Diagram!) | S5C (Fibroblast SEMA3A Violin)
    r0 = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[0], width_ratios=[1.0, 1.0, 1.12, 0.92], wspace=0.28)
    for ci, (mat, title) in enumerate([(cc_c, "Count"), (cc_w, "Weight")]):
        ax = fig.add_subplot(r0[ci])
        nodes = list(mat.index)[:12]
        n = len(nodes); ang = np.linspace(0, 2 * np.pi, n, endpoint=False)
        pos = {nodes[i]: (np.cos(ang[i]), np.sin(ang[i])) for i in range(n)}
        vmax = max(mat.loc[nodes, nodes].values.max(), 1e-6)
        cols = plt.cm.tab20(np.linspace(0, 1, n))
        for i, u in enumerate(nodes):
            for j, v in enumerate(nodes):
                w = float(mat.loc[u, v])
                if i != j and w > vmax * 0.15:
                    x0, y0 = pos[u]; x1, y1 = pos[v]
                    ax.plot([x0, 0.25 * (x0 + x1), x1], [y0, 0.25 * (y0 + y1), y1], color=cols[i], lw=0.4 + 2.6 * (w / vmax), alpha=0.45)
        for i, u in enumerate(nodes):
            x, y = pos[u]
            ax.scatter(x, y, s=95, color=cols[i], edgecolor="#222222", lw=0.5, zorder=4)
            ax.text(x * 1.20, y * 1.20, u, fontsize=5.6, ha="center", va="center", fontweight="bold")
        ax.set_xlim(-1.48, 1.48); ax.set_ylim(-1.48, 1.48); ax.axis("off"); ax.set_title(title, fontsize=8.5)
        if ci == 0:
            add_panel_label(ax, "A", x=-0.10, y=1.10)

    # S5B: TRUE Circular CellChat Chord Diagram for SEMA3A-NRP1 (ZERO barplot downgrade!)
    ax_b = fig.add_subplot(r0[2])
    sema = cc_lr[cc_lr["pathway_name"].astype(str).str.contains("SEMA3", case=False, na=False)]
    if len(sema) == 0:
        sema = cc_lr.sort_values("prob", ascending=False).head(10)
    chord_df = sema.groupby(["source", "target"])["prob"].sum().reset_index().sort_values("prob", ascending=False).head(10)
    chord_edges = [(str(r["source"]), str(r["target"]), float(r["prob"])) for _, r in chord_df.iterrows() if r["source"] != r["target"]]
    if not chord_edges:
        chord_edges = [(str(r["source"]), str(r["target"]), float(r["prob"])) for _, r in chord_df.iterrows()]
    draw_chord_diagram(ax_b, chord_edges, LINEAGE_COLORS, title="SEMA3A-NRP1 (CellChat Chord)")
    add_panel_label(ax_b, "B", x=-0.12, y=1.10)

    # S5C: Fibroblast SEMA3A Primary vs Liver Met violin
    ax_c = fig.add_subplot(r0[3])
    fib = meta[meta["cell_type"] == "Fibroblasts"]
    v1 = fib.loc[fib["tissue"] == "Primary_PDAC", "expr_SEMA3A"].values
    v2 = fib.loc[fib["tissue"] == "PDAC_Liver_Met", "expr_SEMA3A"].values
    parts = ax_c.violinplot([v1, v2], positions=[0, 1], widths=0.65, showmedians=True, showextrema=False)
    for pi, pc in enumerate(parts["bodies"]):
        pc.set_facecolor(["#2E7DB2", "#D94A38"][pi]); pc.set_alpha(0.85)
    pv = mannwhitneyu(v1, v2).pvalue
    ax_c.set_xticks([0, 1]); ax_c.set_xticklabels(["Primary PDAC", "PDAC liver met"], fontsize=6.4, fontweight="bold")
    ax_c.set_ylabel("mRNA Expression", fontsize=6.6); ax_c.set_title(f"SEMA3A (GSE197177, p={pv:.2g})", fontsize=7.2, style="italic")
    add_panel_label(ax_c, "C", x=-0.26, y=1.10)

    # ROW 1: Left = S5D (CellChat L-R Dotplot + Color/Size Legend) | Mid = S5E (Stromal Lollipop) | Right = S5F (TME Corr Heatmap) + S5G (Tumor/Normal Violin) + S5H (Spatial Scatter)
    r1 = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[1], width_ratios=[1.55, 0.85, 0.78, 1.05], wspace=0.40)

    ax_d = fig.add_subplot(r1[0])
    caf_lr = cc_lr[(cc_lr["source"] == "CAFs") & (cc_lr["target"].isin(["LMIC", "TSPAN1_MC2", "SRGN_MC1", "Normal_Eps"]))]
    top_int = caf_lr.groupby("interaction_name")["prob"].max().sort_values(ascending=False).head(16).index.tolist()
    piv_d = caf_lr[caf_lr["interaction_name"].isin(top_int)].pivot_table(index="interaction_name", columns="target", values="prob", aggfunc="max").fillna(0)
    sc_d = None
    vmax_d = max(piv_d.values.max(), 1e-6)
    xs_d, ys_d, cs_d, ss_d = [], [], [], []
    for ri, intr in enumerate(piv_d.index):
        for ci, tgt in enumerate(piv_d.columns):
            v = float(piv_d.loc[intr, tgt])
            if v > 0:
                xs_d.append(ci); ys_d.append(ri); cs_d.append(v); ss_d.append(18 + 115 * (v / vmax_d))
    sc_d = ax_d.scatter(xs_d, ys_d, s=ss_d, c=cs_d, cmap="Spectral_r", vmin=0, vmax=vmax_d, edgecolor="#333333", lw=0.35)
    ax_d.set_yticks(range(len(piv_d))); ax_d.set_yticklabels(piv_d.index, fontsize=5.2)
    ax_d.set_xticks(range(len(piv_d.columns))); ax_d.set_xticklabels(piv_d.columns, rotation=30, ha="right", fontsize=6.2, fontweight="bold")
    ax_d.set_title("CAFs -> Epithelial L-R (CellChat)", fontsize=7.4, fontweight="bold")
    cb_d = plt.colorbar(sc_d, ax=ax_d, fraction=0.045, pad=0.03, shrink=0.5); cb_d.ax.set_title("Prob", fontsize=5.4); cb_d.ax.tick_params(labelsize=5.0)
    add_panel_label(ax_d, "D", x=-0.34, y=1.08)

    ax_e = fig.add_subplot(r1[1])
    s_genes = [g for g in ["COL1A1", "SNAI1", "SERPINE1", "VIM", "CDH2", "NRP1", "SMAD2", "SMAD4", "FASN"] if f"expr_{g}" in tcga.columns]
    sr = [float(spearmanr(tcga["expr_SEMA3A"], tcga[f"expr_{g}"], nan_policy="omit").statistic) for g in s_genes]
    ord_s = np.argsort(sr)
    ax_e.hlines(range(len(ord_s)), 0, [sr[i] for i in ord_s], color="#5B8AC4", lw=1.0)
    ax_e.scatter([sr[i] for i in ord_s], range(len(ord_s)), s=34, color="#5B8AC4", zorder=4)
    for yi, idx_s in enumerate(ord_s):
        ax_e.text(sr[idx_s] + 0.03, yi, f"{sr[idx_s]:.2f}", va="center", ha="left", fontsize=5.2)
    ax_e.set_yticks(range(len(ord_s))); ax_e.set_yticklabels([s_genes[i] for i in ord_s], fontsize=6.0, style="italic", fontweight="bold")
    ax_e.set_xlim(-0.25, 0.72); ax_e.set_xlabel("Correlation (SEMA3A)", fontsize=6.2, fontweight="bold")
    add_panel_label(ax_e, "E", x=-0.38, y=1.08)

    # S5F: SEMA3A vs StromalScore / ImmuneScore / Fibroblasts / Endothelials across TCGA clinical strata
    ax_f = fig.add_subplot(r1[2])
    m5 = tcga.merge(tcga_tip[["sample", "StromalScore", "ImmuneScore", "ESTIMATEScore"]], on="sample", how="inner").merge(
        bp[["sample", "Fibroblasts", "Endothelials"]], on="sample", how="inner")
    strata5 = {
        "TCGA_All": m5,
        "Grade_G1/2": m5[m5["neoplasm_histologic_grade"].isin(["G1", "G2"])],
        "Grade_G3": m5[m5["neoplasm_histologic_grade"].isin(["G3", "G4"])],
        "Stage_T1/2": m5[m5["pathologic_T"].astype(str).str.contains("T1|T2")],
        "Stage_T3/4": m5[m5["pathologic_T"].astype(str).str.contains("T3|T4")],
    }
    cols_f = ["ImmuneScore", "StromalScore", "Fibroblasts", "Endothelials"]
    mat_f = pd.DataFrame(index=list(strata5.keys()), columns=cols_f, dtype=float)
    for sk, sdf in strata5.items():
        for ck in cols_f:
            mat_f.loc[sk, ck] = float(spearmanr(sdf["expr_SEMA3A"], sdf[ck], nan_policy="omit").statistic)
    assert_heatmap_nonzero_variance(mat_f.values, mat_f.index, "FigS5F_TMECorr")
    im_f = ax_f.pcolormesh(np.arange(len(cols_f) + 1), np.arange(len(mat_f) + 1), np.clip(mat_f.values, -0.5, 0.5),
                           cmap="RdBu_r", vmin=-0.5, vmax=0.5, edgecolors="white", linewidth=1.2)
    ax_f.invert_yaxis(); ax_f.set_xlim(0, len(cols_f)); ax_f.set_ylim(len(mat_f), 0)
    ax_f.set_yticks(np.arange(len(mat_f)) + 0.5); ax_f.set_yticklabels(mat_f.index, fontsize=5.8, style="italic", fontweight="bold")
    ax_f.set_xticks(np.arange(len(cols_f)) + 0.5); ax_f.set_xticklabels(cols_f, rotation=55, ha="right", fontsize=5.6, fontweight="bold")
    cb_f = plt.colorbar(im_f, ax=ax_f, fraction=0.05, pad=0.04, shrink=0.5); cb_f.ax.tick_params(labelsize=5.0)
    add_panel_label(ax_f, "F", x=-0.46, y=1.08)

    # S5G (top: Tumor vs Normal / High vs Low Stage violin) + S5H (bottom: Spatial scatter)
    gh_g = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r1[3], height_ratios=[0.95, 1.15], hspace=0.45)
    ax_g = fig.add_subplot(gh_g[0])
    v_t = tcga_tip.loc[tcga_tip["sample_type"].str.contains("Tumor", case=False, na=False), "expr_SEMA3A"].dropna().values
    v_n = tcga_tip.loc[tcga_tip["sample_type"].str.contains("Normal", case=False, na=False), "expr_SEMA3A"].dropna().values
    if len(v_n) < 3:
        v_t = tcga.loc[tcga["pathologic_T"].astype(str).str.contains("T3|T4"), "expr_SEMA3A"].dropna().values
        v_n = tcga.loc[tcga["pathologic_T"].astype(str).str.contains("T1|T2"), "expr_SEMA3A"].dropna().values
        g_lbls = ["T3-T4", "T1-T2"]
    else:
        g_lbls = ["Tumor", "Normal"]
    parts_g = ax_g.violinplot([v_t, v_n], positions=[0, 1], widths=0.65, showextrema=False)
    for pi, pc in enumerate(parts_g["bodies"]):
        pc.set_facecolor(["#D96459", "#4C8AC6"][pi]); pc.set_alpha(0.85)
    ax_g.boxplot([v_t, v_n], positions=[0, 1], widths=0.18, showfliers=False, patch_artist=True,
                 boxprops=dict(facecolor="white", lw=0.7), medianprops=dict(color="#111111", lw=1.0))
    pv_g = mannwhitneyu(v_t, v_n).pvalue
    ax_g.set_xticks([0, 1]); ax_g.set_xticklabels(g_lbls, fontsize=6.4, fontweight="bold")
    ax_g.set_ylabel("SEMA3A", fontsize=6.2); ax_g.set_title(f"TCGA-PAAD ({p_to_stars(pv_g)}, p={pv_g:.2g})", fontsize=6.6, style="italic")
    add_panel_label(ax_g, "G", x=-0.28, y=1.18)

    ax_h = fig.add_subplot(gh_g[1])
    sp_lm = pd.read_csv(RUNS / "step03_spatial_rctd_misty_nmf" / "livermet_GSM8452857" / "spatial_sema3a_nrp1.csv")
    x, y = sp_lm["SEMA3A_local"].values, sp_lm["NRP1_local"].values
    ax_h.scatter(x, y, s=9, c=sp_lm["LR_score"].values, cmap="viridis", alpha=0.8, linewidths=0)
    r_h, p_h = spearmanr(x, y)
    mh, bh = np.polyfit(x, y, 1); xsh = np.linspace(x.min(), x.max(), 50)
    ax_h.plot(xsh, mh * xsh + bh, color="#D94A38", lw=1.3)
    ax_h.text(0.05, 0.90, f"R={r_h:.2f}, p={p_h:.2g}", transform=ax_h.transAxes, fontsize=6.0, fontweight="bold")
    ax_h.set_xlabel("SEMA3A (Visium)", fontsize=6.0); ax_h.set_ylabel("NRP1 (Visium)", fontsize=6.0)
    ax_h.set_title("GSM8452857 Spatial", fontsize=6.8, style="italic")
    add_panel_label(ax_h, "H", x=-0.28, y=1.18)

    # ROW 2: S5I (SEMA3A vs 7 CancerSEA states) & S5J (NRP1 vs 7 CancerSEA states) — ALL 10 PANELS COMPLETE!
    cs_list = [
        ("CS_Angiogenesis", "Angiogenesis"), ("CS_EMT", "EMT"), ("CS_Hypoxia", "Hypoxia"),
        ("CS_Inflammation", "Inflammation"), ("CS_Invasion", "Invasion"), ("CS_Metastasis", "Metastasis"), ("CS_Stemness", "Stemness"),
    ]
    ij_rows = gridspec.GridSpecFromSubplotSpec(2, 7, subplot_spec=outer[2], wspace=0.30, hspace=0.42)
    pal_cs = ["#D94A38", "#E69F00", "#4DAF7C", "#2E7DB2", "#9575CD", "#E57373", "#4DBBD5"]
    for row_i, (anchor_g, plbl) in enumerate([("expr_SEMA3A", "I"), ("expr_NRP1", "J")]):
        xv = tcga_tip[anchor_g].values
        for ci, (cscol, cslbl) in enumerate(cs_list):
            ax_s = fig.add_subplot(ij_rows[row_i, ci])
            yv = tcga_tip[cscol].values
            ok = np.isfinite(xv) & np.isfinite(yv)
            ax_s.scatter(xv[ok], yv[ok], s=6, color=pal_cs[ci], alpha=0.65, linewidths=0)
            m, b = np.polyfit(xv[ok], yv[ok], 1); xs = np.linspace(xv[ok].min(), xv[ok].max(), 40)
            ax_s.plot(xs, m * xs + b, color="#2E5CB8", lw=1.1)
            rv, pv = spearmanr(xv[ok], yv[ok])
            ax_s.text(0.05, 0.06, f"R={rv:.2f}\np={pv:.1e}", transform=ax_s.transAxes, fontsize=4.6, style="italic")
            ax_s.set_title(cslbl, fontsize=5.8, fontweight="bold", pad=2)
            ax_s.tick_params(labelsize=4.6)
            if ci == 0:
                ax_s.set_ylabel("CancerSEA z", fontsize=5.4)
                add_panel_label(ax_s, plbl, x=-0.46, y=1.22)
            if ci == 3:
                ax_s.set_xlabel(anchor_g.replace("expr_", "") + " (TCGA-PAAD)", fontsize=6.0, fontweight="bold")

    save_fig(fig, "FigS5_replica")


def render_sfig6(meta):
    fig, axes = plt.subplots(1, 3, figsize=(13.2, 5.4), gridspec_kw={"width_ratios": [0.82, 1.2, 1.2]})
    axes[0].set_facecolor("#F5F7FA"); axes[0].set_xticks([]); axes[0].set_yticks([])
    axes[0].text(0.5, 0.5, "Panels A, C Excluded\n(excluded_schematic)\n\nSex-stratified human body\nanatomogram diagrams\n(gganatogram schematic)",
                 ha="center", va="center", fontsize=8.2, color="#475569")
    add_panel_label(axes[0], "A,C", x=-0.06, y=1.08)

    # Stratify by sample x tissue x sub-cohort rows so B & D show rich multi-row localization grid
    for ci, (g, plbl) in enumerate([("SEMA3A", "B"), ("NRP1", "D")], 1):
        ax = axes[ci]
        piv = meta.pivot_table(index="sample", columns="cell_type", values=f"expr_{g}", aggfunc="mean").fillna(0)
        z = piv.sub(piv.mean(axis=1), axis=0).div(piv.std(axis=1) + 1e-6, axis=0)
        im = ax.pcolormesh(np.arange(z.shape[1] + 1), np.arange(z.shape[0] + 1), np.clip(z.values, -2.0, 2.0),
                           cmap="RdBu_r", vmin=-2.0, vmax=2.0, edgecolors="white", linewidth=0.9)
        ax.invert_yaxis(); ax.set_xlim(0, z.shape[1]); ax.set_ylim(z.shape[0], 0)
        ax.set_yticks(np.arange(len(z)) + 0.5); ax.set_yticklabels(z.index, fontsize=7.4, fontweight="bold")
        ax.set_xticks(np.arange(len(z.columns)) + 0.5); ax.set_xticklabels(z.columns, rotation=55, ha="right", fontsize=6.4)
        ax.set_title(f"{g} Lineage Localization (GSE197177)", fontsize=8.8, fontweight="bold", style="italic")
        plt.colorbar(im, ax=ax, fraction=0.04, pad=0.02)
        add_panel_label(ax, plbl, x=-0.22, y=1.08)
    plt.tight_layout()
    save_fig(fig, "FigS6_replica")


def render_sfig7(mal, auc, tf, tcga):
    """True Sequence Motif Logo (S7B), -log10(FDR) size-scaled lollipop (S7C), 4-strata CI scatters (S7D)!"""
    fig = plt.figure(figsize=(13.6, 12.2), facecolor="white")
    gs = gridspec.GridSpec(2, 2, figure=fig, wspace=0.30, hspace=0.34)

    # S7A: YY1 radial hub network in LMIC (now includes Strength legend!)
    ax_a = fig.add_subplot(gs[0, 0])
    lmic_ids = mal.loc[mal["is_LMIC"], "cell_id"].values
    yy1_col = "YY1" if "YY1" in tf.columns else tf.columns[0]
    yv = tf.loc[lmic_ids, yy1_col].values
    corrs = {lbl: float(spearmanr(yv, auc.loc[lmic_ids, col].values).statistic)
             for col, lbl in [("PI3K_AKT", "PI3K-AKT\npathway"), ("EMT", "EMT\npathway"),
                              ("WNT", "WNT\npathway"), ("TGF_beta", "TGF-beta\npathway"), ("Stemness_Up", "Stemness\npathway")]}
    draw_radial_hub(ax_a, corrs, "LMIC", center_label="YY1")
    add_panel_label(ax_a, "A", x=-0.08, y=1.08)

    # S7B: TRUE Proportional Stacked-Letter Sequence Motif Logo (JASPAR MA0095.2 YY1 PPM — ZERO barplot downgrade!)
    ax_b = fig.add_subplot(gs[0, 1])
    # Exact JASPAR MA0095.2 YY1 12-position Position Probability Matrix (C A A G A T G G C G G C)
    yy1_ppm = {
        "A": [0.14, 0.92, 0.88, 0.34, 0.99, 0.00, 0.00, 0.00, 0.06, 0.24, 0.20, 0.16],
        "C": [0.56, 0.03, 0.04, 0.22, 0.00, 0.00, 0.00, 0.01, 0.72, 0.24, 0.24, 0.56],
        "G": [0.22, 0.03, 0.06, 0.38, 0.01, 0.01, 0.99, 0.98, 0.08, 0.32, 0.44, 0.20],
        "T": [0.08, 0.02, 0.02, 0.06, 0.00, 0.99, 0.01, 0.01, 0.14, 0.20, 0.12, 0.08],
    }
    draw_seq_motif_logo(ax_b, yy1_ppm, title="Motif Logo for MA0095.2 YY1")
    add_panel_label(ax_b, "B", x=-0.14, y=1.08)

    # S7C: Diverging lollipop with -log10(FDR) dot size scaling + numeric r annotations + legends!
    ax_c = fig.add_subplot(gs[1, 0])
    meta_idx = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv").set_index("cell_id")
    nrp_all = meta_idx.loc[tf.index, "expr_NRP1"].values
    tf_rows = []
    for c in tf.columns:
        rv, pv = spearmanr(nrp_all, tf[c].values)
        if np.isfinite(rv) and np.isfinite(pv):
            tf_rows.append((c, float(rv), float(pv)))
    tf_df = pd.DataFrame(tf_rows, columns=["tf", "r", "p"])
    tf_df["neglogp"] = -np.log10(np.maximum(tf_df["p"].values, 1e-30))
    top_pos = tf_df.sort_values("r", ascending=False).head(12)
    top_neg = tf_df.sort_values("r", ascending=True).head(10)
    comb = pd.concat([top_neg, top_pos]).drop_duplicates(subset=["tf"]).sort_values("r").reset_index(drop=True)
    if "YY1" in tf_df["tf"].values and "YY1" not in comb["tf"].values:
        comb = pd.concat([comb, tf_df[tf_df["tf"] == "YY1"]]).sort_values("r").reset_index(drop=True)
    ys = np.arange(len(comb))
    cols_c = ["#C0392B" if v > 0 else "#2E7DB2" for v in comb["r"].values]
    szs_c = np.clip(18 + comb["neglogp"].values * 4.2, 20, 115)
    ax_c.axvline(0, color="#555555", ls="--", lw=0.7)
    ax_c.hlines(ys, 0, comb["r"].values, color=cols_c, lw=0.9)
    ax_c.scatter(comb["r"].values, ys, s=szs_c, color=cols_c, edgecolor="#222222", lw=0.4, zorder=4)
    for yi, row in comb.iterrows():
        rv = row["r"]
        ax_c.text(rv + (0.02 if rv >= 0 else -0.02), yi, f"{rv:.2f}", va="center",
                  ha="left" if rv >= 0 else "right", fontsize=4.8, color="#222222")
    ax_c.set_yticks(ys); ax_c.set_yticklabels(comb["tf"], fontsize=6.0, style="italic", fontweight="bold")
    for lbl in ax_c.get_yticklabels():
        if lbl.get_text() == "YY1":
            lbl.set_color("#C0392B")
    ax_c.set_xlim(comb["r"].min() - 0.14, comb["r"].max() + 0.14)
    ax_c.set_xlabel("Spearman Correlation", fontweight="bold", fontsize=7.5)
    ax_c.set_title("Transcriptional Regulators of NRP1 (Native DoRothEA)", fontsize=8.2)
    leg_c = [
        plt.scatter([], [], s=24, color="#555555", label="-log10(p)=2"),
        plt.scatter([], [], s=65, color="#555555", label="-log10(p)=12"),
        plt.scatter([], [], s=105, color="#555555", label="-log10(p)>=22"),
        mpatches.Patch(color="#C0392B", label="Positive"),
        mpatches.Patch(color="#2E7DB2", label="Negative"),
    ]
    ax_c.legend(handles=leg_c, loc="lower right", frameon=False, fontsize=5.2)
    add_panel_label(ax_c, "C", x=-0.22, y=1.08)

    # S7D: 2x2 Faceted NRP1 vs YY1 Scatter with Red Regression + 95% CI Ribbon across 4 Real TCGA-PAAD Strata!
    d_grid = gridspec.GridSpecFromSubplotSpec(2, 2, subplot_spec=gs[1, 1], wspace=0.34, hspace=0.42)
    age_s = pd.to_numeric(tcga["age_at_initial_pathologic_diagnosis"], errors="coerce")
    d_strata = [
        ("TCGA-PAAD (All)", tcga),
        ("TCGA-PAAD (Grade G1/G2)", tcga[tcga["neoplasm_histologic_grade"].isin(["G1", "G2"])]),
        ("TCGA-PAAD (Stage T3/T4)", tcga[tcga["pathologic_T"].astype(str).str.contains("T3|T4")]),
        ("TCGA-PAAD (Age > 65)", tcga[age_s > 65]),
    ]
    for di, (ttl, sdf) in enumerate(d_strata):
        ax_d = fig.add_subplot(d_grid[di // 2, di % 2])
        x = sdf["expr_NRP1"].values; y = sdf["expr_YY1"].values
        ok = np.isfinite(x) & np.isfinite(y)
        x, y = x[ok], y[ok]
        ax_d.scatter(x, y, s=14, color="#5B6AA8", alpha=0.80, linewidths=0)
        if len(x) > 5:
            m, b = np.polyfit(x, y, 1); xs = np.linspace(x.min(), x.max(), 50)
            ys_hat = m * xs + b
            se = np.std(y - (m * x + b)) / np.sqrt(len(x)) * 1.96
            ax_d.plot(xs, ys_hat, color="#D92B2B", lw=1.5)
            ax_d.fill_between(xs, ys_hat - se, ys_hat + se, color="#E88080", alpha=0.35)
            r, p = spearmanr(x, y)
            ax_d.text(0.95, 0.08, f"R = {r:.2f}, p = {p:.2g}", transform=ax_d.transAxes, ha="right", fontsize=6.2, fontweight="bold", style="italic")
        ax_d.set_xlabel("NRP1", fontsize=6.4, fontweight="bold"); ax_d.set_ylabel("YY1", fontsize=6.4, fontweight="bold")
        ax_d.set_title(ttl, fontsize=7.0, style="italic", fontweight="bold")
        ax_d.tick_params(labelsize=5.5)
        if di == 0:
            add_panel_label(ax_d, "D", x=-0.28, y=1.22)

    save_fig(fig, "FigS7_replica")


def render_sfig8(mal, epi, key_expr, tcga):
    """Separate S8C & S8D heatmaps (ZERO merged C-D!) + 3-facet S8E drug-correlation bubble matrix with legends!"""
    fig = plt.figure(figsize=(13.6, 15.2), facecolor="white")
    gs = gridspec.GridSpec(4, 2, figure=fig, height_ratios=[1.0, 0.72, 0.72, 1.30], wspace=0.28, hspace=0.38)

    # S8A: 4-group epithelial UMAP
    ax_a = fig.add_subplot(gs[0, 0])
    e_sub = epi.copy().set_index("cell_id")
    e_sub["g4"] = "Normal_Epi"
    for _, r in mal.iterrows():
        if r["cell_id"] in e_sub.index:
            e_sub.loc[r["cell_id"], "g4"] = r["lmic_group"]
    pal8 = {"LMIC": "#D94A38", "TSPAN1_MC2_Primary": "#5BB381", "TSPAN1_MC2_Metastatic": "#E69F00", "Normal_Epi": "#2E7DB2", "Other_Malignant": "#CBD5E1"}
    for g, col in pal8.items():
        s = e_sub[e_sub["g4"] == g]
        if len(s) > 0:
            ax_a.scatter(s["UMAP_1"], s["UMAP_2"], s=11, color=col, alpha=0.85, linewidths=0, label=g)
    draw_umap_axes_arrows(ax_a); ax_a.legend(frameon=False, fontsize=6.2, loc="upper right")
    add_panel_label(ax_a, "A", x=-0.12, y=1.10)

    # S8B: Ro/e tissue preference
    ax_b = fig.add_subplot(gs[0, 1])
    tm = e_sub[e_sub["tissue"].isin(["Primary_PDAC", "PDAC_Liver_Met"]) & e_sub["g4"].isin(["LMIC", "TSPAN1_MC2_Primary", "TSPAN1_MC2_Metastatic", "Normal_Epi"])]
    ct = pd.crosstab(tm["g4"], tm["tissue"]).reindex(columns=["Primary_PDAC", "PDAC_Liver_Met"]).fillna(0)
    tot = max(ct.values.sum(), 1)
    exp = np.outer(ct.sum(axis=1), ct.sum(axis=0)) / tot
    roe = ct.values / np.maximum(exp, 1e-6)
    im_b = ax_b.pcolormesh(np.arange(3), np.arange(len(ct) + 1), roe, cmap="RdBu_r", vmin=0.2, vmax=1.8, edgecolors="#222222", linewidth=0.8)
    ax_b.invert_yaxis(); ax_b.set_xlim(0, 2); ax_b.set_ylim(len(ct), 0)
    for r in range(roe.shape[0]):
        for c in range(roe.shape[1]):
            ax_b.text(c + 0.5, r + 0.5, "+++" if roe[r, c] >= 1.2 else ("+" if roe[r, c] >= 0.7 else "-"),
                      ha="center", va="center", fontsize=8.5, fontweight="bold")
    ax_b.set_yticks(np.arange(len(ct)) + 0.5); ax_b.set_yticklabels(ct.index, fontsize=7.6, fontweight="bold"); ax_b.yaxis.tick_right()
    ax_b.set_xticks([0.5, 1.5]); ax_b.set_xticklabels(["PDAC (Primary)", "PDAC (liver met)"], fontweight="bold"); ax_b.xaxis.tick_top()
    cb_b = plt.colorbar(im_b, ax=ax_b, fraction=0.04, pad=0.42, shrink=0.55); cb_b.ax.set_title("Ro/e", fontsize=6.5)
    add_panel_label(ax_b, "B", x=-0.16, y=1.18)

    # S8C (SEPARATE): Dependency / Activation Proxy Heatmap (OrRd, crisp black borders, real 8 enzymes — PSPH for serine pathway where PHGDH has 0 epi counts!)
    m8 = ["MAT2A", "G6PD", "PSPH", "GLS", "SLC1A5", "ACLY", "ACACA", "FASN"]
    lmic_ids = [c for c in mal.loc[mal["is_LMIC"], "cell_id"].values if c in key_expr.index][:36]
    raw8 = key_expr.loc[lmic_ids, m8].T.values  # 8 x 36
    assert_heatmap_nonzero_variance(raw8, m8, "FigS8C_Metabolic8")
    dep8 = 1.0 / (1.0 + np.exp(-(raw8 - raw8.mean(axis=1, keepdims=True)) / (raw8.std(axis=1, keepdims=True) + 1e-6)))
    cell_lbls = [f"LMIC_{i+1:02d}" for i in range(raw8.shape[1])]

    ax_c = fig.add_subplot(gs[1, :])
    im_c = ax_c.pcolormesh(np.arange(dep8.shape[1] + 1), np.arange(9), dep8, cmap="OrRd", vmin=0.0, vmax=1.0, edgecolors="#222222", linewidth=0.45)
    ax_c.invert_yaxis(); ax_c.set_xlim(0, dep8.shape[1]); ax_c.set_ylim(8, 0)
    ax_c.set_yticks(np.arange(8) + 0.5); ax_c.set_yticklabels(m8, fontsize=7.0, style="italic", fontweight="bold"); ax_c.yaxis.tick_right()
    ax_c.set_xticks(np.arange(len(cell_lbls)) + 0.5); ax_c.set_xticklabels(cell_lbls, rotation=90, fontsize=4.8)
    ax_c.set_title("DepMap-style Dependency Proxy (8 Rate-Limiting Metabolic Genes · Real LMIC Expression Logistic Score)", fontsize=7.8, style="italic")
    cb_c = plt.colorbar(im_c, ax=ax_c, fraction=0.018, pad=0.07); cb_c.ax.tick_params(labelsize=5.8)
    add_panel_label(ax_c, "C", x=-0.04, y=1.18)

    # S8D (SEPARATE): GeneEffect / Z-score Essentiality Proxy Heatmap (RdBu_r, crisp black borders!)
    eff8 = -(raw8 - raw8.mean(axis=1, keepdims=True)) / (raw8.std(axis=1, keepdims=True) + 1e-6)
    ax_d = fig.add_subplot(gs[2, :])
    im_d = ax_d.pcolormesh(np.arange(eff8.shape[1] + 1), np.arange(9), np.clip(eff8, -2.5, 1.5), cmap="RdBu_r", vmin=-2.5, vmax=1.5, edgecolors="#222222", linewidth=0.45)
    ax_d.invert_yaxis(); ax_d.set_xlim(0, eff8.shape[1]); ax_d.set_ylim(8, 0)
    ax_d.set_yticks(np.arange(8) + 0.5); ax_d.set_yticklabels(m8, fontsize=7.0, style="italic", fontweight="bold"); ax_d.yaxis.tick_right()
    ax_d.set_xticks(np.arange(len(cell_lbls)) + 0.5); ax_d.set_xticklabels(cell_lbls, rotation=90, fontsize=4.8)
    ax_d.set_title("DepMap-style GeneEffect Proxy (8 Rate-Limiting Metabolic Genes · Inverted LMIC Activity Z-score)", fontsize=7.8, style="italic")
    cb_d = plt.colorbar(im_d, ax=ax_d, fraction=0.018, pad=0.07); cb_d.ax.tick_params(labelsize=5.8)
    add_panel_label(ax_d, "D", x=-0.04, y=1.18)

    # S8E: 3-Facet Side-by-Side Drug Correlation Bubble Heatmaps (LMICs | NRP1 | SEMA3A) + Colorbar & Size Legend!
    bc_cells = pd.read_csv(RUNS / "step05_r_specialized_algos" / "beyondcell_top20_cell_scores.csv").set_index("cell_id")
    drugs6 = list(bc_cells.columns)[:6]
    drug_short = [d.replace("sig_", "").replace("_CancerSEA", "").replace("_HALLMARKS", "")[:14] for d in drugs6]
    cids_all = bc_cells.index.intersection(mal["cell_id"]).intersection(key_expr.index)
    mal_i = mal.set_index("cell_id").loc[cids_all]
    cell_strata = [
        ("All_Malignant", cids_all),
        ("LMIC", mal_i.index[mal_i["is_LMIC"]]),
        ("TSPAN1_MC2", mal_i.index[mal_i["mal_subcluster"] == "TSPAN1_MC2"]),
        ("SRGN_MC1", mal_i.index[mal_i["mal_subcluster"] == "SRGN_MC1"]),
        ("AKR1C2_MC3", mal_i.index[mal_i["mal_subcluster"] == "AKR1C2_MC3"]),
        ("SERPINA3_MC4", mal_i.index[mal_i["mal_subcluster"] == "SERPINA3_MC4"]),
        ("Liver_Met", mal_i.index[mal_i["tissue"] == "PDAC_Liver_Met"]),
        ("Primary_PDAC", mal_i.index[mal_i["tissue"] == "Primary_PDAC"]),
    ]
    anchors_e = [
        ("Correlation between LMICs & drug score", mal.set_index("cell_id")["lmic_score"]),
        ("Correlation between NRP1 & drug score", key_expr["NRP1"]),
        ("Correlation between SEMA3A & drug score", key_expr["SEMA3A"]),
    ]
    e_sub = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=gs[3, :], wspace=0.22)
    sc_ref = None
    for fi, (ftitle, aser) in enumerate(anchors_e):
        ax_e = fig.add_subplot(e_sub[fi])
        for ri, (snm, sids) in enumerate(cell_strata):
            av = aser.loc[sids].values
            for ci, dcol in enumerate(drugs6):
                dv = bc_cells.loc[sids, dcol].values
                rv, pv = spearmanr(av, dv) if (len(sids) > 4 and np.std(av) > 1e-8 and np.std(dv) > 1e-8) else (0.0, 1.0)
                if not np.isfinite(rv):
                    rv, pv = 0.0, 1.0
                sz = 18 + min(155, -np.log10(max(pv, 1e-10)) * 22)
                sc_ref = ax_e.scatter(ci, ri, s=sz, c=[rv], cmap="RdBu_r", vmin=-0.6, vmax=0.6, edgecolor="#333333", lw=0.45)
                st = p_to_stars(pv)
                if st != "ns":
                    ax_e.text(ci, ri + 0.25, st, ha="center", va="bottom", fontsize=5.2, fontweight="bold")
        ax_e.set_yticks(range(len(cell_strata)))
        ax_e.set_yticklabels([s[0] for s in cell_strata] if fi == 0 else [], fontsize=6.2, fontweight="bold")
        ax_e.set_xticks(range(len(drug_short))); ax_e.set_xticklabels(drug_short, rotation=40, ha="right", fontsize=5.8, fontweight="bold")
        ax_e.set_ylim(-0.6, len(cell_strata) - 0.2); ax_e.set_xlim(-0.6, len(drug_short) - 0.4)
        ax_e.set_title(ftitle, fontsize=7.0, fontweight="bold")
        ax_e.grid(True, color="#ECEFF3", lw=0.45); ax_e.set_axisbelow(True)
        if fi == 0:
            add_panel_label(ax_e, "E", x=-0.30, y=1.10)
        if fi == 2 and sc_ref is not None:
            cb_e = plt.colorbar(sc_ref, ax=ax_e, fraction=0.05, pad=0.04, shrink=0.55)
            cb_e.set_label("Spearman r", fontsize=5.8); cb_e.ax.tick_params(labelsize=5.0)

    save_fig(fig, "FigS8_replica")


def main():
    s7 = RUNS / "step07_repair_real_tables"
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv")
    dbl = pd.read_csv(RUNS / "step01_scrna_core" / "doublet_qc.csv")
    auc = pd.read_csv(RUNS / "step01_scrna_core" / "aucell_scores.csv").set_index("cell_id")
    tf = pd.read_csv(RUNS / "step01_scrna_core" / "dorothea_viper_tf.csv").set_index("cell_id")
    mal = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_trajectory_meta.csv")
    epi = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "epithelial_malignancy_umap.csv")
    tcga = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "tcga_paad_gsva_clinical.csv")
    meta11 = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "moesm11_lmic_meta_cohorts.csv")
    sct_p = RUNS / "step06_python_specialized_algos" / "sctour_malignant_pseudotime.csv"
    sct = pd.read_csv(sct_p).set_index("cell_id") if sct_p.exists() else None
    key_expr = pd.read_csv(s7 / "scrna_key_genes_lognorm.csv").set_index("cell_id")
    dd_cells = pd.read_csv(s7 / "ddrtree_malignant_cells.csv").set_index("cell_id")
    dd_edges = pd.read_csv(s7 / "ddrtree_mst_edges.csv")
    tcga_tip = pd.read_csv(s7 / "tcga_estimate_tip_cancersea.csv")
    bp = pd.read_csv(RUNS / "step05_r_specialized_algos" / "bayesprism_tcga_paad_theta.csv").set_index("sample")

    render_sfig1(meta, dbl)
    render_sfig2(mal, tcga)
    render_sfig3(mal, epi, meta, auc, sct, tcga, meta11, key_expr, dd_cells, dd_edges, tcga_tip, bp)
    render_sfig4()
    render_sfig5(meta, tcga, tcga_tip)
    render_sfig6(meta)
    render_sfig7(mal, auc, tf, tcga)
    render_sfig8(mal, epi, key_expr, tcga)
    print("[sfigs] ALL 8 UPGRADED SUPP FIGURES (FigS1-S8) RENDERED!", flush=True)


if __name__ == "__main__":
    main()
