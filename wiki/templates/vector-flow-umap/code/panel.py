import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    cells = tables["cells"].dropna(subset=["UMAP_1", "UMAP_2", "potency"]).copy()
    grid = tables["flow_grid"].copy()
    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.13, 0.13, 0.69, 0.74])
    sc = ax.scatter(cells["UMAP_1"], cells["UMAP_2"], c=cells["potency"], cmap=style.get("cmap", "Spectral_r"),
                    s=float(style.get("point_size", 18.0)), alpha=0.85, edgecolors="none")
    # Identify vector columns flexibly
    xcol = [c for c in grid.columns if c.lower() in ("x", "umap_1", "grid_x", "x0")][0]
    ycol = [c for c in grid.columns if c.lower() in ("y", "umap_2", "grid_y", "y0")][0]
    ucol = [c for c in grid.columns if c.lower() in ("u", "dx", "vx", "vec_x")][0]
    vcol = [c for c in grid.columns if c.lower() in ("v", "dy", "vy", "vec_y")][0]
    mag = np.hypot(grid[ucol], grid[vcol])
    keep = mag > np.percentile(mag[mag > 0], 10) if np.any(mag > 0) else np.ones(len(grid), dtype=bool)
    g = grid.loc[keep]
    ax.quiver(g[xcol], g[ycol], g[ucol], g[vcol], color="#1a1a24", alpha=0.82,
              angles="xy", scale_units="xy", scale=float(style.get("quiver_scale", 0.55)),
              width=0.0045, headwidth=3.8, headlength=4.5, zorder=5)
    ax.set_title(style.get("title", "VECTOR Developmental Flow & Potency UMAP"), fontsize=9.8, fontweight="bold", pad=10)
    ax.set_xlabel("UMAP 1", fontsize=9.5)
    ax.set_ylabel("UMAP 2", fontsize=9.5)
    ax.tick_params(labelsize=8)
    for sp in ("top", "right"):
        ax.spines[sp].set_visible(False)
    cax = fig.add_axes([0.85, 0.22, 0.028, 0.54])
    cb = fig.colorbar(sc, cax=cax)
    cb.set_label(style.get("cbar_label", "CytoTRACE2 Potency"), fontsize=8.5)
    cb.ax.tick_params(labelsize=7.5)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
