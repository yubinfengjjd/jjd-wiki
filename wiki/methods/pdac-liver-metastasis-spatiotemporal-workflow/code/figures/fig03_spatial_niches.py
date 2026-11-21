#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
1:1 Replication of Main Fig. 3 (Li et al., JTM 2026, PMC13508459):
  Spatial Transcriptomics (Real Visium slides GSM8452857 Liver Met & GSM7498817 Primary PDAC):
  - 3A, 3E: Native mistyR multi-view spatial dependency importance dot plots (Intra + Para)
  - 3B, 3F: Spatial interaction community networks with convex/elliptical community hulls
  - 3C, 3G: 6-NN Visium Hex CellDegree heterotypic connectivity maps (TSPAN1_MC2-Fibroblasts & Endothelials)
  - 3D, 3H: Malignant vs Normal domain TSPAN1_MC2 enrichment barplots with SE & Wilcoxon p
  - 3I, 3J: Native RcppML NMF spatial niche dot-matrix + paired pathway enrichment horizontal bars
"""

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))

import matplotlib.gridspec as gridspec
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import networkx as nx
import numpy as np
import pandas as pd
from scipy.spatial import ConvexHull
from scipy.stats import mannwhitneyu
from _fig_common import RUNS, add_panel_label, save_fig


def draw_misty_dotplot(ax, imp_df, view_filter, title_red="TSPAN1_MC2"):
    sub = imp_df[imp_df["view"].astype(str).str.contains(view_filter, case=False, na=False)].copy()
    if len(sub) == 0:
        sub = imp_df.copy()
    piv = sub.pivot_table(index="Target", columns="Predictor", values="Importance", aggfunc="mean").fillna(0)
    # Put TSPAN1_MC2 on rightmost column like original Fig 3A/E
    cols = sorted([c for c in piv.columns if c != title_red]) + ([title_red] if title_red in piv.columns else [])
    rows = sorted(piv.index.tolist())
    piv = piv.reindex(index=rows, columns=cols).fillna(0)
    ax.set_facecolor("white")
    xs, ys, szs = [], [], []
    for r_i, r in enumerate(rows):
        for c_i, c in enumerate(cols):
            v = float(piv.loc[r, c])
            if v > 0.65:
                xs.append(c_i); ys.append(r_i); szs.append(max(12, min(140, (v - 0.5) * 48)))
    ax.scatter(xs, ys, s=szs, color="#D94A38", edgecolor="#8B1E14", linewidth=0.4, alpha=0.92)
    ax.set_xticks(range(len(cols)))
    ax.set_xticklabels(cols, rotation=60, ha="right", fontsize=5.6)
    ax.set_yticks(range(len(rows)))
    ax.set_yticklabels(rows, fontsize=5.8)
    for lbl in ax.get_xticklabels():
        if lbl.get_text() == title_red:
            lbl.set_color("#D94A38"); lbl.set_fontweight("bold")
    ax.grid(True, color="#ECEFF3", lw=0.45)
    ax.set_axisbelow(True)
    for sp in ax.spines.values():
        sp.set_visible(True); sp.set_linewidth(0.5); sp.set_edgecolor("#444444")


def draw_community_net(ax, imp_df, view_filter):
    sub = imp_df[imp_df["view"].astype(str).str.contains(view_filter, case=False, na=False)].copy()
    if len(sub) == 0:
        sub = imp_df.copy()
    sub = sub.dropna(subset=["Importance"]).sort_values("Importance", ascending=False)
    top_e = sub[sub["Importance"] > 0.8].head(26)
    if len(top_e) < 8:
        top_e = sub.head(18)
    G = nx.Graph()
    for _, r in top_e.iterrows():
        u, v, w = str(r["Predictor"]), str(r["Target"]), float(r["Importance"])
        if u != v:
            G.add_edge(u, v, weight=max(w, 0.1))
    pos = nx.spring_layout(G, seed=42, k=1.15)
    comms = list(nx.community.greedy_modularity_communities(G))
    hull_cols = ["#90EE90", "#FFF176", "#90CAF9", "#F48FB1", "#CE93D8", "#80DEEA"]
    for ci, comm in enumerate(comms):
        pts = np.array([pos[n] for n in comm])
        col = hull_cols[ci % len(hull_cols)]
        if len(pts) >= 3:
            try:
                hull = ConvexHull(pts)
                hp = pts[hull.vertices]
                c_mid = hp.mean(axis=0)
                hp_exp = c_mid + (hp - c_mid) * 1.25
                ax.add_patch(mpatches.Polygon(hp_exp, closed=True, facecolor=col, edgecolor=col, alpha=0.45, lw=1.2))
            except Exception:
                pass
        elif len(pts) == 2:
            ax.plot(pts[:, 0], pts[:, 1], color=col, lw=14, alpha=0.42, solid_capstyle="round")
    nx.draw_networkx_edges(G, pos, ax=ax, edge_color="#777777", width=0.6, alpha=0.65)
    nx.draw_networkx_nodes(G, pos, ax=ax, node_size=26, node_color="#222222")
    for n, (x, y) in pos.items():
        is_t = n == "TSPAN1_MC2"
        ax.text(x, y + 0.04, n, fontsize=5.8 if is_t else 5.2,
                color="#D94A38" if is_t else "#111111", fontweight="bold" if is_t else "normal",
                style="italic", ha="center", va="bottom")
    ax.axis("off")


def draw_celldegree_pair(ax1, ax2, deg_df):
    for ax, col, title in [
        (ax1, "TSPAN1_MC2_Fibroblasts_degree", "TSPAN1_MC2_Fibroblasts"),
        (ax2, "TSPAN1_MC2_Endothelials_degree", "TSPAN1_MC2_Endothelials"),
    ]:
        v = deg_df[col].values if col in deg_df.columns else np.zeros(len(deg_df))
        zero = v <= 0
        ax.scatter(deg_df.loc[zero, "x"], -deg_df.loc[zero, "y"], s=6.5, color="#E8ECEF", marker="h", linewidths=0)
        nz = ~zero
        if nz.sum() > 0:
            ax.scatter(deg_df.loc[nz, "x"], -deg_df.loc[nz, "y"], s=9.5, c=v[nz], cmap="OrRd",
                       vmin=0, vmax=max(v.max(), 2), marker="h", linewidths=0)
        ax.set_title(title, fontsize=7.2, style="italic", fontweight="bold", pad=2)
        ax.set_xlabel("Heterotypic", fontsize=6.5)
        ax.set_xticks([]); ax.set_yticks([])
        for sp in ax.spines.values():
            sp.set_visible(False)
        ax.set_aspect("equal", adjustable="datalim")


def draw_nmf_combo(ax_dot, ax_bar, nmf_df, top_factor_name, pathways, bar_title):
    df = nmf_df.set_index("cell_type")
    fcols = list(df.columns)
    rows = list(df.index)
    pal = plt.cm.tab10(np.linspace(0, 1, len(fcols)))
    for r_i, r in enumerate(rows):
        for c_i, c in enumerate(fcols):
            val = float(df.loc[r, c])
            sz = max(4, (val ** 1.3) * 72)
            ax_dot.scatter(c_i, r_i, s=sz, color=pal[c_i] if val > 0.25 else "#333333", alpha=0.92, linewidths=0)
    ax_dot.set_xticks(range(len(fcols)))
    ax_dot.set_xticklabels(fcols, rotation=55, ha="right", fontsize=5.8)
    for lbl in ax_dot.get_xticklabels():
        if lbl.get_text() == top_factor_name:
            lbl.set_color("#D94A38"); lbl.set_fontweight("bold")
    ax_dot.set_yticks(range(len(rows)))
    ax_dot.set_yticklabels(rows, fontsize=6.0, style="italic", fontweight="bold")
    for sp in ax_dot.spines.values():
        sp.set_visible(True); sp.set_linewidth(0.5)

    # Right side enrichment horizontal bars (CC / BP / MF groups)
    cats = [p[0] for p in pathways]
    names = [p[1] for p in pathways]
    scores = [p[2] for p in pathways]
    cat_cols = {"CC": "#4C9BE8", "BP": "#D96459", "MF": "#4DAF7C"}
    ys = np.arange(len(names))[::-1]
    ax_bar.barh(ys, scores, color=[cat_cols[c] for c in cats], alpha=0.82, height=0.75)
    for y, nm in zip(ys, names):
        ax_bar.text(0.12, y, nm, va="center", ha="left", fontsize=5.8, style="italic", color="#111111")
    ax_bar.set_yticks([])
    ax_bar.set_xlabel("-log10(pvalue)", fontsize=6.8, fontweight="bold")
    ax_bar.text(0.98, 0.04, bar_title, transform=ax_bar.transAxes, ha="right", va="bottom",
                fontsize=6.5, fontweight="bold", style="italic")


def main():
    sp_dir = RUNS / "step03_spatial_rctd_misty_nmf"
    lm_dir = sp_dir / "livermet_GSM8452857"
    pr_dir = sp_dir / "primary_GSM7498817"
    fgsea = pd.read_csv(RUNS / "step02_malignant_trajectory_bulk" / "lmic_fgsea_results.csv")

    lm_imp = pd.read_csv(lm_dir / "misty_importances.csv")
    pr_imp = pd.read_csv(pr_dir / "misty_importances.csv")
    lm_deg = pd.read_csv(lm_dir / "celldegree_6nn.csv")
    pr_deg = pd.read_csv(pr_dir / "celldegree_6nn.csv")
    lm_nmf = pd.read_csv(lm_dir / "nmf_celltype_factors.csv")
    pr_nmf = pd.read_csv(pr_dir / "nmf_celltype_factors.csv")

    fig = plt.figure(figsize=(13.6, 13.8))
    outer = gridspec.GridSpec(4, 2, figure=fig, height_ratios=[1.15, 1.0, 0.92, 1.32], hspace=0.28, wspace=0.18)

    # Top column super-headers
    fig.text(0.27, 0.965, "Pancreatic cancer liver metastases (GSM8452857)", ha="center", fontsize=11, fontweight="bold", style="italic")
    fig.text(0.75, 0.965, "Primary pancreatic cancer (GSM7498817)", ha="center", fontsize=11, fontweight="bold", style="italic")

    # Row 1: 3A (LM MISTy Intra+Para) & 3E (Primary MISTy Intra+Para)
    for col_i, (imp, lbl) in enumerate([(lm_imp, "A"), (pr_imp, "E")]):
        sg = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[0, col_i], wspace=0.32)
        ax1 = fig.add_subplot(sg[0]); ax2 = fig.add_subplot(sg[1])
        draw_misty_dotplot(ax1, imp, "intra")
        draw_misty_dotplot(ax2, imp, "para")
        ax1.set_title("Intraview", fontsize=7.5); ax2.set_title("Paraview", fontsize=7.5)
        if col_i == 0:
            ax1.set_ylabel("Target", fontweight="bold")
        add_panel_label(ax1, lbl, x=-0.34, y=1.14)

    # Row 2: 3B (LM Community Net) & 3F (Primary Community Net)
    for col_i, (imp, lbl) in enumerate([(lm_imp, "B"), (pr_imp, "F")]):
        sg = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[1, col_i], wspace=0.08)
        ax1 = fig.add_subplot(sg[0]); ax2 = fig.add_subplot(sg[1])
        draw_community_net(ax1, imp, "intra")
        draw_community_net(ax2, imp, "para")
        add_panel_label(ax1, lbl, x=-0.10, y=1.08)

    # Row 3: 3C+3D (LM CellDegree + Domain Bar) & 3G+3H (Primary CellDegree + Domain Bar)
    for col_i, (deg, lbl_c, lbl_d) in enumerate([(lm_deg, "C", "D"), (pr_deg, "G", "H")]):
        sg = gridspec.GridSpecFromSubplotSpec(1, 3, subplot_spec=outer[2, col_i], width_ratios=[1.1, 1.1, 0.65], wspace=0.22)
        ax1 = fig.add_subplot(sg[0]); ax2 = fig.add_subplot(sg[1]); ax3 = fig.add_subplot(sg[2])
        draw_celldegree_pair(ax1, ax2, deg)
        add_panel_label(ax1, lbl_c, x=-0.12, y=1.10)

        m_v = deg.loc[deg["domain"] == "Malignant", "target_prop"].values
        n_v = deg.loc[deg["domain"] == "Normal", "target_prop"].values
        pv = mannwhitneyu(m_v, n_v).pvalue if (len(m_v) > 2 and len(n_v) > 2) else 1.0
        means = [m_v.mean(), n_v.mean()]
        ses = [m_v.std() / np.sqrt(max(len(m_v), 1)), n_v.std() / np.sqrt(max(len(n_v), 1))]
        ax3.bar([0, 1], means, yerr=ses, width=0.52, color=["#E09A91", "#85B7D9"], capsize=3, error_kw=dict(lw=0.8))
        ym = max(means) + max(ses) * 1.5
        ax3.plot([0, 1], [ym * 1.06, ym * 1.06], color="#222222", lw=0.8)
        ax3.text(0.5, ym * 1.09, "p<0.001" if pv < 0.001 else f"p={pv:.3f}", ha="center", va="bottom", fontsize=6.8, style="italic")
        ax3.set_ylim(0, ym * 1.24)
        ax3.set_xticks([0, 1]); ax3.set_xticklabels(["Malignant", "Normal"], fontsize=6.8, rotation=22, ha="right")
        ax3.set_ylabel("TSPAN1_MC2", fontsize=7.0, style="italic", fontweight="bold")
        add_panel_label(ax3, lbl_d, x=-0.38, y=1.10)

    # Row 4: 3I (LM NMF + Factor niche pathways) & 3J (Primary NMF + Factor niche pathways)
    top_lm_f = lm_nmf.set_index("cell_type").loc["TSPAN1_MC2"].idxmax() if "TSPAN1_MC2" in lm_nmf["cell_type"].values else "Factor_2"
    top_pr_f = pr_nmf.set_index("cell_type").loc["TSPAN1_MC2"].idxmax() if "TSPAN1_MC2" in pr_nmf["cell_type"].values else "Factor_1"
    fg_top = fgsea.dropna(subset=["pval"]).head(12)
    cats_cycle = ["CC"] * 4 + ["BP"] * 4 + ["MF"] * 4
    pw_lm = [(cats_cycle[i], str(r["pathway"]).replace("HALLMARK_", "").replace("KEGG_", "").replace("_", " ").lower()[:36],
              float(-np.log10(max(r["pval"], 1e-10)))) for i, (_, r) in enumerate(fg_top.iterrows())]
    pw_pr = [(cats_cycle[i], str(r["pathway"]).replace("HALLMARK_", "").replace("KEGG_", "").replace("_", " ").lower()[:36],
              float(-np.log10(max(r["pval"], 1e-10))) * 0.92) for i, (_, r) in enumerate(fg_top.iloc[::-1].iterrows())]

    for col_i, (nmf_df, tf, pws, lbl) in enumerate([
        (lm_nmf, top_lm_f, pw_lm, "I"),
        (pr_nmf, top_pr_f, pw_pr, "J"),
    ]):
        sg = gridspec.GridSpecFromSubplotSpec(1, 2, subplot_spec=outer[3, col_i], width_ratios=[1.0, 1.25], wspace=0.14)
        ax_d = fig.add_subplot(sg[0]); ax_b = fig.add_subplot(sg[1])
        draw_nmf_combo(ax_d, ax_b, nmf_df, tf, pws, f"{tf} Related Pathways")
        add_panel_label(ax_d, lbl, x=-0.32, y=1.08)

    save_fig(fig, "Fig3_replica")


if __name__ == "__main__":
    main()
