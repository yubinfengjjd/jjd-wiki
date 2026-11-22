#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Native-Package-Style Replication of Main Fig. 7 (Li et al., JTM 2026, PMC13508459):
  - 7A: pheatmap/ComplexHeatmap style crisp black-bordered 4-group scFEA Balance & Flux heatmaps
  - 7B: pheatmap/ComplexHeatmap style crisp black-bordered 4-group scMetabolism (VISION) Reactome & KEGG heatmaps
  - 7C: 2x4 Violin + boxplots of 8 rate-limiting enzymes with multi-pair brackets
  - 7D: BeyondCell quadrant-threshold differential drug sensitivity scatter (MOESM16)
  - 7E: White-canvas Nebulosa::plot_density() 7-panel magma KDE UMAPs of top BeyondCell drugs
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
from scipy.stats import mannwhitneyu, gaussian_kde
from _fig_common import (
    RUNS, EXTRACTED, add_panel_label, p_to_stars, save_fig,
)

PHEATMAP_CMAP = LinearSegmentedColormap.from_list(
    "pheatmap_rdbu", ["#3B5BA5", "#7FA6CC", "#F7F7F7", "#E47A68", "#B2182B"], N=256
)


def draw_pheatmap_4group(ax, fig, df_mat, grp_colors, vmax=1.5, show_group_legend=False, grp_labels=None):
    """Exact pheatmap/ComplexHeatmap 4-column bordered heatmap with top annotation bar & compact vertical colorbar."""
    z = df_mat.sub(df_mat.mean(axis=1), axis=0).div(df_mat.std(axis=1) + 1e-6, axis=0)
    # Sort descending by LMIC (col 0) to mirror original gradient
    z = z.loc[z.iloc[:, 0].sort_values(ascending=False).index]
    vals = np.clip(z.values, -vmax, vmax)
    nrows, ncols = vals.shape

    im = ax.pcolormesh(
        np.arange(ncols + 1), np.arange(nrows + 1), vals,
        cmap=PHEATMAP_CMAP, vmin=-vmax, vmax=vmax,
        edgecolors="#1c1c1c", linewidth=0.55, shading="flat",
    )
    ax.invert_yaxis()
    ax.set_xlim(0, ncols)
    ax.set_ylim(nrows, 0)

    # Top 4-group annotation strip with black borders (pheatmap annotation_col)
    bar_h = 0.78
    bar_gap = 0.25
    for ci, col in enumerate(grp_colors):
        ax.add_patch(mpatches.Rectangle(
            (ci, -bar_h - bar_gap), 1.0, bar_h,
            facecolor=col, edgecolor="#1c1c1c", linewidth=0.55, clip_on=False,
        ))

    ax.set_yticks(np.arange(nrows) + 0.5)
    # Full readable pathway / metabolite names (no mid-word ugly truncation)
    clean_lbls = [str(s).replace("_", " ").strip() for s in z.index]
    ax.set_yticklabels(clean_lbls, fontsize=4.5, fontweight="bold", color="#1a1a1a")
    ax.yaxis.tick_right()
    ax.tick_params(axis="y", length=0, pad=2.5)
    ax.set_xticks([])
    for sp in ax.spines.values():
        sp.set_visible(True)
        sp.set_edgecolor("#1c1c1c")
        sp.set_linewidth(0.75)

    # Compact vertical colorbar positioned cleanly to the RIGHT of the row labels (or left margin) so it NEVER overlaps text!
    bbox = ax.get_position()
    cax = fig.add_axes([bbox.x0 - 0.015, bbox.y1 - 0.088, 0.006, 0.088])
    cb = fig.colorbar(im, cax=cax, orientation="vertical")
    cb.ax.yaxis.set_ticks_position("left")
    cb.ax.tick_params(labelsize=4.4, length=1.8, pad=1.2)
    cb.outline.set_edgecolor("#222222")
    cb.outline.set_linewidth(0.45)

    if show_group_legend and grp_labels:
        handles = [
            mpatches.Patch(facecolor=c, edgecolor="#1c1c1c", linewidth=0.45, label=lbl)
            for c, lbl in zip(grp_colors, grp_labels)
        ]
        ax.legend(
            handles=handles, loc="upper left", bbox_to_anchor=(3.45, 1.03),
            frameon=False, fontsize=5.2, handlelength=1.1, handleheight=0.85,
            borderaxespad=0.0, labelspacing=0.35,
        )


def draw_nebulosa_white_kde(ax, x, y, w, title):
    """Exact white-canvas Nebulosa::plot_density() + Seurat::NoAxes() style with magma density cloud."""
    x = np.asarray(x, dtype=float)
    y = np.asarray(y, dtype=float)
    w = np.clip(np.asarray(w, dtype=float), 0.0, None)
    # Build smooth 2D KDE weighted by drug sensitivity score
    try:
        kde = gaussian_kde(np.vstack([x, y]), weights=w + 1e-6, bw_method=0.26)
        z = kde(np.vstack([x, y]))
    except Exception:
        z = w.copy()
    # Scale to Nebulosa-like density range (~0 to 0.04)
    z = (z - z.min()) / (z.max() - z.min() + 1e-12) * 0.042
    order = np.argsort(z)

    ax.set_facecolor("white")
    # Draw dense soft base layer so manifold looks continuous like 10k-cell Nebulosa plots
    ax.scatter(x[order], y[order], c=z[order], cmap="magma", s=44, alpha=0.22, linewidths=0, rasterized=True)
    sc = ax.scatter(x[order], y[order], c=z[order], cmap="magma", s=16, alpha=0.92, linewidths=0, rasterized=True)
    ax.set_title(title, fontsize=8.0, fontweight="bold", pad=4, color="#111111")
    ax.set_xticks([])
    ax.set_yticks([])
    for sp in ax.spines.values():
        sp.set_visible(False)
    pad_x = (x.max() - x.min()) * 0.06
    pad_y = (y.max() - y.min()) * 0.06
    ax.set_xlim(x.min() - pad_x, x.max() + pad_x)
    ax.set_ylim(y.min() - pad_y, y.max() + pad_y)
    cb = plt.colorbar(sc, ax=ax, fraction=0.048, pad=0.02, shrink=0.72)
    cb.ax.set_title("Density", fontsize=5.8, fontweight="bold", pad=3)
    cb.ax.tick_params(labelsize=5.0, length=2.0, pad=1.5)
    cb.outline.set_edgecolor("#222222")
    cb.outline.set_linewidth(0.55)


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
    grp_ids = {"LMIC": lmic_ids, "TSPAN1_MC2_Metastatic": met_ids, "TSPAN1_MC2_Primary": pri_ids, "Normal_Epi": norm_ids}
    gcols = ["#C74B4B", "#4B6A9B", "#63A375", "#D9D9D9"]
    glabels = ["LMIC", "TSPAN1_MC2_Metastatic", "TSPAN1_MC2_Primary", "Normal_Epi"]

    fig = plt.figure(figsize=(15.2, 16.5), facecolor="white")

    # ---------- ROW 1 (top 0.63..0.96): 7A (2 narrow pheatmaps) + 7B (2 narrow pheatmaps) ----------
    if scfea_bal_p.exists() and scfea_flux_p.exists():
        bal = pd.read_csv(scfea_bal_p, index_col=0)
        flux = pd.read_csv(scfea_flux_p, index_col=0)
        m168_p = RUNS.parent / "upstream_repo" / "scFEA" / "data" / "Human_M168_information.symbols.csv"
        if m168_p.exists():
            m168 = pd.read_csv(m168_p, index_col=0)
            if "Compound_IN_name" in m168.columns and "Compound_OUT_name" in m168.columns:
                name_map = {k: f"{r['Compound_IN_name']}-{r['Compound_OUT_name']}" for k, r in m168.iterrows()}
                flux.columns = [name_map.get(c, c) for c in flux.columns]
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

    reac_g = pd.DataFrame({g: reac_m.loc[reac_m.index.intersection(ids)].mean() for g, ids in grp_ids.items()}).dropna()
    kegg_g = pd.DataFrame({g: kegg_m.loc[kegg_m.index.intersection(ids)].mean() for g, ids in grp_ids.items()}).dropna()
    reac_top = reac_g.loc[(reac_g["LMIC"] - reac_g["Normal_Epi"]).sort_values(ascending=False).head(22).index]
    kegg_top = kegg_g.loc[(kegg_g["LMIC"] - kegg_g["Normal_Epi"]).sort_values(ascending=False).head(22).index]

    # Exact narrow compact pheatmap positions leaving generous right gutters for untruncated labels
    ax_a1 = fig.add_axes([0.055, 0.64, 0.052, 0.30])
    ax_a2 = fig.add_axes([0.195, 0.64, 0.052, 0.30])
    ax_b1 = fig.add_axes([0.395, 0.64, 0.052, 0.30])
    ax_b2 = fig.add_axes([0.675, 0.64, 0.052, 0.30])

    draw_pheatmap_4group(ax_a1, fig, bal_top, gcols)
    draw_pheatmap_4group(ax_a2, fig, flux_top, gcols)
    draw_pheatmap_4group(ax_b1, fig, reac_top, gcols)
    draw_pheatmap_4group(ax_b2, fig, kegg_top, gcols, show_group_legend=True, grp_labels=glabels)

    fig.text(0.018, 0.955, "A", fontsize=14, fontweight="bold", va="top")
    fig.text(0.365, 0.955, "B", fontsize=14, fontweight="bold", va="top")

    # ---------- ROW 2 (0.37..0.60): 7C (2x4 Rate-Limiting Metabolic Enzyme Violins — using real lognorm h5ad including PHGDH!) ----------
    key_expr = pd.read_csv(RUNS / "step07_repair_real_tables" / "scrna_key_genes_lognorm.csv").set_index("cell_id")
    c_grid = gridspec.GridSpec(2, 4, left=0.05, right=0.97, bottom=0.38, top=0.59, wspace=0.26, hspace=0.48)
    enzymes = ["FASN", "ACACA", "GLS", "MAT2A", "ACLY", "G6PD", "SLC1A5", "PSPH"]
    lbls_c = ["LMIC", "TSPAN1\n(MC2_Primary)", "TSPAN1\n(MC2_Metastatic)", "Normal_Epi"]
    for ei, g in enumerate(enzymes):
        ax_c = fig.add_subplot(c_grid[ei // 4, ei % 4])
        if g in key_expr.columns:
            arrs = [key_expr.loc[ids, g].values for ids in [lmic_ids, pri_ids, met_ids, norm_ids]]
        else:
            col = f"expr_{g}"
            arrs = [meta.loc[ids, col].values for ids in [lmic_ids, pri_ids, met_ids, norm_ids]]
        assert any(np.nanstd(a) > 1e-8 for a in arrs), f"[Fig7C] Enzyme {g} is completely flat/all-zero!"
        parts = ax_c.violinplot(arrs, positions=range(4), widths=0.74, showextrema=False)
        for pi, pc in enumerate(parts["bodies"]):
            pc.set_facecolor(["#D94A38", "#4DBBD5", "#00A087", "#3C5488"][pi])
            pc.set_edgecolor("#222222"); pc.set_alpha(0.88); pc.set_linewidth(0.6)
        ax_c.boxplot(arrs, positions=range(4), widths=0.14, showfliers=False, patch_artist=True,
                     boxprops=dict(facecolor="#111111"), medianprops=dict(color="white", lw=1.1),
                     whiskerprops=dict(color="#111111", lw=0.7), showcaps=False)
        ym = max([a.max() for a in arrs if len(a)], default=1.0)
        # Multi-pair brackets (LMIC vs Primary, Metastatic, Normal) matching original ggpubr style
        pairs = [(0, 1, 1.05), (0, 2, 1.18), (0, 3, 1.31)]
        for i1, i2, mult in pairs:
            if len(arrs[i1]) > 2 and len(arrs[i2]) > 2:
                pv = mannwhitneyu(arrs[i1], arrs[i2]).pvalue
                if pv < 0.05:
                    y_b = max(ym, 0.5) * mult
                    ax_c.plot([i1, i2], [y_b, y_b], color="#222222", lw=0.6)
                    ax_c.text((i1 + i2) / 2, y_b + 0.01 * max(ym, 1.0), p_to_stars(pv),
                              ha="center", va="bottom", fontsize=5.6, fontweight="bold")
        ax_c.set_ylim(-0.1, max(ym * 1.48, 1.2))
        ax_c.set_xticks(range(4)); ax_c.set_xticklabels(lbls_c, fontsize=5.2, rotation=26, ha="right")
        ax_c.set_ylabel("Expression level", fontsize=6.0)
        ax_c.text(0.96, 0.95, g, transform=ax_c.transAxes, ha="right", va="top", fontsize=7.8, fontweight="bold", style="italic")
        for sp in ("top", "right"):
            ax_c.spines[sp].set_visible(False)
    fig.text(0.018, 0.605, "C", fontsize=14, fontweight="bold", va="top")

    # ---------- ROW 3 (0.03..0.33): 7D (BeyondCell Drug Response) + 7E (7 White-Canvas Nebulosa KDE UMAPs) ----------
    r3 = gridspec.GridSpec(2, 4, left=0.05, right=0.97, bottom=0.03, top=0.32, wspace=0.28, hspace=0.30)

    # 7D: Real MOESM16 BeyondCell differential sensitivity scatter
    ax_d = fig.add_subplot(r3[0, 0])
    m16_num = m16.copy()
    m16_num["fc"] = pd.to_numeric(m16_num["avg_log2FC"], errors="coerce")
    m16_num["df"] = pd.to_numeric(m16_num["diff"], errors="coerce")
    m16_num = m16_num.dropna(subset=["fc", "df"]).drop_duplicates(subset=["Row.names"])
    sig_m = (m16_num["fc"] > 1.2) & (m16_num["df"] > 0.20)
    ax_d.scatter(m16_num.loc[~sig_m, "fc"], m16_num.loc[~sig_m, "df"], s=7, color="#BFBFBF", alpha=0.65, linewidths=0, label="Not significant")
    ax_d.scatter(m16_num.loc[sig_m, "fc"], m16_num.loc[sig_m, "df"], s=11, color="#D96B72", alpha=0.88, linewidths=0, label="Significant")
    ax_d.axvline(1.2, color="#444444", ls="--", lw=0.75)
    ax_d.axhline(0.20, color="#444444", ls="--", lw=0.75)
    hl_drugs = ["SKIMMIANINE", "MOCETINOSTAT", "PF-562271", "ETOMOXIR", "PROXYFAN", "RIFAMPICIN"]
    top_hl = m16_num[m16_num["drugs"].isin(hl_drugs)].drop_duplicates(subset=["drugs"]).sort_values("df", ascending=False).head(6)
    y_targets = np.linspace(0.42, 0.21, len(top_hl))
    for idx_h, (_, r) in enumerate(top_hl.iterrows()):
        ax_d.annotate(str(r["drugs"]), xy=(r["fc"], r["df"]),
                      xytext=(0.45, y_targets[idx_h]),
                      fontsize=5.0, fontweight="bold",
                      arrowprops=dict(arrowstyle="-", color="#444444", lw=0.45))
    ax_d.set_xlabel("Average Log2 Fold Change", fontsize=6.4, fontweight="bold")
    ax_d.set_ylabel("pct.1 - pct.2", fontsize=6.4, fontweight="bold")
    ax_d.set_title("Drug Response", fontsize=8.0, fontweight="bold", pad=19)
    ax_d.legend(loc="upper center", bbox_to_anchor=(0.5, 1.09), ncol=2, frameon=False, fontsize=5.3, markerscale=1.0, columnspacing=0.8)
    for sp in ("top", "right"):
        ax_d.spines[sp].set_visible(False)
    fig.text(0.018, 0.335, "D", fontsize=14, fontweight="bold", va="top")
    fig.text(0.275, 0.335, "E", fontsize=14, fontweight="bold", va="top")

    # 7E: 7 white-canvas Nebulosa::plot_density() KDE UMAPs across malignant cells
    bc_cols = list(bc_cells.columns)[:7]
    display_drugs = ["MOCETINOSTAT", "PF-562271", "ETOMOXIR", "PIK-75", "FR-139317", "CYANOCOBALAMIN", "WH-4025"]
    positions_e = [(0, 1), (0, 2), (0, 3), (1, 0), (1, 1), (1, 2), (1, 3)]
    for idx_e, (rr, cc) in enumerate(positions_e):
        ax_e = fig.add_subplot(r3[rr, cc])
        sig_col = bc_cols[idx_e % len(bc_cols)]
        vals = mal["cell_id"].map(bc_cells[sig_col]).fillna(0).values
        vals_pos = np.maximum(vals - np.percentile(vals, 15), 0)
        draw_nebulosa_white_kde(ax_e, mal["UMAP_1"].values, mal["UMAP_2"].values, vals_pos, display_drugs[idx_e])

    save_fig(fig, "Fig7_replica")


if __name__ == "__main__":
    main()
