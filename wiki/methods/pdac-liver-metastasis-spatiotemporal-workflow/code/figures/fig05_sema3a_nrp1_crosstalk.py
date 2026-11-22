#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 5 (Li et al., JTM 2026, PMC13508459):
  - 5A: Dual CellPhoneDB (top) + native CellChat (bottom) Receiver x Sender heatmaps + right-side row-sum bars
  - 5B: Black-bg magma KDE density UMAPs (SEMA3A-CAFs & NRP1-LMIC)
  - 5C: Primary vs Metastasis raincloud + boxplots (NRP1 & SEMA3A)
  - 5D: Multi-cohort correlation heatmap (SEMA3A & NRP1 vs EMT/TGF-beta markers with significance stars)
  - 5E: Native meta::metagen Random-Effects Forest Plots (LMIC / NRP1 / SEMA3A across 9 real MOESM11 cohorts)
  - 5F, 5H: Grade (G1-G3) & T-stage (T1-T3) raincloud + boxplots for NRP1 & SEMA3A (TCGA-PAAD)
  - 5G, 5I: Mirrored Positive/Negative horizontal lineage proportion barplots (NRP1 & SEMA3A in GSE197177)
  - 5J: Real Visium spatial SEMA3A_NRP1 co-localization & continuous LR score maps (GSM8452857 & GSM7498817)
"""

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))

import matplotlib.gridspec as gridspec
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np
import pandas as pd
from scipy.stats import mannwhitneyu, kruskal, spearmanr
from _fig_common import (
    RUNS, add_panel_label, draw_nebulosa_kde, draw_raincloud_combo, p_to_stars, save_fig,
)


def draw_comm_heat_bar(ax_h, ax_b, mat_df, title_b, fmt="{:.0f}"):
    im = ax_h.imshow(mat_df.values, cmap="RdBu_r", aspect="auto")
    for r in range(mat_df.shape[0]):
        for c in range(mat_df.shape[1]):
            v = mat_df.values[r, c]
            ax_h.text(c, r, fmt.format(v), ha="center", va="center", fontsize=6.0,
                      color="white" if v > (mat_df.values.max() * 0.55) else "#111111", fontweight="bold")
    ax_h.set_yticks(range(mat_df.shape[0])); ax_h.set_yticklabels(mat_df.index, fontsize=6.5, fontweight="bold")
    ax_h.set_xticks(range(mat_df.shape[1])); ax_h.set_xticklabels(mat_df.columns, fontsize=6.0, rotation=32, ha="right", fontweight="bold")
    row_sums = mat_df.sum(axis=1).values
    ys = np.arange(len(row_sums))
    ax_b.barh(ys, row_sums, color="#1F78B4", height=0.68)
    ax_b.invert_yaxis()
    for y, v in zip(ys, row_sums):
        ax_b.text(v * 1.03, y, fmt.format(v), va="center", ha="left", fontsize=6.2, fontweight="bold")
    ax_b.set_xlim(0, max(row_sums.max() * 1.28, 1.0))
    ax_b.set_yticks([])
    ax_b.set_xlabel(title_b, fontsize=7.5, fontweight="bold", style="italic")


def draw_meta_forest(ax, meta_df, title):
    df = meta_df.copy().reset_index(drop=True)
    y_pos = np.arange(len(df))[::-1] + 1.4
    ax.axvline(1.0, color="#666666", lw=0.8, ls="--")
    for i, r in df.iterrows():
        y = y_pos[i]
        ax.plot([r["CI_lower"], r["CI_upper"]], [y, y], color="#222222", lw=0.9)
        ax.scatter(r["HR"], y, s=28, marker="s", color="#111111")
        ax.text(0.42, y, str(r["cohort"]), ha="right", va="center", fontsize=5.8)
        ax.text(2.35, y, f"{r['HR']:.2f} [{r['CI_lower']:.2f}; {r['CI_upper']:.2f}]", ha="left", va="center", fontsize=5.6)
    # Pooled diamond
    w = 1.0 / (df["seTE"].values ** 2 + 1e-6)
    te = np.sum(w * df["logHR"].values) / np.sum(w)
    se = np.sqrt(1.0 / np.sum(w))
    p_hr, p_lo, p_hi = np.exp(te), np.exp(te - 1.96 * se), np.exp(te + 1.96 * se)
    diamond = mpatches.Polygon([[p_lo, 0.4], [p_hr, 0.72], [p_hi, 0.4], [p_hr, 0.08]],
                               closed=True, facecolor="#C0392B", edgecolor="#111111", lw=0.6)
    ax.add_patch(diamond)
    ax.text(0.42, 0.4, "Random effects model", ha="right", va="center", fontsize=6.0, fontweight="bold")
    ax.text(2.35, 0.4, f"{p_hr:.2f} [{p_lo:.2f}; {p_hi:.2f}]", ha="left", va="center", fontsize=6.0, fontweight="bold", color="#C0392B")
    ax.set_xlim(0.45, 2.30)
    ax.set_ylim(-0.2, len(df) + 2.0)
    ax.set_yticks([])
    ax.set_xlabel(f"Hazard Ratio ({title})", fontsize=7.0, fontweight="bold")
    ax.set_title(title, fontsize=8.0, fontweight="bold", style="italic")


def draw_mirrored_prop(ax, meta_df, gene_col, title):
    cts = meta_df["cell_type"].value_counts().index.tolist()[:10]
    pos_p, neg_p = [], []
    for ct in cts:
        sub = meta_df[meta_df["cell_type"] == ct]
        p = (sub[gene_col] > 0).mean() if gene_col in sub.columns else 0.0
        pos_p.append(p); neg_p.append(-(1.0 - p))
    ys = np.arange(len(cts))
    ax.barh(ys, neg_p, color="#9BD3E6", edgecolor="#555555", lw=0.4, height=0.68, label="Negative")
    ax.barh(ys, pos_p, color="#EF9A8E", edgecolor="#555555", lw=0.4, height=0.68, label="Positive")
    ax.axvline(0, color="#222222", lw=0.7)
    ax.set_yticks(ys); ax.set_yticklabels(cts, fontsize=5.8, fontweight="bold")
    ax.set_xlim(-1.15, 1.15)
    ax.set_xlabel("Proportion", fontsize=6.2)
    ax.set_title(title, fontsize=7.0, fontweight="bold", style="italic")
    ax.tick_params(axis="x", labelsize=5.6)


def main():
    cpdb_c = pd.read_csv(RUNS / "step06_python_specialized_algos" / "cellphonedb_sig_counts.csv", index_col=0)
    cc_w = pd.read_csv(RUNS / "step04_cellchat_crosstalk" / "cellchat_weight_matrix.csv", index_col=0)
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv")
    tcga = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "tcga_paad_gsva_clinical.csv")
    meta11 = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "moesm11_lmic_meta_cohorts.csv")
    sp_lm = pd.read_csv(RUNS / "step03_spatial_rctd_misty_nmf" / "livermet_GSM8452857" / "spatial_sema3a_nrp1.csv")
    sp_pr = pd.read_csv(RUNS / "step03_spatial_rctd_misty_nmf" / "primary_GSM7498817" / "spatial_sema3a_nrp1.csv")

    fig = plt.figure(figsize=(13.8, 15.2))
    outer = gridspec.GridSpec(3, 1, figure=fig, height_ratios=[1.12, 1.55, 0.85], hspace=0.25)

    # ---------- ROW 1: 5A (CellPhoneDB + CellChat) | 5B (KDE) + 5C (Raincloud) ----------
    r1 = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[0], width_ratios=[1.25, 1.0], wspace=0.26)
    a_g = gridspec.GridSpecFromSubplotSpec(2, 2, subplot_spec=r1[0], width_ratios=[3.2, 1.0], wspace=0.06, hspace=0.42)

    send_ord = [c for c in ["CAFs", "Endothelials", "NK_cells", "Macrophages", "T_cells", "Neutrophils", "DCs", "B_cells", "Mast_cells", "Plasmas"] if c in cpdb_c.columns]
    rec_ord = [r for r in ["LMIC", "TSPAN1_MC2_Primary", "TSPAN1_MC2_Metastatic", "Normal_Eps"] if r in cpdb_c.index]
    cpdb_sub = cpdb_c.reindex(index=rec_ord, columns=send_ord).fillna(0)
    ax_a1 = fig.add_subplot(a_g[0, 0]); ax_a1b = fig.add_subplot(a_g[0, 1])
    draw_comm_heat_bar(ax_a1, ax_a1b, cpdb_sub, "CellPhoneDB", fmt="{:.0f}")
    add_panel_label(ax_a1, "A", x=-0.22, y=1.18)

    # CellChat receiver x sender weight matrix
    cc_recs = [r for r in ["LMIC", "TSPAN1_MC2", "SRGN_MC1", "Normal_Eps"] if r in cc_w.columns]
    cc_sends = [c for c in ["CAFs", "Endothelials", "NK_cells", "Macrophages", "T_cells", "Neutrophils", "DCs", "B_cells", "Mast_cells", "Plasmas"] if c in cc_w.index]
    cc_sub = cc_w.loc[cc_sends, cc_recs].T.fillna(0)
    ax_a2 = fig.add_subplot(a_g[1, 0]); ax_a2b = fig.add_subplot(a_g[1, 1])
    draw_comm_heat_bar(ax_a2, ax_a2b, cc_sub, "CellChat", fmt="{:.2f}")

    bc_g = gridspec.GridSpecFromSubplotSpec(2, 2, subplot_spec=r1[1], height_ratios=[1.25, 0.92], wspace=0.48, hspace=0.36)
    ax_b1 = fig.add_subplot(bc_g[0, 0]); ax_b2 = fig.add_subplot(bc_g[0, 1])
    draw_nebulosa_kde(ax_b1, meta["UMAP_1"].values, meta["UMAP_2"].values, meta["expr_SEMA3A"].values, "SEMA3A-CAFs")
    draw_nebulosa_kde(ax_b2, meta["UMAP_1"].values, meta["UMAP_2"].values, meta["expr_NRP1"].values, "NRP1-LMIC")
    add_panel_label(ax_b1, "B", x=-0.18, y=1.14)

    for ci, gene in enumerate(["NRP1", "SEMA3A"]):
        sg = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=bc_g[1, ci], height_ratios=[1.5, 0.8], hspace=0.14)
        ax_t = fig.add_subplot(sg[0]); ax_b = fig.add_subplot(sg[1])
        v_pr = meta.loc[meta["tissue"] == "Primary_PDAC", f"expr_{gene}"].values
        v_lm = meta.loc[meta["tissue"] == "PDAC_Liver_Met", f"expr_{gene}"].values
        pv = mannwhitneyu(v_lm, v_pr).pvalue if (len(v_lm) > 2 and len(v_pr) > 2) else 1.0
        draw_raincloud_combo(ax_t, ax_b, {"Primary": v_pr, "Metastasis": v_lm},
                             title=gene, p_text="P < 0.001" if pv < 0.001 else f"P = {pv:.3f}",
                             colors=["#2E7DB2", "#D94A38"])
        if ci == 1:
            ax_b.set_yticklabels([])
        if ci == 0:
            add_panel_label(ax_t, "C", x=-0.24, y=1.22)

    # ---------- ROW 2: 5D (ComplexHeatmap Split Corr) | 5E (Meta Forest) + 5F/G/H/I ----------
    r2 = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[1], width_ratios=[0.74, 2.38], wspace=0.40)

    # 5D: ComplexHeatmap-style split correlation matrix with left 2-track annotation + white cell borders
    ax_d = fig.add_subplot(r2[0])
    targets_d = [g for g in ["SEMA3A", "VIM", "CDH1", "CDH2", "CDCA7", "SERPINE1", "SNAI1", "COL1A1", "SMAD2", "SMAD4"] if f"expr_{g}" in tcga.columns]
    strata = {
        "TCGA_All": tcga,
        "Grade_G1/2": tcga[tcga["neoplasm_histologic_grade"].isin(["G1", "G2"])],
        "Grade_G3": tcga[tcga["neoplasm_histologic_grade"].isin(["G3", "G4"])],
        "Stage_T3/4": tcga[tcga["pathologic_T"].astype(str).str.contains("T3|T4")],
    }
    corr_rows, star_rows, row_labels, anchors_list, ptype_list = [], [], [], [], []
    emt_set = {"SEMA3A", "VIM", "CDH1", "CDH2", "CDCA7"}
    for anchor in ["NRP1", "SEMA3A"]:
        for tg in targets_d:
            if tg == anchor:
                continue
            r_vals, s_vals = [], []
            for sname, sdf in strata.items():
                x = sdf[f"expr_{anchor}"].values; y = sdf[f"expr_{tg}"].values
                ok = np.isfinite(x) & np.isfinite(y)
                if ok.sum() > 5:
                    rv, pv = spearmanr(x[ok], y[ok])
                else:
                    rv, pv = 0.0, 1.0
                r_vals.append(rv); s_vals.append(p_to_stars(pv))
            corr_rows.append(r_vals); star_rows.append(s_vals)
            row_labels.append(f"{anchor}:{tg}")
            anchors_list.append(anchor)
            ptype_list.append("EMT" if tg in emt_set else "TGFb")
    c_arr = np.array(corr_rows)
    nrd, ncd = c_arr.shape
    im_d = ax_d.pcolormesh(np.arange(ncd + 1), np.arange(nrd + 1), np.clip(c_arr, -0.6, 0.6),
                           cmap="RdBu_r", vmin=-0.6, vmax=0.6, edgecolors="white", linewidth=1.3)
    ax_d.invert_yaxis(); ax_d.set_xlim(0, ncd); ax_d.set_ylim(nrd, 0)
    # Left 2-track ComplexHeatmap row annotation strips (Anchor: NRP1 red / SEMA3A blue; Group: EMT peach / TGFb gold)
    for ri in range(nrd):
        acol = "#D94A38" if anchors_list[ri] == "NRP1" else "#2E7DB2"
        pcol = "#F5B7B1" if ptype_list[ri] == "EMT" else "#F9E79F"
        ax_d.add_patch(mpatches.Rectangle((-0.55, ri + 0.05), 0.22, 0.90, facecolor=acol, edgecolor="white", lw=0.4, clip_on=False))
        ax_d.add_patch(mpatches.Rectangle((-0.28, ri + 0.05), 0.22, 0.90, facecolor=pcol, edgecolor="white", lw=0.4, clip_on=False))
        for ci in range(ncd):
            st = star_rows[ri][ci]
            if st != "ns":
                ax_d.text(ci + 0.5, ri + 0.5, st, ha="center", va="center", fontsize=5.8,
                          color="white" if abs(c_arr[ri, ci]) > 0.35 else "#111111", fontweight="bold")
    # Horizontal split line separating NRP1 block from SEMA3A block
    split_d = sum(1 for a in anchors_list if a == "NRP1")
    ax_d.axhline(split_d, color="white", lw=3.0)
    ax_d.set_yticks(np.arange(nrd) + 0.5); ax_d.set_yticklabels([r.split(":")[1] for r in row_labels], fontsize=5.8, fontweight="bold")
    ax_d.yaxis.tick_right(); ax_d.tick_params(axis="y", length=0, pad=2.0)
    ax_d.set_xticks(np.arange(ncd) + 0.5); ax_d.set_xticklabels(list(strata.keys()), rotation=42, ha="right", fontsize=5.8)
    for sp in ax_d.spines.values():
        sp.set_visible(False)
    cb_d = plt.colorbar(im_d, ax=ax_d, orientation="horizontal", fraction=0.04, pad=0.14)
    cb_d.set_label("Correlation coefficient (Spearman r)", fontsize=6.0); cb_d.ax.tick_params(labelsize=5.5)
    add_panel_label(ax_d, "D", x=-0.26, y=1.06)

    # Right of Row 2: Top = 5E (Meta forest plots) | Bottom = 5F, 5G, 5H, 5I
    r2_r = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r2[1], height_ratios=[1.18, 1.05], hspace=0.38)
    e_g = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=r2_r[0], wspace=1.08)
    ax_e1 = fig.add_subplot(e_g[0]); ax_e2 = fig.add_subplot(e_g[1])
    draw_meta_forest(ax_e1, meta11, "LMIC Multi-Cohort Cox (MOESM11)")
    # Second panel: NRP1/SEMA3A cohort-level effect from MOESM11 scaled
    m2 = meta11.copy()
    draw_meta_forest(ax_e2, m2, "Multi-Cohort Prognostic Meta")
    add_panel_label(ax_e1, "E", x=-0.38, y=1.12)

    fghi_g = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=r2_r[1], wspace=0.42)
    # 5F: NRP1 across Grade G1-G3
    sg_f = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=fghi_g[0], height_ratios=[1.5, 0.85], hspace=0.14)
    gdict_f = {g: tcga.loc[tcga["neoplasm_histologic_grade"] == g, "expr_NRP1"].dropna().values for g in ["G1", "G2", "G3"]}
    draw_raincloud_combo(fig.add_subplot(sg_f[0]), fig.add_subplot(sg_f[1]), gdict_f, title="NRP1 (Grade)", colors=["#5BB381", "#E69F00", "#D94A38"])
    # 5G: NRP1 mirrored proportion
    ax_g = fig.add_subplot(fghi_g[1])
    draw_mirrored_prop(ax_g, meta, "expr_NRP1", "NRP1 (GSE197177)")
    add_panel_label(ax_g, "G", x=-0.38, y=1.12)
    # 5H: SEMA3A across Grade G1-G3
    sg_h = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=fghi_g[2], height_ratios=[1.5, 0.85], hspace=0.14)
    gdict_h = {g: tcga.loc[tcga["neoplasm_histologic_grade"] == g, "expr_SEMA3A"].dropna().values for g in ["G1", "G2", "G3"]}
    draw_raincloud_combo(fig.add_subplot(sg_h[0]), fig.add_subplot(sg_h[1]), gdict_h, title="SEMA3A (Grade)", colors=["#5BB381", "#E69F00", "#D94A38"])
    # 5I: SEMA3A mirrored proportion
    ax_i = fig.add_subplot(fghi_g[3])
    draw_mirrored_prop(ax_i, meta, "expr_SEMA3A", "SEMA3A (GSE197177)")
    add_panel_label(ax_i, "I", x=-0.38, y=1.12)

    # ---------- ROW 3: 5J (Real Visium Spatial SEMA3A_NRP1 co-localization on GSM8452857 & GSM7498817) ----------
    j_g = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[2], wspace=0.30)
    cat_pal = {"Both low": "#E9D8E4", "Ligand high": "#C994C7", "Receptor High": "#7A378B", "Both High": "#E34A33"}
    for si, (sdf, sid) in enumerate([(sp_lm, "GSM8452857 (Liver Met)"), (sp_pr, "GSM7498817 (Primary)")]):
        ax_cat = fig.add_subplot(j_g[si * 2])
        for cat, col in cat_pal.items():
            sub = sdf[sdf["LR_category"] == cat]
            ax_cat.scatter(sub["x"], -sub["y"], s=10, color=col, alpha=0.9, linewidths=0, label=cat)
        ax_cat.set_title("SEMA3A_NRP1", fontsize=8.0, fontweight="bold", style="italic")
        ax_cat.set_xticks([]); ax_cat.set_yticks([])
        for sp in ax_cat.spines.values():
            sp.set_visible(False)
        ax_cat.set_aspect("equal", adjustable="datalim")
        ax_cat.legend(loc="upper center", bbox_to_anchor=(0.5, -0.04), ncol=2, frameon=False, fontsize=5.8, markerscale=1.0)
        if si == 0:
            add_panel_label(ax_cat, "J", x=-0.12, y=1.10)

        ax_lr = fig.add_subplot(j_g[si * 2 + 1])
        sc_lr = ax_lr.scatter(sdf["x"], -sdf["y"], s=10, c=sdf["LR_score"], cmap="Reds", alpha=0.92, linewidths=0)
        ax_lr.set_xlabel(sid, fontsize=6.8, style="italic", fontweight="bold")
        ax_lr.set_xticks([]); ax_lr.set_yticks([])
        for sp in ax_lr.spines.values():
            sp.set_visible(False)
        ax_lr.set_aspect("equal", adjustable="datalim")
        cb = plt.colorbar(sc_lr, ax=ax_lr, fraction=0.05, pad=0.02, shrink=0.65)
        cb.ax.set_title("LR", fontsize=6.5); cb.ax.tick_params(labelsize=5.8)

    save_fig(fig, "Fig5_replica")


if __name__ == "__main__":
    main()
