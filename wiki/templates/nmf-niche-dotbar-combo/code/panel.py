import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    dot = tables["nmf_loadings"].copy()
    enr = tables["enrichment"].copy()
    piv = dot.pivot(index="cell_type", columns="factor", values="loading").fillna(0.0)
    # Row-normalize for color while keeping raw loading for size
    raw = piv.to_numpy(float)
    z = (raw - raw.mean(axis=1, keepdims=True)) / (raw.std(axis=1, keepdims=True) + 1e-8)

    fig.patch.set_facecolor("white")
    ax1 = fig.add_axes([0.15, 0.21, 0.33, 0.68])
    ny, nx = raw.shape
    xs, ys, sz, cv = [], [], [], []
    rmax = float(np.max(raw)) + 1e-9
    for i in range(ny):
        for j in range(nx):
            xs.append(j); ys.append(i)
            sz.append(16 + 170 * (raw[i, j] / rmax))
            cv.append(z[i, j])
    sc = ax1.scatter(xs, ys, s=sz, c=cv, cmap="RdBu_r", vmin=-2.0, vmax=2.0, edgecolors="#333333", linewidths=0.45)
    ax1.set_xticks(range(nx)); ax1.set_xticklabels(piv.columns, rotation=40, ha="right", fontsize=7.6)
    ax1.set_yticks(range(ny)); ax1.set_yticklabels([c.replace("_", " ") for c in piv.index], fontsize=7.5)
    ax1.set_xlim(-0.6, nx - 0.4); ax1.set_ylim(-0.6, ny - 0.4)
    ax1.invert_yaxis()
    ax1.grid(True, linestyle=":", alpha=0.35)
    ax1.set_title("NMF Spatial Niche Loadings", fontsize=10, fontweight="bold", pad=8)

    cax = fig.add_axes([0.15, 0.08, 0.33, 0.024])
    cb = fig.colorbar(sc, cax=cax, orientation="horizontal")
    cb.set_label("Row Z-score", fontsize=7.5)
    cb.ax.tick_params(labelsize=6.8)

    # Right panel: paired enrichment horizontal bars
    ax2 = fig.add_axes([0.75, 0.21, 0.22, 0.68])
    enr = enr.sort_values("score", ascending=True).tail(10)
    colors = ["#c94c4c" if v >= 0 else "#3b7ddd" for v in enr["score"]]
    ax2.barh(range(len(enr)), enr["score"], color=colors, edgecolor="#222222", linewidth=0.5, height=0.66)
    ax2.axvline(0, color="#333333", lw=0.8)
    ax2.set_yticks(range(len(enr)))
    ax2.set_yticklabels([s.replace("KEGG ", "").replace("REACTOME ", "")[:24] for s in enr["pathway"]], fontsize=7.0)
    ax2.set_xlabel("Enrichment NES", fontsize=8.5)
    ax2.tick_params(axis="x", labelsize=7.5)
    for sp in ("top", "right"):
        ax2.spines[sp].set_visible(False)
    ax2.set_title("Associated Pathways", fontsize=10, fontweight="bold", pad=8)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
