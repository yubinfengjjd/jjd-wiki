import numpy as np
import matplotlib.pyplot as plt
from matplotlib.colors import ListedColormap, BoundaryNorm

def render_panel(fig, tables, style):
    df = tables["spots"].copy()
    xcol = [c for c in df.columns if c.lower() in ("x", "col", "array_col", "imagecol")][0]
    ycol = [c for c in df.columns if c.lower() in ("y", "row", "array_row", "imagerow")][0]
    dcol = [c for c in df.columns if "degree" in c.lower() or "celldegree" in c.lower()][0]
    vals = np.clip(np.rint(df[dcol].to_numpy(float)), 0, 6).astype(int)

    colors = ["#2c3e6b", "#3a7ca5", "#69b3a2", "#d8e28c", "#f4b942", "#e86f38", "#b91c1c"]
    cmap = ListedColormap(colors)
    norm = BoundaryNorm(np.arange(-0.5, 7.5, 1.0), cmap.N)

    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.08, 0.10, 0.74, 0.80])
    sc = ax.scatter(df[xcol], df[ycol], c=vals, cmap=cmap, norm=norm, marker="h",
                    s=float(style.get("hex_size", 32.0)), edgecolors="#ffffff", linewidths=0.25)
    ax.invert_yaxis()
    ax.set_aspect("equal")
    ax.set_title(style.get("title", "Visium 6-NN Spatial Heterotypic CellDegree"), fontsize=11, fontweight="bold", pad=10)
    ax.set_xlabel("Spatial X", fontsize=9)
    ax.set_ylabel("Spatial Y", fontsize=9)
    ax.tick_params(labelsize=7.5)
    for sp in ("top", "right"):
        ax.spines[sp].set_visible(False)

    cax = fig.add_axes([0.85, 0.22, 0.032, 0.54])
    cb = fig.colorbar(sc, cax=cax, ticks=range(7))
    cb.set_label("6-NN Heterotypic Degree (0–6)", fontsize=8.5)
    cb.ax.tick_params(labelsize=8)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
