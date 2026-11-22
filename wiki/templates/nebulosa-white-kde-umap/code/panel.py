import numpy as np
from scipy.stats import gaussian_kde
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["cells"].dropna(subset=["UMAP_1", "UMAP_2", "feature_value"]).copy()
    x = df["UMAP_1"].to_numpy(float)
    y = df["UMAP_2"].to_numpy(float)
    w = np.clip(df["feature_value"].to_numpy(float), 0.0, None) + 1e-6
    kde = gaussian_kde(np.vstack([x, y]), weights=w, bw_method=float(style.get("bw_method", 0.26)))
    z = kde(np.vstack([x, y]))
    z = (z - z.min()) / (z.max() - z.min() + 1e-12) * 0.042
    order = np.argsort(z)

    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.06, 0.08, 0.74, 0.80])
    ax.set_facecolor("white")
    ax.scatter(x[order], y[order], c=z[order], cmap=style.get("cmap", "magma"), s=56, alpha=0.22, linewidths=0, rasterized=True)
    sc = ax.scatter(x[order], y[order], c=z[order], cmap=style.get("cmap", "magma"), s=22, alpha=0.92, linewidths=0, rasterized=True)
    ax.set_title(style.get("title", "MOCETINOSTAT · Nebulosa White-Canvas Density"), fontsize=11, fontweight="bold", pad=8, color="#111111")
    ax.set_xticks([]); ax.set_yticks([])
    for sp in ax.spines.values():
        sp.set_visible(False)
    cax = fig.add_axes([0.83, 0.22, 0.030, 0.52])
    cb = fig.colorbar(sc, cax=cax)
    cb.ax.set_title("Density", fontsize=8.5, fontweight="bold", pad=5)
    cb.ax.tick_params(labelsize=7.5)
    cb.outline.set_edgecolor("#222222"); cb.outline.set_linewidth(0.6)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
