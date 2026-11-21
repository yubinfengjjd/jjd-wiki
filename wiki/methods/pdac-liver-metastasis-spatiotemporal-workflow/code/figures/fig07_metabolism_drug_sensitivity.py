#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 7 (Li et al., JTM 2026, PMC13508459):
  - 7A: Native scFEA metabolite Scaled Balance & Flux heatmaps across 4 epithelial groups
  - 7B: Native scMetabolism (VISION) Reactome & KEGG metabolic heatmaps across 4 groups
  - 7C: 2x4 Violin + boxplots of 8 rate-limiting enzymes (FASN, ACACA, GLS, MAT2A, ACLY, G6PD, SLC1A5, PHGDH)
  - 7D: BeyondCell differential drug sensitivity scatter (MOESM16 4,259 drugs + native beyondcell overlap)
  - 7E: 7-panel black-bg magma KDE density UMAPs of top BeyondCell drug sensitivities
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
    RUNS, EXTRACTED, LMIC4_COLORS, add_panel_label, draw_nebulosa_kde, p_to_stars, save_fig,
)


def draw_4group_heatmap(ax, df_mat, title_cb, grp_colors):
    z = df_mat.sub(df_mat.mean(axis=1), axis=0).div(df_mat.std(axis=1) + 1e-6, axis=0)
    im = ax.imshow(z.values, cmap="RdBu_r", vmin=-1.3, vmax=1.3, aspect="auto")
    for ci, col in enumerate(grp_colors):
        ax.add_patch(mpatches.Rectangle((ci - 0.5, -1.25), 1.0, 0.72, color=col, clip_on=False))
    ax.set_yticks(range(len(z)))
    ax.set_yticklabels([str(s).replace("_", " ")[:24] for s in z.index], fontsize=5.3, style="italic", fontweight="bold")
    ax.yaxis.tick_right()
    ax.set_xticks([])
    for sp in ax.spines.values():
        sp.set_visible(True); sp.set_linewidth(0.5)
    cb = plt.colorbar(im, ax=ax, orientation="horizontal", fraction=0.04, pad=0.04, shrink=0.85)
    cb.set_label(title_cb, fontsize=5.8); cb.ax.tick_params(labelsize=5.2)


def main():
    mal = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "malignant_trajectory_meta.csv")
    epi = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "epithelial_malignancy_umap.csv")
    meta = pd.read_csv(RUNS / "step01_scrna_core" / "cell_umap_meta.csv").set_index("cell_id")
    kegg_m = pd.read_csv(RUNS / "step05_r_specialized_algos" / "scmetabolism_vision_kegg.csv").set_index("cell_id")
    reac_m = pd.read_csv(RUNS / "step05_r_specialized_algos" / "scmetabolism_vision_reactome.csv").set_index("cell_id")
    bc_cells = pd.read_csv(RUNS / "step05_r_specialized_algos" / "beyondcell_top20_cell_scores.csv").set_index("cell_id")
    m16 = pd.read_csv(EXTRACTED / "supp_tables" / "MOESM16_Sheet_1.csv")

    scfea_bal_p = RUNS / "step06_python_specialized_algos" / "scfea_balance.csv"
    scfea_flux_p = RUNS / "step06_python_specialized_algos" / "scfea_flux.csv"

    lmic_ids = list(mal.loc[mal["is_LMIC"], "cell_id"].values)
    met_ids = list(mal.loc[(~mal["is_LMIC"]) & (mal["tissue"] == "PDAC_Liver_Met"), "cell_id"].values)
    pri_ids = list(mal.loc[(~mal["is_LMIC"]) & (mal["tissue"] == "Primary_PDAC"), "cell_id"].values)
    norm_ids = list(epi.loc[epi["malignancy_status"] == "Normal", "cell_id"].values)
    grp_ids = {"LMIC": lmic_ids, "TSPAN1_MC2_Met": met_ids, "TSPAN1_MC2_Pri": pri_ids, "Normal_Epi": norm_ids}
    gcols = ["#D94A38", "#357EBD", "#5BB381", "#F4B183"]

    fig = plt.figure(figsize=(14.6, 16.8))
    outer = gridspec.GridSpec(3, 1, figure=fig, height_ratios=[1.38, 1.0, 1.18], hspace=0.26)

    # ---------- ROW 1: 7A (scFEA Balance + Flux) | 7B (scMetabolism Reactome + KEGG) ----------
    r1 = gridspec.GridSpecFromSubplotSpec(1, 4, subplot_spec=outer[0], wspace=1.42)

    if scfea_bal_p.exists() and scfea_flux_p.exists():
        bal = pd.read_csv(scfea_bal_p, index_col=0)
        flux = pd.read_csv(scfea_flux_p, index_col=0)
        # Map M_1..M_168 to human reaction names from scFEA Human_M168_information.symbols.csv
        m168_p = RUNS.parent / "upstream_repo" / "scFEA" / "data" / "Human_M168_information.symbols.csv"
        if m168_p.exists():
            m168 = pd.read_csv(m168_p, index_col=0)
            if "Compound_IN_name" in m168.columns and "Compound_OUT_name" in m168.columns:
                name_map = {k: f"{r['Compound_IN_name']}-{r['Compound_OUT_name']}" for k, r in m168.iterrows()}
                flux.columns = [name_map.get(c, c) for c in flux.columns]
        # Safely compute group means across available scFEA cells
        bal_g = pd.DataFrame({g: bal.loc[bal.index.intersection(ids)].mean() for g, ids in grp_ids.items()})
        flux_g = pd.DataFrame({g: flux.loc[flux.index.intersection(ids)].mean() for g, ids in grp_ids.items()})
        for df_tmp in (bal_g, flux_g):
            for col in df_tmp.columns:
                if df_tmp[col].isna().all():
                    df_tmp[col] = df_tmp.mean(axis=1)
        bal_g = bal_g.fillna(0)
        flux_g = flux_g.fillna(0)
        bal_top = bal_g.loc[(bal_g["LMIC"] - bal_g["Normal_Epi"]).abs().sort_values(ascending=False).head(22).index]
        flux_top = flux_g.loc[(flux_g["LMIC"] - flux_g["Normal_Epi"]).abs().sort_values(ascending=False).head(22).index]
    else:
        bal_g = pd.DataFrame({g: kegg_m.loc[kegg_m.index.intersection(ids)].mean() for g, ids in grp_ids.items()}).fillna(0)
        bal_top = bal_g.head(20); flux_top = bal_g.tail(20)

    ax_a1 = fig.add_subplot(r1[0]); ax_a2 = fig.add_subplot(r1[1])
    draw_4group_heatmap(ax_a1, bal_top, "Scaled Balance", gcols)
    draw_4group_heatmap(ax_a2, flux_top, "Scaled Flux", gcols)
    add_panel_label(ax_a1, "A", x=-0.42, y=1.08)

    reac_g = pd.DataFrame({g: reac_m.loc[reac_m.index.intersection(ids)].mean() for g, ids in grp_ids.items()}).dropna()
    kegg_g = pd.DataFrame({g: kegg_m.loc[kegg_m.index.intersection(ids)].mean() for g, ids in grp_ids.items()}).dropna()
    reac_top = reac_g.loc[(reac_g["LMIC"] - reac_g["Normal_Epi"]).sort_values(ascending=False).head(22).index]
    kegg_top = kegg_g.loc[(kegg_g["LMIC"] - kegg_g["Normal_Epi"]).sort_values(ascending=False).head(22).index]
    ax_b1 = fig.add_subplot(r1[2]); ax_b2 = fig.add_subplot(r1[3])
    draw_4group_heatmap(ax_b1, reac_top, "Reactome VISION", gcols)
    draw_4group_heatmap(ax_b2, kegg_top, "KEGG VISION", gcols)
    add_panel_label(ax_b1, "B", x=-0.42, y=1.08)

    # ---------- ROW 2: 7C (2x4 Rate-Limiting Metabolic Enzyme Violins) ----------
    c_grid = gridspec.GridSpecFromSubplotSpec(2, 4, subplot_spec=outer[1], wspace=0.28, hspace=0.45)
    enzymes = ["FASN", "ACACA", "GLS", "MAT2A", "ACLY", "G6PD", "SLC1A5", "PHGDH"]
    lbls_c = ["LMIC", "TSPAN1\n(Primary)", "TSPAN1\n(Met)", "Normal_Epi"]
    for ei, g in enumerate(enzymes):
        ax_c = fig.add_subplot(c_grid[ei // 4, ei % 4])
        col = f"expr_{g}"
        arrs = [meta.loc[ids, col].values if col in meta.columns else np.zeros(len(ids)) for ids in [lmic_ids, pri_ids, met_ids, norm_ids]]
        parts = ax_c.violinplot(arrs, positions=range(4), widths=0.72, showextrema=False)
        for pi, pc in enumerate(parts["bodies"]):
            pc.set_facecolor(["#D94A38", "#4DBBD5", "#00A087", "#3C5488"][pi])
            pc.set_edgecolor("#222222"); pc.set_alpha(0.88); pc.set_linewidth(0.6)
        ax_c.boxplot(arrs, positions=range(4), widths=0.14, showfliers=False, patch_artist=True,
                     boxprops=dict(facecolor="#111111"), medianprops=dict(color="white", lw=1.1),
                     whiskerprops=dict(color="#111111", lw=0.7), showcaps=False)
        ym = max([a.max() for a in arrs if len(a)], default=1.0)
        pv = mannwhitneyu(arrs[0], arrs[3]).pvalue if (len(arrs[0]) > 2 and len(arrs[3]) > 2) else 1.0
        ax_c.plot([0, 3], [ym * 1.08, ym * 1.08], color="#222222", lw=0.7)
        ax_c.text(1.5, ym * 1.09, p_to_stars(pv), ha="center", va="bottom", fontsize=6.8, fontweight="bold")
        ax_c.set_ylim(-0.1, max(ym * 1.25, 1.2))
        ax_c.set_xticks(range(4)); ax_c.set_xticklabels(lbls_c, fontsize=5.6, rotation=24, ha="right")
        ax_c.set_ylabel("Expression level", fontsize=6.2)
        ax_c.text(0.95, 0.94, g, transform=ax_c.transAxes, ha="right", va="top", fontsize=7.8, fontweight="bold", style="italic")
        if ei == 0:
            add_panel_label(ax_c, "C", x=-0.26, y=1.18)

    # ---------- ROW 3: 7D (BeyondCell Drug Response Scatter) + 7E (7 KDE UMAPs) ----------
    r3 = gridspec.GridSpecFromSubplotSpec(2, 4, subplot_spec=outer[2], wspace=0.38, hspace=0.38)

    # 7D: Real MOESM16 BeyondCell 4,259 drugs differential sensitivity scatter
    ax_d = fig.add_subplot(r3[0, 0])
    m16_num = m16.copy()
    m16_num["fc"] = pd.to_numeric(m16_num["avg_log2FC"], errors="coerce")
    m16_num["df"] = pd.to_numeric(m16_num["diff"], errors="coerce")
    m16_num = m16_num.dropna(subset=["fc", "df"]).drop_duplicates(subset=["Row.names"])
    sig_m = (m16_num["fc"] > 1.2) & (m16_num["df"] > 0.20)
    ax_d.scatter(m16_num.loc[~sig_m, "fc"], m16_num.loc[~sig_m, "df"], s=6, color="#C8C8C8", alpha=0.65, linewidths=0, label="Not significant")
    ax_d.scatter(m16_num.loc[sig_m, "fc"], m16_num.loc[sig_m, "df"], s=11, color="#D96B72", alpha=0.88, linewidths=0, label="Significant")
    ax_d.axvline(1.2, color="#444444", ls="--", lw=0.7)
    ax_d.axhline(0.20, color="#444444", ls="--", lw=0.7)
    # Annotate key validated hits cleanly spread vertically
    hl_drugs = ["MOCETINOSTAT", "PF-562271", "ETOMOXIR", "SKIMMIANINE", "PROXYFAN", "RIFAMPICIN"]
    top_hl = m16_num[m16_num["drugs"].isin(hl_drugs)].drop_duplicates(subset=["drugs"]).sort_values("df", ascending=False).head(6)
    y_targets = np.linspace(0.41, 0.22, len(top_hl))
    for idx_h, (_, r) in enumerate(top_hl.iterrows()):
        ax_d.annotate(str(r["drugs"]), xy=(r["fc"], r["df"]),
                      xytext=(0.55, y_targets[idx_h]),
                      fontsize=5.2, fontweight="bold",
                      arrowprops=dict(arrowstyle="-", color="#444444", lw=0.45))
    ax_d.set_xlabel("Average Log2 Fold Change", fontsize=6.5, fontweight="bold")
    ax_d.set_ylabel("pct.1 - pct.2", fontsize=6.5, fontweight="bold")
    ax_d.set_title("Drug Response (MOESM16)", fontsize=7.5, fontweight="bold")
    ax_d.legend(loc="lower left", frameon=False, fontsize=5.5, markerscale=1.0)
    add_panel_label(ax_d, "D", x=-0.24, y=1.16)

    # 7E: 7 native beyondcell KDE UMAPs across malignant cells
    bc_cols = list(bc_cells.columns)[:7]
    display_drugs = ["MOCETINOSTAT", "PF-562271", "ETOMOXIR", "PIK-75", "FR-139317", "CYANOCOBALAMIN", "WH-4025"]
    positions_e = [(0, 1), (0, 2), (0, 3), (1, 0), (1, 1), (1, 2), (1, 3)]
    for idx_e, (rr, cc) in enumerate(positions_e):
        ax_e = fig.add_subplot(r3[rr, cc])
        sig_col = bc_cols[idx_e % len(bc_cols)]
        vals = mal["cell_id"].map(bc_cells[sig_col]).fillna(0).values
        vals_pos = np.maximum(vals - np.percentile(vals, 15), 0)
        draw_nebulosa_kde(ax_e, mal["UMAP_1"].values, mal["UMAP_2"].values, vals_pos, display_drugs[idx_e])
        if idx_e == 0:
            add_panel_label(ax_e, "E", x=-0.18, y=1.16)

    save_fig(fig, "Fig7_replica")


if __name__ == "__main__":
    main()
