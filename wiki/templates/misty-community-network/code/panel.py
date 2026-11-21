import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch, Polygon
from scipy.spatial import ConvexHull
import networkx as nx

def render_panel(fig, tables, style):
    df = tables["importances"].copy()
    view = style.get("view", "para.10")
    if "view" in df.columns and view in df["view"].unique():
        sub = df[df["view"] == view].copy()
    else:
        sub = df.groupby(["Predictor", "Target"], as_index=False)["Importance"].mean()
    sub = sub[sub["Predictor"] != sub["Target"]].copy()
    thr = float(style.get("min_importance", 0.6))
    edges = sub[sub["Importance"] >= thr].sort_values("Importance", ascending=False).head(int(style.get("max_edges", 36)))
    if len(edges) < 5:
        edges = sub.sort_values("Importance", ascending=False).head(25)

    G = nx.DiGraph()
    for _, r in edges.iterrows():
        G.add_edge(str(r["Predictor"]), str(r["Target"]), weight=float(r["Importance"]))
    undir = G.to_undirected()
    comms = list(nx.community.greedy_modularity_communities(undir, weight="weight"))
    node_comm = {}
    for ci, cset in enumerate(comms):
        for n in cset:
            node_comm[n] = ci

    pos = nx.spring_layout(undir, seed=42, k=2.1 / np.sqrt(max(len(G), 1)), iterations=160)
    # Repel any overly close nodes so labels never collide
    nodes_list = list(G.nodes())
    for _ in range(40):
        for i in range(len(nodes_list)):
            for j in range(i + 1, len(nodes_list)):
                u, v = nodes_list[i], nodes_list[j]
                diff = pos[u] - pos[v]
                dist = np.hypot(diff[0], diff[1]) + 1e-6
                if dist < 0.34:
                    push = (0.34 - dist) * 0.35 * (diff / dist)
                    pos[u] = pos[u] + push
                    pos[v] = pos[v] - push
    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.05, 0.06, 0.90, 0.84])
    ax.set_facecolor("white")

    pal = ["#3b7ddd", "#e05a47", "#2aa876", "#e69f00", "#8e6bbf", "#0099b4"]
    # Draw community soft convex hulls
    for ci, cset in enumerate(comms):
        pts = np.array([pos[n] for n in cset])
        if len(pts) >= 3:
            hull = ConvexHull(pts)
            hpts = pts[hull.vertices]
            center = hpts.mean(axis=0)
            expanded = center + (hpts - center) * 1.24
            poly = Polygon(expanded, closed=True, facecolor=pal[ci % len(pal)], alpha=0.12, edgecolor=pal[ci % len(pal)], lw=1.0, ls="--", zorder=1)
            ax.add_patch(poly)

    wvals = np.array([d["weight"] for _, _, d in G.edges(data=True)])
    wmin, wmax = float(wvals.min()), float(wvals.max()) + 1e-9
    for u, v, d in G.edges(data=True):
        wn = (d["weight"] - wmin) / (wmax - wmin)
        arr = FancyArrowPatch(pos[u], pos[v], connectionstyle="arc3,rad=0.14",
                              arrowstyle="-|>", mutation_scale=9 + 5 * wn,
                              lw=0.7 + 2.4 * wn, color="#556070", alpha=0.35 + 0.50 * wn, zorder=2, shrinkA=14, shrinkB=14)
        ax.add_patch(arr)

    deg = dict(G.degree(weight="weight"))
    for n in G.nodes():
        ci = node_comm.get(n, 0)
        sz = 220 + 28 * deg.get(n, 1.0)
        ax.scatter(pos[n][0], pos[n][1], s=sz, color=pal[ci % len(pal)], edgecolors="white", linewidths=1.5, zorder=4)
        ax.text(pos[n][0], pos[n][1] - 0.11, n.replace("_", " "), ha="center", va="top",
                fontsize=7.6, fontweight="bold", color="#1f2430",
                bbox=dict(boxstyle="round,pad=0.15", fc="white", ec="none", alpha=0.78), zorder=5)

    ax.set_title(style.get("title", "MISTy Paraview Spatial Community Network"), fontsize=11, fontweight="bold", pad=8)
    ax.axis("off")
    xs = [p[0] for p in pos.values()]; ys = [p[1] for p in pos.values()]
    ax.set_xlim(min(xs) - 0.35, max(xs) + 0.35)
    ax.set_ylim(min(ys) - 0.35, max(ys) + 0.30)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
