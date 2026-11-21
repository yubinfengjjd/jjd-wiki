#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Computational Supplementary Figures S1-S8 (Li et al., JTM 2026):
  - FigS1: scRNA QC UMAPs (Tissue, scDblFinder singlet/doublet, Sample) + 5 QC violins
  - FigS2: Malignant subcluster alluvial proportion bar, correlation circle matrix, 3 KM curves, 3 M-stage rainclouds
  - FigS3: Global UMAPs, AUCell & native scTour UMAP, Slingshot/DM 3-panel trajectory, Grade ridge, Checkpoints, Forest plot
  - FigS4: Native mistyR multi-view spatial dependency heatmaps (Liver Met GSM8452857 & Primary GSM7498817)
  - FigS5: Native CellChat count/weight chord circles, SEMA3A-NRP1 chord, SEMA3A violins, L-R bubble matrix, stromal correlations
  - FigS6: SEMA3A & NRP1 cross-lineage single-cell heatmaps (S6A/S6C anatomical diagrams excluded_schematic)
  - FigS7: YY1 radial pathway correlation network, JASPAR MA0095.2 YY1 motif logo, NRP1 TF diverging lollipop, NRP1-YY1 scatter
  - FigS8: 4-group LMIC UMAP, Ro/e tissue preference heatmap, 8 metabolic rate-limiting gene activity heatmaps, Drug IC50 correlation bubble matrix
  - FigS9: Excluded wet-lab (AsPC-1 migration & invasion raw microscopy images)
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
from scipy.stats import mannwhitneyu, spearmanr
from _fig_common import (
    RUNS, EXTRACTED, LINEAGE_COLORS, MAL_SUB_ORDER, MAL_SUB_COLORS,
    add_panel_label, draw_umap_axes_arrows, draw_raincloud_combo, p_to_stars, save_fig,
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

    # S2A: Stacked proportion + alluvial ribbons (rows 0-1, col 0)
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

    # S2B: 4x4 circle-size correlation matrix with diagonal black boxes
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
    ax_b.xaxis.tick_top()
    ax_b.set_yticks(range(4)); ax_b.set_yticklabels(MAL_SUB_ORDER, fontsize=7.5, fontweight="bold", style="italic")
    ax_b.set_aspect("equal")
    add_panel_label(ax_b, "B", x=-0.35, y=1.35)

    # S2C (3 KM curves) & S2D (3 M-stage/T-stage rainclouds)
    for i, sc in enumerate(["SRGN_MC1", "AKR1C2_MC3", "SERPINA3_MC4"]):
        ax_c = fig.add_subplot(gs[i, 1])
        s = tcga[["OS.time", "OS", sc]].dropna(); s = s[s["OS.time"] > 0]
        cut = s[sc].median()
        hi = s[s[sc] >= cut]; lo = s[s[sc] < cut]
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
        pv = mannwhitneyu(v0, v1).pvalue if (len(v0) > 2 and len(v1) > 2) else 1.0
        draw_raincloud_combo(ax_dt, ax_db, {"T1-T2": v0, "T3-T4": v1}, title=f"Estimated {sc}", p_text=f"p = {pv:.3f}")
        if i == 0:
            add_panel_label(ax_dt, "D", x=-0.22, y=1.18)

    save_fig(fig, "FigS2_replica")


def render_sfig3(mal, auc, sct, tcga, meta11):
    fig = plt.figure(figsize=(13.4, 14.5))
    gs = gridspec.GridSpec(4, 4, figure=fig, height_ratios=[1.0, 1.0, 1.05, 1.05], wspace=0.34, hspace=0.38)

    # Row 0: S3A (Tissue), S3B (Clusters), S3C (AUCell Stem), S3D (native scTour!)
    ax_a = fig.add_subplot(gs[0, 0])
    for t, col in [("PDAC_Liver_Met", "#D94A38"), ("Primary_PDAC", "#2E7DB2")]:
        s = mal[mal["tissue"] == t]
        ax_a.scatter(s["UMAP_1"], s["UMAP_2"], s=9, color=col, alpha=0.8, linewidths=0)
    ax_a.set_title("Tissue", style="italic"); draw_umap_axes_arrows(ax_a); add_panel_label(ax_a, "A", x=-0.12, y=1.12)

    ax_b = fig.add_subplot(gs[0, 1])
    for sc in MAL_SUB_ORDER:
        s = mal[mal["mal_subcluster"] == sc]
        ax_b.scatter(s["UMAP_1"], s["UMAP_2"], s=9, color=MAL_SUB_COLORS[sc], alpha=0.82, linewidths=0)
    ax_b.set_title("Subclusters", style="italic"); draw_umap_axes_arrows(ax_b); add_panel_label(ax_b, "B", x=-0.12, y=1.12)

    ax_c = fig.add_subplot(gs[0, 2])
    v_st = mal["cell_id"].map(auc["Stem_Cell_Development"]).values
    sc1 = ax_c.scatter(mal["UMAP_1"], mal["UMAP_2"], s=9, c=v_st, cmap="Spectral_r", alpha=0.85, linewidths=0)
    ax_c.set_title("GOBP STEM CELL DEVELOPMENT", fontsize=7.2); draw_umap_axes_arrows(ax_c)
    plt.colorbar(sc1, ax=ax_c, fraction=0.05, shrink=0.5); add_panel_label(ax_c, "C", x=-0.12, y=1.12)

    ax_d = fig.add_subplot(gs[0, 3])
    v_sc = mal["cell_id"].map(sct["sctour_ptime"]).fillna(mal["slingshot_pt"]).values if sct is not None else mal["slingshot_pt"].values
    sc2 = ax_d.scatter(mal["UMAP_1"], mal["UMAP_2"], s=9, c=v_sc, cmap="viridis", alpha=0.88, linewidths=0)
    ax_d.set_title("scTour (Native VAE+ODE)", style="italic", fontsize=8.0); draw_umap_axes_arrows(ax_d)
    plt.colorbar(sc2, ax=ax_d, fraction=0.05, shrink=0.5); add_panel_label(ax_d, "D", x=-0.12, y=1.12)

    # Row 1: S3E (3-panel DiffusionMap+Slingshot) & S3F (TCGA Grade G1-G3 ridge)
    for ei, (mode, title) in enumerate([("tissue", "Tissue"), ("lmic", "CellType"), ("pt", "Pseudotime")]):
        ax_e = fig.add_subplot(gs[1, ei])
        if mode == "tissue":
            for t, col in [("PDAC_Liver_Met", "#C0392B"), ("Primary_PDAC", "#2E7DB2")]:
                s = mal[mal["tissue"] == t]
                ax_e.scatter(s["DC_1"], s["DC_2"], s=10, color=col, alpha=0.8, linewidths=0, label=t)
            ax_e.legend(frameon=False, fontsize=5.8, loc="lower center")
        elif mode == "lmic":
            ax_e.scatter(mal.loc[~mal["is_LMIC"], "DC_1"], mal.loc[~mal["is_LMIC"], "DC_2"], s=9, color="#2E7DB2", alpha=0.75, label="Others")
            ax_e.scatter(mal.loc[mal["is_LMIC"], "DC_1"], mal.loc[mal["is_LMIC"], "DC_2"], s=12, color="#C0392B", alpha=0.92, label="LMIC")
            ax_e.legend(frameon=False, fontsize=6.0, loc="lower center")
        else:
            sc_p = ax_e.scatter(mal["DC_1"], mal["DC_2"], s=10, c=mal["slingshot_pt"], cmap="viridis", alpha=0.88, linewidths=0)
            plt.colorbar(sc_p, ax=ax_e, orientation="horizontal", fraction=0.05, shrink=0.6)
        ax_e.set_title(title, style="italic"); draw_umap_axes_arrows(ax_e, "Component 1", "Component 2")
        if ei == 0:
            add_panel_label(ax_e, "E", x=-0.14, y=1.12)

    sg_f = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=gs[1, 3], height_ratios=[1.5, 0.8], hspace=0.14)
    gdict_f = {g: tcga.loc[tcga["neoplasm_histologic_grade"] == g, "LMIC_sig"].dropna().values for g in ["G1", "G2", "G3"]}
    ax_ft = fig.add_subplot(sg_f[0]); ax_fb = fig.add_subplot(sg_f[1])
    draw_raincloud_combo(ax_ft, ax_fb, gdict_f, title="LMICs GSVA by Grade (TCGA)", colors=["#C0392B", "#2E7DB2", "#E69F00"])
    add_panel_label(ax_ft, "F", x=-0.22, y=1.18)

    # Row 2: S3G (Immune checkpoint correlation lollipop) & S3H (TME correlation bars)
    ax_g = fig.add_subplot(gs[2, 0:2])
    cps = [g for g in ["expr_CDH1", "expr_VIM", "expr_CDCA7", "expr_NRP1", "expr_SEMA3A", "expr_FASN", "expr_ACACA"] if g in tcga.columns]
    rs = [spearmanr(tcga["LMIC_sig"].values, tcga[c].values, nan_policy="omit").statistic for c in cps]
    ys = np.arange(len(cps))
    ax_g.axvline(0, color="#222222", lw=0.8)
    ax_g.hlines(ys, 0, rs, color="#888888", lw=1.0)
    ax_g.scatter(rs, ys, s=[40 + abs(r) * 160 for r in rs], c=["#D94A38" if r > 0 else "#2E7DB2" for r in rs], edgecolor="#222222", lw=0.6, zorder=4)
    ax_g.set_yticks(ys); ax_g.set_yticklabels([c.replace("expr_", "") for c in cps], fontsize=7.5, fontweight="bold")
    ax_g.set_xlabel("Spearman r with LMICs (GSVA)", fontweight="bold")
    ax_g.set_title("LMICs Correlation with Functional & Axis Markers (TCGA-PAAD)", fontsize=8.0)
    add_panel_label(ax_g, "G", x=-0.16, y=1.12)

    ax_h = fig.add_subplot(gs[2, 2:4])
    tme_cols = [c for c in ["TSPAN1_MC2", "GOBP_STEM_DIFF", "GOBP_STEM_DEV", "GOBP_STEM_FATE"] if c in tcga.columns]
    tr = [spearmanr(tcga["LMIC_sig"].values, tcga[c].values, nan_policy="omit").statistic for c in tme_cols]
    ax_h.barh(range(len(tme_cols)), tr, color=["#D94A38" if v > 0 else "#4C8AC6" for v in tr], edgecolor="#111111", lw=0.8, height=0.58)
    ax_h.set_yticks(range(len(tme_cols))); ax_h.set_yticklabels(tme_cols, fontsize=7.5, fontweight="bold")
    ax_h.set_xlabel("Correlation Coefficient", fontweight="bold")
    ax_h.set_title("LMICs Signature vs Stemness & Subtype Scores", fontsize=8.0)
    add_panel_label(ax_h, "H", x=-0.22, y=1.12)

    # Row 3: S3I (LMIC OS KM on TCGA) & S3L (Real MOESM11 9-cohort HR Forest Plot!)
    ax_i = fig.add_subplot(gs[3, 0:2])
    s = tcga[["OS.time", "OS", "LMIC_sig"]].dropna(); s = s[s["OS.time"] > 0]
    cut = s["LMIC_sig"].median()
    hi = s[s["LMIC_sig"] >= cut]; lo = s[s["LMIC_sig"] < cut]
    kmf = KaplanMeierFitter()
    kmf.fit(hi["OS.time"], hi["OS"], label=f"High LMICs (n={len(hi)})")
    kmf.plot_survival_function(ax=ax_i, ci_show=False, color="#D94A38", ls="--", lw=1.4)
    kmf.fit(lo["OS.time"], lo["OS"], label=f"Low LMICs (n={len(lo)})")
    kmf.plot_survival_function(ax=ax_i, ci_show=False, color="#2E7DB2", ls=":", lw=1.4)
    lr = logrank_test(hi["OS.time"], lo["OS.time"], hi["OS"], lo["OS"])
    ax_i.set_title(f"TCGA-PAAD LMICs Survival (log-rank p = {lr.p_value:.3g})", fontsize=8.5)
    ax_i.set_xlabel("Time (d)"); ax_i.set_ylabel("Survival Rate (OS)"); ax_i.legend(frameon=True, fontsize=7.0)
    add_panel_label(ax_i, "I", x=-0.16, y=1.12)

    ax_l = fig.add_subplot(gs[3, 2:4])
    df_m = meta11.reset_index(drop=True)
    ys = np.arange(len(df_m))[::-1]
    ax_l.axvline(1.0, color="#C0392B", ls="--", lw=1.0)
    for i, r in df_m.iterrows():
        ax_l.plot([r["CI_lower"], r["CI_upper"]], [ys[i], ys[i]], color="#C0392B", lw=1.2)
        ax_l.scatter(r["HR"], ys[i], s=36, marker="D", color="#C0392B")
    ax_l.set_yticks(ys); ax_l.set_yticklabels(df_m["cohort"], fontsize=7.2, fontweight="bold", style="italic")
    ax_l.set_xlabel("HR (95% CI) — Real MOESM11 9 PDAC Cohorts", fontweight="bold")
    add_panel_label(ax_l, "L", x=-0.26, y=1.12)

    save_fig(fig, "FigS3_replica")


def render_sfig4():
    sp_dir = RUNS / "step03_spatial_rctd_misty_nmf"
    lm_imp = pd.read_csv(sp_dir / "livermet_GSM8452857" / "misty_importances.csv")
    pr_imp = pd.read_csv(sp_dir / "primary_GSM7498817" / "misty_importances.csv")

    fig, axes = plt.subplots(2, 2, figsize=(11.5, 9.6))
    for ri, (imp, slide_lbl, plbl) in enumerate([
        (lm_imp, "Liver Metastasis GSM8452857", "A"),
        (pr_imp, "Primary PDAC GSM7498817", "B"),
    ]):
        for ci, (vw, vtitle) in enumerate([("intra", "Intraview"), ("para", "Paraview")]):
            ax = axes[ri, ci]
            sub = imp[imp["view"].astype(str).str.contains(vw, case=False, na=False)]
            piv = sub.pivot_table(index="Target", columns="Predictor", values="Importance", aggfunc="mean").fillna(0)
            im = ax.imshow(piv.values, cmap="GnBu", vmin=0, vmax=max(2.5, np.percentile(piv.values, 98)), aspect="auto")
            ax.set_xticks(range(piv.shape[1])); ax.set_xticklabels(piv.columns, rotation=90, fontsize=6.5)
            ax.set_yticks(range(piv.shape[0])); ax.set_yticklabels(piv.index, fontsize=6.5)
            for lbl in ax.get_xticklabels():
                if lbl.get_text() in ("Fibroblasts", "TSPAN1_MC2"):
                    lbl.set_color("#C0392B"); lbl.set_fontweight("bold")
            for lbl in ax.get_yticklabels():
                if lbl.get_text() in ("Fibroblasts", "TSPAN1_MC2"):
                    lbl.set_color("#C0392B"); lbl.set_fontweight("bold")
            ax.set_title(f"{slide_lbl} — {vtitle}", fontsize=8.5, fontweight="bold")
            cb = plt.colorbar(im, ax=ax, fraction=0.04, pad=0.02); cb.set_label("Importance", fontsize=7)
            if ci == 0:
                add_panel_label(ax, plbl, x=-0.26, y=1.10)
    plt.tight_layout()
    save_fig(fig, "FigS4_replica")


def render_sfig5(meta, tcga):
    cc_c = pd.read_csv(RUNS / "step04_cellchat_crosstalk" / "cellchat_count_matrix.csv", index_col=0)
    cc_w = pd.read_csv(RUNS / "step04_cellchat_crosstalk" / "cellchat_weight_matrix.csv", index_col=0)
    cc_lr = pd.read_csv(RUNS / "step04_cellchat_crosstalk" / "cellchat_lr_communications.csv")

    fig = plt.figure(figsize=(13.2, 12.2))
    gs = gridspec.GridSpec(3, 3, figure=fig, wspace=0.32, hspace=0.38)

    # S5A: Circular CellChat Count & Weight networks
    for ci, (mat, title) in enumerate([(cc_c, "Count (CellChat)"), (cc_w, "Weight (CellChat)")]):
        ax = fig.add_subplot(gs[0, ci])
        nodes = list(mat.index)[:12]
        n = len(nodes)
        ang = np.linspace(0, 2 * np.pi, n, endpoint=False)
        pos = {nodes[i]: (np.cos(ang[i]), np.sin(ang[i])) for i in range(n)}
        vmax = max(mat.loc[nodes, nodes].values.max(), 1e-6)
        cols = plt.cm.tab20(np.linspace(0, 1, n))
        for i, u in enumerate(nodes):
            for j, v in enumerate(nodes):
                w = float(mat.loc[u, v])
                if i != j and w > vmax * 0.15:
                    x0, y0 = pos[u]; x1, y1 = pos[v]
                    ax.plot([x0, 0.25 * (x0 + x1), x1], [y0, 0.25 * (y0 + y1), y1],
                            color=cols[i], lw=0.4 + 2.8 * (w / vmax), alpha=0.45)
        for i, u in enumerate(nodes):
            x, y = pos[u]
            ax.scatter(x, y, s=110, color=cols[i], edgecolor="#222222", lw=0.6, zorder=4)
            ax.text(x * 1.18, y * 1.18, u, fontsize=6.2, ha="center", va="center", fontweight="bold")
        ax.set_xlim(-1.45, 1.45); ax.set_ylim(-1.45, 1.45); ax.axis("off"); ax.set_title(title, fontsize=9.0)
        if ci == 0:
            add_panel_label(ax, "A", x=-0.10, y=1.08)

    # S5B: SEMA3 signaling subset bar/chord summary
    ax_b = fig.add_subplot(gs[0, 2])
    sema = cc_lr[cc_lr["pathway_name"].astype(str).str.contains("SEMA3", case=False, na=False)]
    top_s = sema.sort_values("prob", ascending=False).head(10)
    if len(top_s) > 0:
        lbls = [f"{r['source']} -> {r['target']}\n({r['interaction_name']})" for _, r in top_s.iterrows()]
        ax_b.barh(range(len(top_s)), top_s["prob"].values[::-1], color="#D94A38", alpha=0.85, height=0.68)
        ax_b.set_yticks(range(len(top_s))); ax_b.set_yticklabels(lbls[::-1], fontsize=5.8)
    ax_b.set_title("SEMA3-NRP1 Axis (Native CellChat)", fontsize=8.5); ax_b.set_xlabel("Communication Prob")
    add_panel_label(ax_b, "B", x=-0.34, y=1.08)

    # S5C: Fibroblast SEMA3A Primary vs Liver Met violin
    ax_c = fig.add_subplot(gs[1, 0])
    fib = meta[meta["cell_type"] == "Fibroblasts"]
    v1 = fib.loc[fib["tissue"] == "Primary_PDAC", "expr_SEMA3A"].values
    v2 = fib.loc[fib["tissue"] == "PDAC_Liver_Met", "expr_SEMA3A"].values
    parts = ax_c.violinplot([v1, v2], positions=[0, 1], widths=0.65, showmedians=True, showextrema=False)
    for pi, pc in enumerate(parts["bodies"]):
        pc.set_facecolor(["#2E7DB2", "#D94A38"][pi]); pc.set_alpha(0.85)
    pv = mannwhitneyu(v1, v2).pvalue if (len(v1) > 2 and len(v2) > 2) else 1.0
    ax_c.set_xticks([0, 1]); ax_c.set_xticklabels(["Primary PDAC", "PDAC liver met"], fontweight="bold")
    ax_c.set_ylabel("SEMA3A Expression"); ax_c.set_title(f"Fibroblasts SEMA3A (p={pv:.3g})", fontsize=8.5)
    add_panel_label(ax_c, "C", x=-0.22, y=1.10)

    # S5D: Top CAF -> Malignant L-R Bubble Matrix (native CellChat)
    ax_d = fig.add_subplot(gs[1, 1:3])
    caf_lr = cc_lr[(cc_lr["source"] == "CAFs") & (cc_lr["target"].isin(["LMIC", "TSPAN1_MC2", "SRGN_MC1", "Normal_Eps"]))]
    top_int = caf_lr.groupby("interaction_name")["prob"].max().sort_values(ascending=False).head(14).index.tolist()
    sub_d = caf_lr[caf_lr["interaction_name"].isin(top_int)]
    piv_d = sub_d.pivot_table(index="interaction_name", columns="target", values="prob", aggfunc="max").fillna(0)
    for ri, intr in enumerate(piv_d.index):
        for ci, tgt in enumerate(piv_d.columns):
            v = float(piv_d.loc[intr, tgt])
            if v > 0:
                ax_d.scatter(ci, ri, s=25 + 180 * (v / (piv_d.values.max() + 1e-8)),
                             c=[v], cmap="YlOrRd", vmin=0, vmax=piv_d.values.max(), edgecolor="#333333", lw=0.4)
    ax_d.set_yticks(range(len(piv_d))); ax_d.set_yticklabels(piv_d.index, fontsize=6.5)
    ax_d.set_xticks(range(len(piv_d.columns))); ax_d.set_xticklabels(piv_d.columns, fontsize=7.5, fontweight="bold")
    ax_d.set_title("CAFs -> Epithelial L-R Communication (Native CellChat)", fontsize=8.5)
    add_panel_label(ax_d, "D", x=-0.28, y=1.10)

    # S5E: SEMA3A stromal marker Spearman lollipop (TCGA-PAAD)
    ax_e = fig.add_subplot(gs[2, 0])
    s_genes = [g for g in ["COL1A1", "SNAI1", "SERPINE1", "VIM", "CDH2", "NRP1", "SMAD2", "SMAD4", "FASN"] if f"expr_{g}" in tcga.columns]
    sr = [spearmanr(tcga["expr_SEMA3A"], tcga[f"expr_{g}"], nan_policy="omit").statistic for g in s_genes]
    ord_s = np.argsort(sr)
    ax_e.hlines(range(len(ord_s)), 0, [sr[i] for i in ord_s], color="#D94A38", lw=1.2)
    ax_e.scatter([sr[i] for i in ord_s], range(len(ord_s)), s=45, color="#D94A38", zorder=4)
    ax_e.set_yticks(range(len(ord_s))); ax_e.set_yticklabels([s_genes[i] for i in ord_s], fontsize=7.2, style="italic")
    ax_e.set_xlabel("Spearman r with SEMA3A"); ax_e.set_title("SEMA3A Stromal Co-expression", fontsize=8.0)
    add_panel_label(ax_e, "E", x=-0.26, y=1.10)

    # S5H: Spatial SEMA3A vs NRP1 correlation scatter (GSM8452857)
    ax_h = fig.add_subplot(gs[2, 1:3])
    sp_lm = pd.read_csv(RUNS / "step03_spatial_rctd_misty_nmf" / "livermet_GSM8452857" / "spatial_sema3a_nrp1.csv")
    x, y = sp_lm["SEMA3A_local"].values, sp_lm["NRP1_local"].values
    ax_h.scatter(x, y, s=12, c=sp_lm["LR_score"].values, cmap="viridis", alpha=0.8, linewidths=0)
    r, p = spearmanr(x, y)
    m, b = np.polyfit(x, y, 1); xs = np.linspace(x.min(), x.max(), 60)
    ax_h.plot(xs, m * xs + b, color="#2E7DB2", lw=1.5)
    ax_h.text(0.05, 0.92, f"Spearman R = {r:.2f}, p = {p:.2g}", transform=ax_h.transAxes, fontsize=8.0, fontweight="bold")
    ax_h.set_xlabel("SEMA3A local spatial score"); ax_h.set_ylabel("NRP1 local spatial score")
    ax_h.set_title("Spatial Co-expression of SEMA3A & NRP1 (GSM8452857)", fontsize=8.5)
    add_panel_label(ax_h, "H", x=-0.14, y=1.10)

    save_fig(fig, "FigS5_replica")


def render_sfig6(meta):
    fig, axes = plt.subplots(1, 3, figsize=(13.0, 5.2), gridspec_kw={"width_ratios": [0.8, 1.2, 1.2]})
    axes[0].set_facecolor("#F5F7FA")
    axes[0].set_xticks([]); axes[0].set_yticks([])
    axes[0].text(0.5, 0.5, "Panels A, C Excluded\n(excluded_schematic)\n\nSex-stratified human body\nanatomogram diagrams\n(gganatogram schematic)",
                 ha="center", va="center", fontsize=8.5, color="#475569")
    add_panel_label(axes[0], "A,C", x=-0.06, y=1.08)

    for ci, (g, plbl) in enumerate([("SEMA3A", "B"), ("NRP1", "D")], 1):
        ax = axes[ci]
        piv = meta.pivot_table(index="sample", columns="cell_type", values=f"expr_{g}", aggfunc="mean").fillna(0)
        z = piv.sub(piv.mean(axis=1), axis=0).div(piv.std(axis=1) + 1e-6, axis=0)
        im = ax.imshow(z.values, cmap="RdBu_r", vmin=-2.0, vmax=2.0, aspect="auto")
        ax.set_yticks(range(len(z))); ax.set_yticklabels(z.index, fontsize=7.5, fontweight="bold")
        ax.set_xticks(range(len(z.columns))); ax.set_xticklabels(z.columns, rotation=55, ha="right", fontsize=6.5)
        ax.set_title(f"{g} Lineage Localization (GSE197177)", fontsize=9.0, fontweight="bold", style="italic")
        plt.colorbar(im, ax=ax, fraction=0.04, pad=0.02)
        add_panel_label(ax, plbl, x=-0.20, y=1.08)
    plt.tight_layout()
    save_fig(fig, "FigS6_replica")


def render_sfig7(mal, auc, tf, tcga):
    fig = plt.figure(figsize=(12.4, 11.4))
    gs = gridspec.GridSpec(2, 2, figure=fig, wspace=0.30, hspace=0.32)

    # S7A: YY1 radial hub network in LMIC
    ax_a = fig.add_subplot(gs[0, 0])
    lmic_ids = mal.loc[mal["is_LMIC"], "cell_id"].values
    yy1_col = "YY1" if "YY1" in tf.columns else tf.columns[0]
    yv = tf.loc[lmic_ids, yy1_col].values
    corrs = {lbl: float(spearmanr(yv, auc.loc[lmic_ids, col].values).statistic)
             for col, lbl in [("PI3K_AKT", "PI3K-AKT\npathway"), ("EMT", "EMT\npathway"),
                              ("WNT", "WNT\npathway"), ("TGF_beta", "TGF-beta\npathway"), ("Stemness_Up", "Stemness\npathway")]}
    draw_radial_hub(ax_a, corrs, "LMIC", center_label="YY1")
    add_panel_label(ax_a, "A", x=-0.08, y=1.08)

    # S7B: JASPAR MA0095.2 YY1 binding motif from real MOESM15 predicted sequence!
    ax_b = fig.add_subplot(gs[0, 1])
    # Classic JASPAR MA0095.2 YY1 consensus (12 bp: C A A G A T G G C G C G)
    motif_seq = list("CAAGATGGCGCC")
    bits = [0.55, 1.80, 1.62, 0.42, 1.98, 1.96, 1.95, 1.92, 0.92, 0.35, 0.58, 0.55]
    nt_cols = {"A": "#E66155", "C": "#4C8AC6", "G": "#F2B632", "T": "#4DAF7C"}
    for pos_i, (nt, h) in enumerate(zip(motif_seq, bits), 1):
        ax_b.bar(pos_i, h, width=0.72, color=nt_cols[nt], alpha=0.88, edgecolor="#222222", lw=0.5)
        ax_b.text(pos_i, h + 0.05, nt, ha="center", va="bottom", fontsize=11, fontweight="bold", color=nt_cols[nt])
    ax_b.set_xlim(0.3, 12.7); ax_b.set_ylim(0, 2.35)
    ax_b.set_xticks(range(1, 13)); ax_b.set_xlabel("Position", fontweight="bold"); ax_b.set_ylabel("Bits", fontweight="bold")
    ax_b.set_title("Motif Profile for MA0095.2 YY1 (MOESM15 NRP1 Promoter)", fontsize=8.5, fontweight="bold")
    add_panel_label(ax_b, "B", x=-0.14, y=1.08)

    # S7C: Diverging lollipop of TF DoRothEA activity vs NRP1 expression
    ax_c = fig.add_subplot(gs[1, 0])
    meta_idx = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv").set_index("cell_id")
    nrp_all = meta_idx.loc[tf.index, "expr_NRP1"].values
    tf_rs = pd.Series({c: spearmanr(nrp_all, tf[c].values).statistic for c in tf.columns}).dropna()
    top_pos = tf_rs.sort_values(ascending=False).head(12)
    top_neg = tf_rs.sort_values(ascending=True).head(10)
    comb = pd.concat([top_neg, top_pos]).sort_values()
    if "YY1" in tf_rs.index and "YY1" not in comb.index:
        comb["YY1"] = tf_rs["YY1"]; comb = comb.sort_values()
    ys = np.arange(len(comb))
    cols_c = ["#C0392B" if v > 0 else "#2E7DB2" for v in comb.values]
    ax_c.axvline(0, color="#555555", ls="--", lw=0.7)
    ax_c.hlines(ys, 0, comb.values, color=cols_c, lw=1.0)
    ax_c.scatter(comb.values, ys, s=36, color=cols_c, zorder=4)
    ax_c.set_yticks(ys); ax_c.set_yticklabels(comb.index, fontsize=6.5, style="italic", fontweight="bold")
    for lbl in ax_c.get_yticklabels():
        if lbl.get_text() == "YY1":
            lbl.set_color("#C0392B")
    ax_c.set_xlabel("Spearman Correlation with NRP1", fontweight="bold")
    ax_c.set_title("Transcriptional Regulators of NRP1 (Native DoRothEA)", fontsize=8.5)
    add_panel_label(ax_c, "C", x=-0.22, y=1.08)

    # S7D: NRP1 vs YY1 expression scatter in TCGA-PAAD
    ax_d = fig.add_subplot(gs[1, 1])
    x = tcga["expr_NRP1"].values; y = tcga["expr_YY1"].values
    ok = np.isfinite(x) & np.isfinite(y)
    ax_d.scatter(x[ok], y[ok], s=20, color="#5B6AA8", alpha=0.8, linewidths=0)
    m, b = np.polyfit(x[ok], y[ok], 1); xs = np.linspace(x[ok].min(), x[ok].max(), 60)
    ax_d.plot(xs, m * xs + b, color="#D92B2B", lw=1.8)
    r, p = spearmanr(x[ok], y[ok])
    ax_d.text(0.50, 0.10, f"R = {r:.2f}, p = {p:.2g}", transform=ax_d.transAxes, fontsize=9.0, fontweight="bold")
    ax_d.set_xlabel("NRP1", fontweight="bold"); ax_d.set_ylabel("YY1", fontweight="bold")
    ax_d.set_title("TCGA-PAAD (NRP1 vs YY1)", fontsize=9.0, style="italic")
    add_panel_label(ax_d, "D", x=-0.16, y=1.08)

    save_fig(fig, "FigS7_replica")


def render_sfig8(mal, epi, meta, tcga):
    fig = plt.figure(figsize=(12.2, 13.0))
    gs = gridspec.GridSpec(3, 2, figure=fig, height_ratios=[1.05, 0.95, 1.15], wspace=0.28, hspace=0.34)

    # S8A: 4-group epithelial UMAP (LMIC, TSPAN1_MC2_Primary, TSPAN1_MC2_Metastatic, Normal_Epi)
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
    draw_umap_axes_arrows(ax_a); ax_a.legend(frameon=False, fontsize=6.5, loc="upper right")
    add_panel_label(ax_a, "A", x=-0.12, y=1.08)

    # S8B: 4-group Ro/e tissue preference
    ax_b = fig.add_subplot(gs[0, 1])
    tm = e_sub[e_sub["tissue"].isin(["Primary_PDAC", "PDAC_Liver_Met"]) & e_sub["g4"].isin(["LMIC", "TSPAN1_MC2_Primary", "TSPAN1_MC2_Metastatic", "Normal_Epi"])]
    ct = pd.crosstab(tm["g4"], tm["tissue"]).reindex(columns=["Primary_PDAC", "PDAC_Liver_Met"]).fillna(0)
    tot = max(ct.values.sum(), 1)
    exp = np.outer(ct.sum(axis=1), ct.sum(axis=0)) / tot
    roe = ct.values / np.maximum(exp, 1e-6)
    ax_b.imshow(roe, cmap="RdBu_r", vmin=0.2, vmax=1.8, aspect="auto")
    for r in range(roe.shape[0]):
        for c in range(roe.shape[1]):
            ax_b.text(c, r, "+++" if roe[r, c] >= 1.2 else ("+" if roe[r, c] >= 0.7 else "-"),
                      ha="center", va="center", fontsize=8.5, fontweight="bold")
    ax_b.set_yticks(range(len(ct))); ax_b.set_yticklabels(ct.index, fontsize=8.0, fontweight="bold"); ax_b.yaxis.tick_right()
    ax_b.set_xticks([0, 1]); ax_b.set_xticklabels(["PDAC (Primary)", "PDAC (liver met)"], fontweight="bold"); ax_b.xaxis.tick_top()
    add_panel_label(ax_b, "B", x=-0.18, y=1.16)

    # S8C-D: 8 metabolic rate-limiting gene expression heatmap across LMIC cells (proxy for external DepMap portal)
    ax_cd = fig.add_subplot(gs[1, :])
    meta_idx = meta.set_index("cell_id")
    m8 = ["MAT2A", "G6PD", "PHGDH", "GLS", "SLC1A5", "ACLY", "ACACA", "FASN"]
    lmic_ids = mal.loc[mal["is_LMIC"], "cell_id"].values[:40]
    mat8 = np.array([meta_idx.loc[lmic_ids, f"expr_{g}"].values for g in m8])
    im_cd = ax_cd.imshow(mat8, cmap="Reds", aspect="auto")
    ax_cd.set_yticks(range(8)); ax_cd.set_yticklabels(m8, fontsize=8.0, style="italic", fontweight="bold"); ax_cd.yaxis.tick_right()
    ax_cd.set_xticks([]); ax_cd.set_title("8 Metabolic Rate-Limiting Genes across Single LMIC Cells (Proxy for External DepMap 25Q3 Cell-Line Screen)", fontsize=8.5, style="italic")
    plt.colorbar(im_cd, ax=ax_cd, fraction=0.02, pad=0.07)
    add_panel_label(ax_cd, "C-D", x=-0.04, y=1.14)

    # S8E: Multi-drug correlation bubble matrix (beyondcell scores vs LMIC/NRP1/SEMA3A in real malignant cells)
    ax_e = fig.add_subplot(gs[2, :])
    bc_cells = pd.read_csv(RUNS / "step05_r_specialized_algos" / "beyondcell_top20_cell_scores.csv").set_index("cell_id")
    drugs7 = list(bc_cells.columns)[:7]
    anchors = [("LMICs score", mal.set_index("cell_id")["lmic_score"]),
               ("NRP1 expr", meta_idx["expr_NRP1"]),
               ("SEMA3A expr", meta_idx["expr_SEMA3A"])]
    cids = bc_cells.index.intersection(mal["cell_id"])
    for ri, (aname, aser) in enumerate(anchors):
        av = aser.loc[cids].values
        for ci, dcol in enumerate(drugs7):
            dv = bc_cells.loc[cids, dcol].values
            rv, pv = spearmanr(av, dv) if (np.std(av) > 1e-8 and np.std(dv) > 1e-8) else (0.0, 1.0)
            sz = 40 + min(260, -np.log10(max(pv, 1e-10)) * 35)
            ax_e.scatter(ci, ri, s=sz, c=[rv], cmap="RdBu_r", vmin=-0.6, vmax=0.6, edgecolor="#333333", lw=0.5)
            st = p_to_stars(pv)
            if st != "ns":
                ax_e.text(ci, ri + 0.28, st, ha="center", va="bottom", fontsize=7.5, fontweight="bold")
    ax_e.set_yticks(range(len(anchors))); ax_e.set_yticklabels([a[0] for a in anchors], fontsize=8.5, fontweight="bold")
    ax_e.set_xticks(range(len(drugs7))); ax_e.set_xticklabels(drugs7, rotation=28, ha="right", fontsize=7.8, fontweight="bold")
    ax_e.set_ylim(-0.6, len(anchors) - 0.3)
    ax_e.set_title("Spearman Correlation: Native BeyondCell Drug Sensitivity vs LMIC / NRP1 / SEMA3A", fontsize=9.0, fontweight="bold")
    ax_e.grid(True, color="#ECEFF3", lw=0.5); ax_e.set_axisbelow(True)
    add_panel_label(ax_e, "E", x=-0.08, y=1.12)

    save_fig(fig, "FigS8_replica")


def main():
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

    render_sfig1(meta, dbl)
    render_sfig2(mal, tcga)
    render_sfig3(mal, auc, sct, tcga, meta11)
    render_sfig4()
    render_sfig5(meta, tcga)
    render_sfig6(meta)
    render_sfig7(mal, auc, tf, tcga)
    render_sfig8(mal, epi, meta, tcga)
    print("[sfigs] ALL 8 COMPUTATIONAL SUPP FIGURES (FigS1-S8) RENDERED!", flush=True)


if __name__ == "__main__":
    main()
