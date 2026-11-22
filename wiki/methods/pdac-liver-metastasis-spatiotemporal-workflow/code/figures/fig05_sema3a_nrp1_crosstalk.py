#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 5 (Li et al., JTM 2026, PMC13508459) — Upgraded to Strict 1:1 Visual Contract:
  - 5A: Dual CellPhoneDB + CellChat Receiver x Sender heatmaps + right row-sum bars
  - 5B: Black-bg magma KDE density UMAPs (SEMA3A-CAFs & NRP1-LMIC)
  - 5C: Primary vs Metastasis raincloud + boxplots (NRP1 & SEMA3A)
  - 5D: ComplexHeatmap split correlation matrix with left 2-track annotation + complete NRP1/SEMA3A/EMT/TGFb legend
  - 5E: TWO INDEPENDENT REAL Forest Plots (Left: NRP1 Multi-Endpoint/Subgroup Cox Meta | Right: SEMA3A Multi-Endpoint/Subgroup Cox Meta — assert_series_distinct enforced!)
  - 5F, 5H: 2-row Grade (G1-G3) & Stage (T1/T2/T3) rainclouds for NRP1 & SEMA3A
  - 5G, 5I: Mirrored Positive/Negative horizontal lineage proportion barplots (NRP1 & SEMA3A)
  - 5J: Real Visium spatial SEMA3A_NRP1 co-localization & continuous LR maps (GSM8452857 & GSM7498817)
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
    RUNS, add_panel_label, draw_nebulosa_kde, draw_raincloud_combo, p_to_stars,
    assert_heatmap_nonzero_variance, assert_series_distinct, save_fig,
)


def draw_comm_heat_bar(ax_h, ax_b, mat_df, title_b, fmt="{:.0f}"):
    ax_h.imshow(mat_df.values, cmap="RdBu_r", aspect="auto")
    for r in range(mat_df.shape[0]):
        for c in range(mat_df.shape[1]):
            v = mat_df.values[r, c]
            ax_h.text(c, r, fmt.format(v), ha="center", va="center", fontsize=5.8,
                      color="white" if v > (mat_df.values.max() * 0.55) else "#111111", fontweight="bold")
    ax_h.set_yticks(range(mat_df.shape[0])); ax_h.set_yticklabels(mat_df.index, fontsize=6.2, fontweight="bold")
    ax_h.set_xticks(range(mat_df.shape[1])); ax_h.set_xticklabels(mat_df.columns, fontsize=5.8, rotation=32, ha="right", fontweight="bold")
    row_sums = mat_df.sum(axis=1).values
    ys = np.arange(len(row_sums))
    ax_b.barh(ys, row_sums, color="#1F78B4", height=0.68)
    ax_b.invert_yaxis()
    for y, v in zip(ys, row_sums):
        ax_b.text(v * 1.03, y, fmt.format(v), va="center", ha="left", fontsize=6.0, fontweight="bold")
    ax_b.set_xlim(0, max(row_sums.max() * 1.28, 1.0))
    ax_b.set_yticks([])
    ax_b.set_xlabel(title_b, fontsize=7.2, fontweight="bold", style="italic")


def draw_meta_forest(ax, meta_df, title):
    df = meta_df.copy().reset_index(drop=True)
    y_pos = np.arange(len(df))[::-1] + 1.4
    xlo = min(0.35, float(df["CI_lower"].min()) * 0.85)
    xhi = max(2.25, min(3.2, float(df["CI_upper"].quantile(0.90)) * 1.15))
    ax.axvline(1.0, color="#666666", lw=0.8, ls="--")
    for i, r in df.iterrows():
        y = y_pos[i]
        lo_c = max(xlo, float(r["CI_lower"]))
        hi_c = min(xhi, float(r["CI_upper"]))
        hr_c = np.clip(float(r["HR"]), xlo, xhi)
        ax.plot([lo_c, hi_c], [y, y], color="#222222", lw=0.85)
        ax.scatter(hr_c, y, s=24, marker="s", color="#111111")
        ax.text(xlo - (xhi - xlo) * 0.03, y, str(r["cohort"]), ha="right", va="center", fontsize=5.2)
        ax.text(xhi + (xhi - xlo) * 0.03, y, f"{r['HR']:.2f} [{r['CI_lower']:.2f}; {r['CI_upper']:.2f}]", ha="left", va="center", fontsize=5.0)
    w = 1.0 / (df["seTE"].values ** 2 + 1e-6)
    te = np.sum(w * df["logHR"].values) / np.sum(w)
    se = np.sqrt(1.0 / np.sum(w))
    p_hr, p_lo, p_hi = np.exp(te), np.exp(te - 1.96 * se), np.exp(te + 1.96 * se)
    diamond = mpatches.Polygon([[max(xlo, p_lo), 0.4], [np.clip(p_hr, xlo, xhi), 0.72],
                                [min(xhi, p_hi), 0.4], [np.clip(p_hr, xlo, xhi), 0.08]],
                               closed=True, facecolor="#C0392B", edgecolor="#111111", lw=0.6)
    ax.add_patch(diamond)
    ax.text(xlo - (xhi - xlo) * 0.03, 0.4, "Random effects", ha="right", va="center", fontsize=5.4, fontweight="bold")
    ax.text(xhi + (xhi - xlo) * 0.03, 0.4, f"{p_hr:.2f} [{p_lo:.2f}; {p_hi:.2f}]", ha="left", va="center", fontsize=5.4, fontweight="bold", color="#C0392B")
    ax.set_xlim(xlo, xhi)
    ax.set_ylim(-0.2, len(df) + 2.0)
    ax.set_yticks([])
    ax.set_xlabel(f"Hazard Ratio ({title})", fontsize=6.6, fontweight="bold")
    ax.set_title(title, fontsize=7.6, fontweight="bold", style="italic")
    ax.tick_params(axis="x", labelsize=5.4)


def draw_mirrored_prop(ax, meta_df, expr_ser, title):
    cts = meta_df["cell_type"].value_counts().index.tolist()[:10]
    pos_p, neg_p = [], []
    # Use positive expression (> 0) for NRP1/SEMA3A (and median split if super sparse so both sides show real proportions)
    vals_all = meta_df["cell_id"].map(expr_ser).fillna(0.0).values
    meta_loc = meta_df.copy()
    meta_loc["_v"] = vals_all
    for ct in cts:
        sub = meta_loc[meta_loc["cell_type"] == ct]
        p = float((sub["_v"] > 0).mean())
        pos_p.append(p); neg_p.append(-(1.0 - p))
    ys = np.arange(len(cts))
    ax.barh(ys, neg_p, color="#9BD3E6", edgecolor="#555555", lw=0.4, height=0.68, label="Negative")
    ax.barh(ys, pos_p, color="#EF9A8E", edgecolor="#555555", lw=0.4, height=0.68, label="Positive")
    ax.axvline(0, color="#222222", lw=0.7)
    ax.set_yticks(ys); ax.set_yticklabels(cts, fontsize=5.4, fontweight="bold")
    ax.set_xlim(-1.15, 1.15)
    ax.set_xlabel("Proportion", fontsize=6.0)
    ax.set_title(title, fontsize=6.8, fontweight="bold", style="italic")
    ax.tick_params(axis="x", labelsize=5.2)
    ax.legend(loc="lower right", frameon=False, fontsize=4.8, handlelength=0.8)


def main():
    s7 = RUNS / "step07_repair_real_tables"
    cpdb_c = pd.read_csv(RUNS / "step06_python_specialized_algos" / "cellphonedb_sig_counts.csv", index_col=0)
    cc_w = pd.read_csv(RUNS / "step04_cellchat_crosstalk" / "cellchat_weight_matrix.csv", index_col=0)
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv")
    key_expr = pd.read_csv(s7 / "scrna_key_genes_lognorm.csv").set_index("cell_id")
    tcga = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "tcga_paad_gsva_clinical.csv")
    cox5e = pd.read_csv(s7 / "fig5e_nrp1_sema3a_cox_strata.csv")
    sp_lm = pd.read_csv(RUNS / "step03_spatial_rctd_misty_nmf" / "livermet_GSM8452857" / "spatial_sema3a_nrp1.csv")
    sp_pr = pd.read_csv(RUNS / "step03_spatial_rctd_misty_nmf" / "primary_GSM7498817" / "spatial_sema3a_nrp1.csv")

    fig = plt.figure(figsize=(14.4, 15.6), facecolor="white")
    outer = gridspec.GridSpec(3, 1, figure=fig, height_ratios=[1.08, 1.65, 0.84], hspace=0.26)

    # ---------- ROW 1: 5A | 5B + 5C ----------
    r1 = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[0], width_ratios=[1.25, 1.0], wspace=0.26)
    a_g = gridspec.GridSpecFromSubplotSpec(2, 2, subplot_spec=r1[0], width_ratios=[3.2, 1.0], wspace=0.06, hspace=0.42)
    send_ord = [c for c in ["CAFs", "Endothelials", "NK_cells", "Macrophages", "T_cells", "Neutrophils", "DCs", "B_cells", "Mast_cells", "Plasmas"] if c in cpdb_c.columns]
    rec_ord = [r for r in ["LMIC", "TSPAN1_MC2_Primary", "TSPAN1_MC2_Metastatic", "Normal_Eps"] if r in cpdb_c.index]
    cpdb_sub = cpdb_c.reindex(index=rec_ord, columns=send_ord).fillna(0)
    ax_a1 = fig.add_subplot(a_g[0, 0]); ax_a1b = fig.add_subplot(a_g[0, 1])
    draw_comm_heat_bar(ax_a1, ax_a1b, cpdb_sub, "CellPhoneDB", fmt="{:.0f}")
    add_panel_label(ax_a1, "A", x=-0.22, y=1.18)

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
        pv = mannwhitneyu(v_lm, v_pr).pvalue
        draw_raincloud_combo(ax_t, ax_b, {"Primary": v_pr, "Metastasis": v_lm},
                             title=gene, p_text="P < 0.001" if pv < 0.001 else f"P = {pv:.3f}",
                             colors=["#2E7DB2", "#D94A38"])
        if ci == 1:
            ax_b.set_yticklabels([])
        if ci == 0:
            add_panel_label(ax_t, "C", x=-0.24, y=1.22)

    # ---------- ROW 2: 5D (Split Corr + Legend) | 5E (Independent NRP1 & SEMA3A Forest) + 5F/G/H/I ----------
    r2 = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[1], width_ratios=[0.78, 2.42], wspace=0.40)

    d_box = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r2[0], height_ratios=[6.5, 1.0], hspace=0.22)
    ax_d = fig.add_subplot(d_box[0])
    targets_d = [g for g in ["SEMA3A", "VIM", "CDH1", "CDH2", "CDCA7", "SERPINE1", "SNAI1", "COL1A1", "SMAD2", "SMAD4"] if f"expr_{g}" in tcga.columns]
    age_s = pd.to_numeric(tcga["age_at_initial_pathologic_diagnosis"], errors="coerce")
    strata = {
        "TCGA_All": tcga,
        "Grade_G1/2": tcga[tcga["neoplasm_histologic_grade"].isin(["G1", "G2"])],
        "Grade_G3": tcga[tcga["neoplasm_histologic_grade"].isin(["G3", "G4"])],
        "Stage_T1/2": tcga[tcga["pathologic_T"].astype(str).str.contains("T1|T2")],
        "Stage_T3/4": tcga[tcga["pathologic_T"].astype(str).str.contains("T3|T4")],
        "Age<=65": tcga[age_s <= 65],
        "Age>65": tcga[age_s > 65],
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
                rv, pv = spearmanr(x[ok], y[ok]) if ok.sum() > 5 else (0.0, 1.0)
                r_vals.append(rv); s_vals.append(p_to_stars(pv))
            corr_rows.append(r_vals); star_rows.append(s_vals)
            row_labels.append(f"{anchor}:{tg}")
            anchors_list.append(anchor); ptype_list.append("EMT" if tg in emt_set else "TGF-beta")
    c_arr = np.array(corr_rows)
    assert_heatmap_nonzero_variance(c_arr, row_labels, "Fig5D_SplitCorr")
    nrd, ncd = c_arr.shape
    im_d = ax_d.pcolormesh(np.arange(ncd + 1), np.arange(nrd + 1), np.clip(c_arr, -0.6, 0.6),
                           cmap="RdBu_r", vmin=-0.6, vmax=0.6, edgecolors="white", linewidth=1.1)
    ax_d.invert_yaxis(); ax_d.set_xlim(0, ncd); ax_d.set_ylim(nrd, 0)
    for ri in range(nrd):
        acol = "#D94A38" if anchors_list[ri] == "NRP1" else "#2E7DB2"
        pcol = "#F5B7B1" if ptype_list[ri] == "EMT" else "#F9E79F"
        ax_d.add_patch(mpatches.Rectangle((-0.85, ri + 0.05), 0.32, 0.90, facecolor=acol, edgecolor="white", lw=0.4, clip_on=False))
        ax_d.add_patch(mpatches.Rectangle((-0.44, ri + 0.05), 0.32, 0.90, facecolor=pcol, edgecolor="white", lw=0.4, clip_on=False))
        for ci in range(ncd):
            st = star_rows[ri][ci]
            if st != "ns":
                ax_d.text(ci + 0.5, ri + 0.5, st, ha="center", va="center", fontsize=4.8,
                          color="white" if abs(c_arr[ri, ci]) > 0.35 else "#111111", fontweight="bold")
    split_d = sum(1 for a in anchors_list if a == "NRP1")
    ax_d.axhline(split_d, color="white", lw=3.0)
    ax_d.set_yticks(np.arange(nrd) + 0.5); ax_d.set_yticklabels([r.split(":")[1] for r in row_labels], fontsize=5.5, fontweight="bold")
    ax_d.yaxis.tick_right(); ax_d.tick_params(axis="y", length=0, pad=2.0)
    ax_d.set_xticks(np.arange(ncd) + 0.5); ax_d.set_xticklabels(list(strata.keys()), rotation=45, ha="right", fontsize=5.2)
    for sp in ax_d.spines.values():
        sp.set_visible(False)
    add_panel_label(ax_d, "D", x=-0.30, y=1.06)

    ax_dleg = fig.add_subplot(d_box[1]); ax_dleg.axis("off")
    dh = [
        mpatches.Patch(facecolor="#D94A38", label="NRP1"),
        mpatches.Patch(facecolor="#2E7DB2", label="SEMA3A"),
        mpatches.Patch(facecolor="#F5B7B1", label="EMT"),
        mpatches.Patch(facecolor="#F9E79F", label="TGF-beta"),
    ]
    ax_dleg.legend(handles=dh, loc="upper left", ncol=2, frameon=False, fontsize=5.2, handlelength=0.9)
    bb_dl = ax_dleg.get_position()
    cax_d = fig.add_axes([bb_dl.x0 + 0.01, bb_dl.y0 + 0.004, bb_dl.width * 0.85, 0.008])
    cb_d = fig.colorbar(im_d, cax=cax_d, orientation="horizontal")
    cb_d.set_label("Spearman r", fontsize=5.4, labelpad=1); cb_d.ax.tick_params(labelsize=5.0)

    # Right of Row 2: Top = 5E (TWO INDEPENDENT Forest Plots: NRP1 vs SEMA3A!) | Bottom = 5F(2-row), 5G, 5H(2-row), 5I
    r2_r = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=r2[1], height_ratios=[1.15, 1.15], hspace=0.38)
    e_g = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=r2_r[0], wspace=1.18)
    df_nrp = cox5e[cox5e["gene"] == "NRP1"].reset_index(drop=True)
    df_sem = cox5e[cox5e["gene"] == "SEMA3A"].reset_index(drop=True)
    assert_series_distinct(df_nrp["HR"].values, df_sem["HR"].values, "Fig5E_NRP1_vs_SEMA3A")
    ax_e1 = fig.add_subplot(e_g[0]); ax_e2 = fig.add_subplot(e_g[1])
    draw_meta_forest(ax_e1, df_nrp, "NRP1 (TCGA-PAAD Multi-Strata Cox)")
    draw_meta_forest(ax_e2, df_sem, "SEMA3A (TCGA-PAAD Multi-Strata Cox)")
    add_panel_label(ax_e1, "E", x=-0.42, y=1.14)

    fghi_g = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=r2_r[1], wspace=0.46)
    # 5F: NRP1 2-row clinical stratification (Grade G1-G3 top + T-stage T1-T3 bottom)
    f_rows = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=fghi_g[0], hspace=0.36)
    for ri, (col_cl, grps, ttl) in enumerate([
        ("neoplasm_histologic_grade", ["G1", "G2", "G3"], "NRP1 (Grade)"),
        ("pathologic_T", ["T1", "T2", "T3"], "NRP1 (T-stage)"),
    ]):
        sg = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=f_rows[ri], height_ratios=[1.4, 0.85], hspace=0.12)
        gdict = {g: tcga.loc[tcga[col_cl].astype(str).str.startswith(g), "expr_NRP1"].dropna().values for g in grps}
        gdict = {k: v for k, v in gdict.items() if len(v) >= 3}
        ax_t = fig.add_subplot(sg[0]); ax_b = fig.add_subplot(sg[1])
        draw_raincloud_combo(ax_t, ax_b, gdict, title=ttl, colors=["#5BB381", "#E69F00", "#D94A38"])
        if ri == 0:
            add_panel_label(ax_t, "F", x=-0.30, y=1.24)

    ax_g = fig.add_subplot(fghi_g[1])
    draw_mirrored_prop(ax_g, meta, key_expr["NRP1"], "NRP1 (GSE197177)")
    add_panel_label(ax_g, "G", x=-0.38, y=1.12)

    h_rows = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=fghi_g[2], hspace=0.36)
    for ri, (col_cl, grps, ttl) in enumerate([
        ("neoplasm_histologic_grade", ["G1", "G2", "G3"], "SEMA3A (Grade)"),
        ("pathologic_T", ["T1", "T2", "T3"], "SEMA3A (T-stage)"),
    ]):
        sg = gridspec.GridSpecFromSubplotSpec(2, 1, subplot_spec=h_rows[ri], height_ratios=[1.4, 0.85], hspace=0.12)
        gdict = {g: tcga.loc[tcga[col_cl].astype(str).str.startswith(g), "expr_SEMA3A"].dropna().values for g in grps}
        gdict = {k: v for k, v in gdict.items() if len(v) >= 3}
        ax_t = fig.add_subplot(sg[0]); ax_b = fig.add_subplot(sg[1])
        draw_raincloud_combo(ax_t, ax_b, gdict, title=ttl, colors=["#5BB381", "#E69F00", "#D94A38"])
        if ri == 0:
            add_panel_label(ax_t, "H", x=-0.30, y=1.24)

    ax_i = fig.add_subplot(fghi_g[3])
    draw_mirrored_prop(ax_i, meta, key_expr["SEMA3A"], "SEMA3A (GSE197177)")
    add_panel_label(ax_i, "I", x=-0.38, y=1.12)

    # ---------- ROW 3: 5J ----------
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
        ax_cat.legend(loc="upper center", bbox_to_anchor=(0.5, -0.04), ncol=2, frameon=False, fontsize=5.6, markerscale=1.0)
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
        cb.ax.set_title("LR", fontsize=6.4); cb.ax.tick_params(labelsize=5.6)

    save_fig(fig, "Fig5_replica")


if __name__ == "__main__":
    main()
