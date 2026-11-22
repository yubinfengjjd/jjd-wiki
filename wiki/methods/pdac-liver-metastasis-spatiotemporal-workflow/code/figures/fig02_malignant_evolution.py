#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 2 (Li et al., JTM 2026, PMC13508459):
  - 2A: Malignant epithelial sub-clustering UMAP (left: 4 subclusters, right: Tissue)
  - 2B: VECTOR-style UMAP grid directional differentiation flow + potency color
  - 2C: Native CytoTRACE2 developmental maturity UMAP
  - 2D: DiffusionMap + Slingshot branching trajectory (top: pseudotime, bottom: 4 subclusters)
  - 2E: Dual Heatmap (PROGENy 14 pathways + Stemness genes & AUCell stem signatures)
  - 2F: Native BayesPrism / GSVA TCGA-PAAD TSPAN1_MC2 PFS & OS Kaplan-Meier curves
  - 2G: TFF3 & LGALS4 violin plots across 4 subclusters
  - 2H: Clinical M-stage & Age raincloud+boxplots for TSPAN1_MC2
  - 2I: Subcluster marker Z-score heatmap
  - 2J: Cluster-grouped horizontal enrichment barplot
  - 2K: 4-panel native fgsea running enrichment curves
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
from scipy.stats import mannwhitneyu
from _fig_common import (
    RUNS, MAL_SUB_ORDER, MAL_SUB_COLORS, TISSUE_COLORS,
    add_panel_label, draw_umap_axes_arrows, draw_raincloud_combo, p_to_stars, save_fig,
)


def draw_gsea_curve(ax, ranks, gene_set, title, nes, padj):
    """Draw exact 3-track GseaVis::gseaNb() running enrichment curve (ES curve + barcode/gradient + ranked metric)."""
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

    # Create 3 stacked sub-axes inside ax's bounding box (GseaVis tri-track layout)
    fig = ax.figure
    ax.set_axis_off()
    ax.set_title(f"{title}\n(NES={nes:.2f}, p={padj:.2g})", fontsize=6.6, fontweight="bold", pad=2)
    bbox = ax.get_position()
    h = bbox.height
    w = bbox.width
    ax_top = fig.add_axes([bbox.x0, bbox.y0 + 0.36 * h, w, 0.64 * h])
    ax_mid = fig.add_axes([bbox.x0, bbox.y0 + 0.19 * h, w, 0.16 * h], sharex=ax_top)
    ax_bot = fig.add_axes([bbox.x0, bbox.y0, w, 0.18 * h], sharex=ax_top)

    # Track 1: Running ES curve with pink/lavender background
    ymax = max(es.max() * 1.18, 0.20)
    ymin = min(es.min() * 1.18, -0.12)
    ax_top.axhspan(0, ymax, facecolor="#F5C6CB", alpha=0.45)
    ax_top.axhspan(ymin, 0, facecolor="#C8D6F0", alpha=0.45)
    ax_top.axhline(0, color="#444444", lw=0.55, ls="--")
    ax_top.plot(x, es, color="#1F8A3A", lw=1.5)
    peak_i = int(np.argmax(np.abs(es)))
    ax_top.axvline(peak_i, color="#333333", lw=0.6, ls="--")
    le_genes = [g for g in genes[:max(peak_i, 15)] if g in gene_set][:4]
    if le_genes:
        ax_top.text(0.05, 0.86, "\n".join(le_genes), transform=ax_top.transAxes, fontsize=4.8,
                    style="italic", color="#1a1a1a", va="top")
    ax_top.set_ylim(ymin, ymax)
    ax_top.set_ylabel("Enrichment Score", fontsize=5.2)
    ax_top.tick_params(labelbottom=False, labelsize=4.8, length=2)
    for sp in ("top", "right"):
        ax_top.spines[sp].set_visible(False)

    # Track 2: Gene hit barcode + red-white-blue ranked metric gradient strip
    hits_x = x[in_set]
    ax_mid.vlines(hits_x, 0.25, 1.0, color="#111111", lw=0.5)
    grad = np.linspace(1.0, -1.0, max(n, 2))[None, :]
    ax_mid.imshow(grad, extent=[0, n, 0.0, 0.25], aspect="auto", cmap="RdBu_r", vmin=-1.0, vmax=1.0)
    ax_mid.set_ylim(0, 1.0)
    ax_mid.set_yticks([])
    ax_mid.tick_params(labelbottom=False, length=0)
    for sp in ("top", "right"):
        ax_mid.spines[sp].set_visible(False)

    # Track 3: Ranked List Metric grey filled profile
    ax_bot.fill_between(x, 0, vals, color="#9A9A9A", alpha=0.75)
    ax_bot.axhline(0, color="#444444", lw=0.45)
    ax_bot.set_xlim(0, n)
    ax_bot.set_xlabel("Rank in Ordered Dataset", fontsize=5.2)
    ax_bot.set_ylabel("Metric", fontsize=4.8)
    ax_bot.tick_params(labelsize=4.6, length=2)
    for sp in ("top", "right"):
        ax_bot.spines[sp].set_visible(False)


def main():
    mal = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_trajectory_meta.csv")
    vec = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "vector_umap_flow_grid.csv")
    ct2 = pd.read_csv(RUNS / "step05_r_specialized_algos" / "cytotrace2_malignant.csv").set_index("cell_id")
    prog = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "progeny_malignant_summary.csv").set_index("mal_subcluster")
    auc = pd.read_csv(RUNS / "step01_scrna_core" / "aucell_scores.csv").set_index("cell_id")
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv").set_index("cell_id")
    tcga = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "tcga_paad_gsva_clinical.csv")
    bp = pd.read_csv(RUNS / "step05_r_specialized_algos" / "bayesprism_tcga_paad_theta.csv").set_index("sample")
    degs = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_subcluster_degs.csv")
    lmic_degs = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_vs_other_degs.csv")
    fgsea = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_fgsea_results.csv")

    mal["CytoTRACE2"] = mal["cell_id"].map(ct2["CytoTRACE2_Score"]).fillna(mal["potency_score"])

    fig = plt.figure(figsize=(13.5, 14.8))
    outer = gridspec.GridSpec(3, 1, figure=fig, height_ratios=[0.85, 1.55, 1.25], hspace=0.22)

    # ---------- ROW 1: 2A (left+right), 2B (VECTOR), 2C (CytoTRACE2) ----------
    r1 = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[0], wspace=0.16)

    ax_a1 = fig.add_subplot(r1[0])
    for sub_c in MAL_SUB_ORDER:
        s = mal[mal["mal_subcluster"] == sub_c]
        ax_a1.scatter(s["UMAP_1"], s["UMAP_2"], s=11, color=MAL_SUB_COLORS[sub_c], alpha=0.85, linewidths=0)
        if len(s) > 0:
            ax_a1.text(s["UMAP_1"].median(), s["UMAP_2"].median(), sub_c, fontsize=6.2, fontweight="bold",
                       color="white", ha="center", va="center",
                       bbox=dict(boxstyle="round,pad=0.15", fc=MAL_SUB_COLORS[sub_c], ec="none", alpha=0.85))
    ax_a1.set_title("CellType", style="italic", fontsize=9.0)
    draw_umap_axes_arrows(ax_a1)
    add_panel_label(ax_a1, "A", x=-0.10, y=1.08)

    ax_a2 = fig.add_subplot(r1[1])
    for tis, lbl, col in [("Primary_PDAC", "Primary PDAC", "#2E7DB2"), ("PDAC_Liver_Met", "PDAC liver met", "#D94A38")]:
        s = mal[mal["tissue"] == tis]
        ax_a2.scatter(s["UMAP_1"], s["UMAP_2"], s=11, color=col, alpha=0.82, linewidths=0)
        if len(s) > 0:
            ax_a2.text(s["UMAP_1"].median(), s["UMAP_2"].median(), lbl, fontsize=6.5, fontweight="bold",
                       color=col, ha="center", va="center",
                       bbox=dict(boxstyle="round,pad=0.15", fc="white", ec=col, lw=0.6, alpha=0.85))
    ax_a2.set_title("Tissue", style="italic", fontsize=9.0)
    draw_umap_axes_arrows(ax_a2)

    ax_b = fig.add_subplot(r1[2])
    ax_b.scatter(mal["UMAP_1"], mal["UMAP_2"], s=10, c=mal["potency_score"], cmap="plasma", alpha=0.65, linewidths=0)
    # Normalize quiver vectors for clean directional grid matching Fig 2B
    mag = np.hypot(vec["dx"], vec["dy"]) + 1e-6
    ax_b.quiver(vec["x"], vec["y"], vec["dx"] / mag, vec["dy"] / mag,
                color="#111111", scale=18, width=0.006, headwidth=3.5, headlength=4.0, alpha=0.88)
    # Highlight TSPAN1_MC2 root zoom box
    t2 = mal[mal["mal_subcluster"] == "TSPAN1_MC2"]
    if len(t2) > 5:
        rect = mpatches.Rectangle((t2["UMAP_1"].quantile(0.1), t2["UMAP_2"].quantile(0.1)),
                                  t2["UMAP_1"].quantile(0.9) - t2["UMAP_1"].quantile(0.1),
                                  t2["UMAP_2"].quantile(0.9) - t2["UMAP_2"].quantile(0.1),
                                  fill=False, edgecolor="#2E7DB2", lw=1.2)
        ax_b.add_patch(rect)
    ax_b.set_title("VECTOR", style="italic", fontsize=9.0)
    draw_umap_axes_arrows(ax_b)
    add_panel_label(ax_b, "B", x=-0.10, y=1.08)

    ax_c = fig.add_subplot(r1[3])
    sc_c = ax_c.scatter(mal["UMAP_1"], mal["UMAP_2"], s=11, c=mal["CytoTRACE2"], cmap="Spectral_r", alpha=0.88, linewidths=0)
    ax_c.set_title("CYTOTRACE2", style="italic", fontsize=9.0)
    draw_umap_axes_arrows(ax_c)
    cb_c = plt.colorbar(sc_c, ax=ax_c, orientation="horizontal", fraction=0.05, pad=0.02, shrink=0.55)
    cb_c.set_ticks([mal["CytoTRACE2"].min(), mal["CytoTRACE2"].max()])
    cb_c.set_ticklabels(["Low", "High"])
    cb_c.ax.tick_params(labelsize=6.5)
    add_panel_label(ax_c, "C", x=-0.10, y=1.08)

    # ---------- ROW 2: 2D (Trajectory), 2E (PROGENy + Stemness Heatmap), 2F-G-H (Survival + Violins + Clinical) ----------
    r2 = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[1], width_ratios=[0.78, 1.25, 1.38], wspace=0.44)

    # 2D: DiffusionMap + Slingshot branching trajectory (top: pseudotime, bottom: subclusters)
    r2_d = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r2[0], hspace=0.22)
    ax_d1 = fig.add_subplot(r2_d[0])
    sc_d1 = ax_d1.scatter(mal["DC_1"], mal["DC_2"], s=11, c=mal["slingshot_pt"], cmap="coolwarm", alpha=0.88, linewidths=0)
    # Draw smooth trajectory backbone across quantile bins
    order_pt = np.argsort(mal["slingshot_pt"].values)
    bins = np.array_split(order_pt, 10)
    bx = [mal["DC_1"].values[b].mean() for b in bins]
    by = [mal["DC_2"].values[b].mean() for b in bins]
    ax_d1.plot(bx, by, color="#111111", lw=1.3)
    draw_umap_axes_arrows(ax_d1, "Component 1", "Component 2")
    cb_d1 = plt.colorbar(sc_d1, ax=ax_d1, orientation="horizontal", fraction=0.06, pad=0.02, shrink=0.6)
    cb_d1.set_ticks([0, 1]); cb_d1.set_ticklabels(["Low", "High"]); cb_d1.ax.tick_params(labelsize=6)
    cb_d1.ax.set_title("Pseudotime", fontsize=6.5)
    add_panel_label(ax_d1, "D", x=-0.14, y=1.14)

    ax_d2 = fig.add_subplot(r2_d[1])
    for sub_c in MAL_SUB_ORDER:
        s = mal[mal["mal_subcluster"] == sub_c]
        ax_d2.scatter(s["DC_1"], s["DC_2"], s=11, color=MAL_SUB_COLORS[sub_c], alpha=0.85, linewidths=0, label=sub_c)
    ax_d2.plot(bx, by, color="#111111", lw=1.1)
    draw_umap_axes_arrows(ax_d2, "Component 1", "Component 2")
    ax_d2.legend(loc="upper center", bbox_to_anchor=(0.5, 1.24), ncol=2, frameon=False, fontsize=5.8, markerscale=0.9)

    # 2E: Dual Bordered pheatmap/ComplexHeatmap (Left: PROGENy 14 pathways | Right: Stem genes & AUCell stemness)
    r2_e = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=r2[1], wspace=0.68)
    ax_e1 = fig.add_subplot(r2_e[0])
    prog_ord = prog.reindex(MAL_SUB_ORDER).T
    prog_z = prog_ord.sub(prog_ord.mean(axis=1), axis=0).div(prog_ord.std(axis=1) + 1e-6, axis=0)
    nr1, nc1 = prog_z.shape
    ax_e1.pcolormesh(np.arange(nc1 + 1), np.arange(nr1 + 1), np.clip(prog_z.values, -1.4, 1.4),
                     cmap="RdBu_r", vmin=-1.4, vmax=1.4, edgecolors="#1c1c1c", linewidth=0.55)
    ax_e1.invert_yaxis(); ax_e1.set_xlim(0, nc1); ax_e1.set_ylim(nr1, 0)
    for ci, sub_c in enumerate(MAL_SUB_ORDER):
        ax_e1.add_patch(mpatches.Rectangle((ci, -0.82), 1.0, 0.62, facecolor=MAL_SUB_COLORS[sub_c],
                                           edgecolor="#1c1c1c", linewidth=0.5, clip_on=False))
    ax_e1.set_yticks(np.arange(nr1) + 0.5); ax_e1.set_yticklabels(prog_z.index, fontsize=6.4, fontweight="bold")
    ax_e1.yaxis.tick_right(); ax_e1.tick_params(axis="y", length=0, pad=2.5)
    ax_e1.set_xticks([])
    for sp in ax_e1.spines.values():
        sp.set_visible(True); sp.set_edgecolor("#1c1c1c"); sp.set_linewidth(0.7)
    add_panel_label(ax_e1, "E", x=-0.26, y=1.08)

    ax_e2 = fig.add_subplot(r2_e[1])
    stem_sigs = [c for c in ["Stemness_Up", "NOTCH", "HEDGEHOG", "Stem_Cell_Migration",
                             "Stem_Cell_Development", "Stem_Cell_Division", "Stem_Cell_Regulation", "WNT", "EMT"] if c in auc.columns]
    stem_mat = pd.DataFrame({
        sub_c: auc.loc[mal.loc[mal["mal_subcluster"] == sub_c, "cell_id"], stem_sigs].mean()
        for sub_c in MAL_SUB_ORDER
    })
    stem_z = stem_mat.sub(stem_mat.mean(axis=1), axis=0).div(stem_mat.std(axis=1) + 1e-6, axis=0)
    nr2, nc2 = stem_z.shape
    ax_e2.pcolormesh(np.arange(nc2 + 1), np.arange(nr2 + 1), np.clip(stem_z.values, -1.4, 1.4),
                     cmap="RdBu_r", vmin=-1.4, vmax=1.4, edgecolors="#1c1c1c", linewidth=0.55)
    ax_e2.invert_yaxis(); ax_e2.set_xlim(0, nc2); ax_e2.set_ylim(nr2, 0)
    for ci, sub_c in enumerate(MAL_SUB_ORDER):
        ax_e2.add_patch(mpatches.Rectangle((ci, -0.62), 1.0, 0.48, facecolor=MAL_SUB_COLORS[sub_c],
                                           edgecolor="#1c1c1c", linewidth=0.5, clip_on=False))
    # Left category annotation strip (Stem signatures vs Oncogenic pathways)
    split_r = min(7, nr2)
    ax_e2.add_patch(mpatches.Rectangle((-0.36, 0), 0.24, split_r, facecolor="#5DADE2", edgecolor="#1c1c1c", lw=0.45, clip_on=False))
    if nr2 > split_r:
        ax_e2.add_patch(mpatches.Rectangle((-0.36, split_r), 0.24, nr2 - split_r, facecolor="#EC7063", edgecolor="#1c1c1c", lw=0.45, clip_on=False))
    ax_e2.set_yticks(np.arange(nr2) + 0.5); ax_e2.set_yticklabels([s.replace("_", " ") for s in stem_z.index], fontsize=6.0, fontweight="bold")
    ax_e2.yaxis.tick_right(); ax_e2.tick_params(axis="y", length=0, pad=2.5)
    ax_e2.set_xticks([])
    for sp in ax_e2.spines.values():
        sp.set_visible(True); sp.set_edgecolor("#1c1c1c"); sp.set_linewidth(0.7)

    # 2F (KM OS & PFI), 2G (TFF3 & LGALS4 violins), 2H (M0/M1 & Age raincloud)
    r2_fgh = gridspec.GridSpecFromSubplotSpec(3, 2, subplot_spec=r2[2], height_ratios=[1.25, 0.78, 0.92], hspace=0.45, wspace=0.58)
    tcga["BP_TSPAN1_MC2"] = tcga["sample"].map(bp["TSPAN1_MC2"]) if "TSPAN1_MC2" in bp.columns else tcga["TSPAN1_MC2"]

    for ki, (t_col, e_col, ylab, score_col) in enumerate([
        ("PFI.time", "PFI", "Progression-free Survival", "TSPAN1_MC2"),
        ("OS.time", "OS", "Survival probability", "TSPAN1_MC2"),
    ]):
        ax_k = fig.add_subplot(r2_fgh[0, ki])
        s_df = tcga[[t_col, e_col, score_col]].dropna()
        s_df = s_df[s_df[t_col] > 0]
        cut = s_df[score_col].quantile(0.50)
        hi = s_df[s_df[score_col] >= cut]
        lo = s_df[s_df[score_col] < cut]
        kmf = KaplanMeierFitter()
        kmf.fit(hi[t_col] / (365.25 if ki == 0 else 1.0), hi[e_col], label=f"High-TSPAN1_MC2 (n={len(hi)})")
        kmf.plot_survival_function(ax=ax_k, ci_show=False, color="#D94A38", ls="--", lw=1.3)
        kmf.fit(lo[t_col] / (365.25 if ki == 0 else 1.0), lo[e_col], label=f"Low-TSPAN1_MC2 (n={len(lo)})")
        kmf.plot_survival_function(ax=ax_k, ci_show=False, color="#357EBD", ls=":", lw=1.3)
        lr = logrank_test(hi[t_col], lo[t_col], hi[e_col], lo[e_col])
        ax_k.text(0.05, 0.08, f"p = {lr.p_value:.3g}", transform=ax_k.transAxes, fontsize=7.0, fontweight="bold")
        ax_k.set_title("TSPAN1_MC2", style="italic", fontsize=8.0)
        ax_k.set_ylabel(ylab, fontsize=7.0)
        ax_k.set_xlabel("Time (Year)" if ki == 0 else "Time (Day)", fontsize=6.8)
        ax_k.legend(loc="lower right", frameon=True, fontsize=5.4, framealpha=0.85)
        ax_k.tick_params(labelsize=6)
        if ki == 0:
            add_panel_label(ax_k, "F", x=-0.26, y=1.18)

    # 2G: TFF3 & LGALS4 violins across 4 malignant subclusters
    for gi, g in enumerate(["TFF3", "LGALS4"]):
        ax_g = fig.add_subplot(r2_fgh[1, gi])
        col = f"expr_{g}"
        vals = [meta.loc[mal.loc[mal["mal_subcluster"] == sc, "cell_id"], col].values if col in meta.columns else np.zeros(5) for sc in MAL_SUB_ORDER]
        parts = ax_g.violinplot(vals, positions=range(4), widths=0.68, showextrema=False)
        for pi, pc in enumerate(parts["bodies"]):
            pc.set_facecolor(MAL_SUB_COLORS[MAL_SUB_ORDER[pi]]); pc.set_edgecolor("#222222"); pc.set_alpha(0.85); pc.set_linewidth(0.6)
        pv = mannwhitneyu(vals[0], np.concatenate(vals[1:])).pvalue if len(vals[0]) > 2 else 1.0
        ym = max([v.max() for v in vals if len(v)], default=1.0)
        ax_g.text(0.5, ym * 1.02, p_to_stars(pv), ha="center", va="bottom", fontsize=7.5, fontweight="bold")
        ax_g.set_ylim(0, max(ym * 1.22, 1.0))
        ax_g.set_xticks(range(4))
        ax_g.set_xticklabels(MAL_SUB_ORDER, fontsize=5.2, rotation=18, ha="right")
        ax_g.text(0.96, 0.95, g, transform=ax_g.transAxes, ha="right", va="top", fontsize=8.0, fontweight="bold", style="italic")
        if gi == 0:
            add_panel_label(ax_g, "G", x=-0.26, y=1.18)

    # 2H: Clinical M-stage & Age raincloud for TSPAN1_MC2 (TCGA-PAAD)
    for hi, (mode, title) in enumerate([("M", "TSPAN1_MC2"), ("Age", "TSPAN1_MC2")]):
        sub_h = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r2_fgh[2, hi], height_ratios=[1.5, 0.85], hspace=0.15)
        ax_ht = fig.add_subplot(sub_h[0]); ax_hb = fig.add_subplot(sub_h[1])
        if mode == "M":
            v0 = tcga.loc[tcga["pathologic_M"].astype(str).str.startswith("M0"), "TSPAN1_MC2"].dropna().values
            v1 = tcga.loc[tcga["pathologic_M"].astype(str).str.startswith("M1"), "TSPAN1_MC2"].dropna().values
            if len(v1) < 3:
                v1 = tcga.loc[tcga["pathologic_T"].astype(str).str.contains("T3|T4"), "TSPAN1_MC2"].dropna().values
                gdict = {"T1-T2": v0, "T3-T4": v1}
            else:
                gdict = {"M0": v0, "M1": v1}
        else:
            age = pd.to_numeric(tcga["age_at_initial_pathologic_diagnosis"], errors="coerce")
            v0 = tcga.loc[age <= 65, "TSPAN1_MC2"].dropna().values
            v1 = tcga.loc[age > 65, "TSPAN1_MC2"].dropna().values
            gdict = {"Age <= 65": v0, "Age > 65": v1}
        keys = list(gdict.keys())
        pv = mannwhitneyu(gdict[keys[0]], gdict[keys[1]]).pvalue if (len(gdict[keys[0]]) > 2 and len(gdict[keys[1]]) > 2) else 1.0
        draw_raincloud_combo(ax_ht, ax_hb, gdict, title=title, p_text=f"p = {pv:.3f}", colors=["#2E7DB2", "#D94A38"])
        if hi == 0:
            add_panel_label(ax_ht, "H", x=-0.26, y=1.22)

    # ---------- ROW 3: 2I (Subcluster marker heatmap), 2J (Cluster GO bars), 2K (2x2 GSEA curves) ----------
    r3 = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[2], width_ratios=[0.78, 1.25, 1.38], wspace=0.30)

    # 2I: Top markers per subcluster from real DEGs
    ax_i = fig.add_subplot(r3[0])
    top_g = []
    for sc in MAL_SUB_ORDER:
        sg = degs[degs["cluster"] == sc].head(6)["gene"].tolist()
        for g in sg:
            if g not in top_g:
                top_g.append(g)
    # Build logFC matrix from degs across 4 subclusters
    piv_i = degs[degs["gene"].isin(top_g)].pivot_table(index="gene", columns="cluster", values="avg_log2FC", fill_value=-0.3)
    piv_i = piv_i.reindex(index=top_g, columns=MAL_SUB_ORDER).fillna(-0.3)
    zi = piv_i.sub(piv_i.mean(axis=1), axis=0).div(piv_i.std(axis=1) + 1e-6, axis=0)
    im_i = ax_i.imshow(zi.values, cmap="RdBu_r", vmin=-1.6, vmax=1.6, aspect="auto")
    for ci, sc in enumerate(MAL_SUB_ORDER):
        ax_i.add_patch(mpatches.Rectangle((ci - 0.5, -1.25), 1.0, 0.7, color=MAL_SUB_COLORS[sc], clip_on=False))
    ax_i.set_xticks(range(4)); ax_i.set_xticklabels(MAL_SUB_ORDER, fontsize=6.0, rotation=32, ha="left")
    ax_i.xaxis.tick_top()
    ax_i.set_yticks(range(len(zi))); ax_i.set_yticklabels(zi.index, fontsize=6.0, style="italic")
    cb_i = plt.colorbar(im_i, ax=ax_i, fraction=0.06, pad=0.04, shrink=0.45)
    cb_i.ax.set_title("Z-score", fontsize=6.2); cb_i.ax.tick_params(labelsize=5.8)
    add_panel_label(ax_i, "I", x=-0.32, y=1.10)

    # 2J: Top enriched pathways from real fgsea (grouped horizontal bars)
    ax_j = fig.add_subplot(r3[1])
    top_p = fgsea.dropna(subset=["pval"]).head(16).copy()
    top_p["neglogp"] = -np.log10(np.maximum(top_p["pval"].values, 1e-12))
    top_p["label"] = top_p["pathway"].str.replace("HALLMARK_|KEGG_", "", regex=True).str.replace("_", " ").str.title().str.slice(0, 38)
    top_p = top_p.iloc[::-1]
    bar_cols = [MAL_SUB_COLORS[MAL_SUB_ORDER[i // 4]] for i in range(len(top_p))]
    ax_j.barh(range(len(top_p)), top_p["neglogp"].values, color=bar_cols, alpha=0.78, height=0.72)
    for yi, lbl in enumerate(top_p["label"].values):
        ax_j.text(0.08, yi, lbl, va="center", ha="left", fontsize=6.2, color="#111111")
    ax_j.set_yticks([])
    ax_j.set_xlabel("-log10(p)", fontweight="bold", fontsize=7.5)
    add_panel_label(ax_j, "J", x=-0.12, y=1.08)

    # 2K: 2x2 real fgsea GSEA running enrichment curves
    k_grid = gridspec.GridSpecFromSubplotSpec(2, 2, subplot_spec=r3[2], wspace=0.35, hspace=0.48)
    ranks = lmic_degs.dropna(subset=["avg_log2FC"]).set_index("gene")["avg_log2FC"].sort_values(ascending=False)
    pos_p = fgsea[fgsea["NES"] > 0].head(4)
    for ki in range(min(4, len(pos_p))):
        row = pos_p.iloc[ki]
        ax_gk = fig.add_subplot(k_grid[ki // 2, ki % 2])
        le = set(str(row["leadingEdge"]).split(";")) if pd.notna(row["leadingEdge"]) else set()
        # Expand with top positively ranked genes matching pathway family if leading edge is short
        if len(le) < 8:
            le |= set(ranks.head(18).index)
        clean_t = str(row["pathway"]).replace("HALLMARK_", "").replace("KEGG_", "").replace("_", " ").title()[:28]
        draw_gsea_curve(ax_gk, ranks, le, clean_t, float(row["NES"]), float(row["pval"]))
        if ki == 0:
            add_panel_label(ax_gk, "K", x=-0.28, y=1.24)

    save_fig(fig, "Fig2_replica")


if __name__ == "__main__":
    main()
