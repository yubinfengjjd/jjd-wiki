import numpy as np
from scipy.stats import gaussian_kde
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["cells"].dropna(subset=["UMAP_1", "UMAP_2", "feature_value"]).copy()
    x = df["UMAP_1"].to_numpy(float)
    y = df["UMAP_2"].to_numpy(float)
    w = np.clip(df["feature_value"].to_numpy(float), 0.0, None)
    w = w + 1e-6
    kde = gaussian_kde(np.vstack([x, y]), weights=w, bw_method=float(style.get("bw_method", 0.28)))
    z = kde(np.vstack([x, y]))
    z = (z - z.min()) / (z.max() - z.min() + 1e-12)
    order = np.argsort(z)

    bg = style.get("bg_color", "#0b0b12")
    fig.patch.set_facecolor(bg)
    ax = fig.add_axes([0.08, 0.12, 0.76, 0.78])
    ax.set_facecolor(bg)
    sc = ax.scatter(x[order], y[order], c=z[order], cmap=style.get("cmap", "magma"),
                    s=float(style.get("point_size", 10.0)), alpha=0.92, linewidths=0, rasterized=True)
    ax.set_title(style.get("title", "Nebulosa 2D KDE Density on UMAP"), color="white", fontsize=11.5, fontweight="bold", pad=10)
    ax.set_xlabel("UMAP 1", color="#d0d0dc", fontsize=9.5)
    ax.set_ylabel("UMAP 2", color="#d0d0dc", fontsize=9.5)
    ax.tick_params(colors="#b8b8c8", labelsize=8)
    for sp in ("top", "right"):
        ax.spines[sp].set_visible(False)
    for sp in ("left", "bottom"):
        ax.spines[sp].set_color("#555568")
    cax = fig.add_axes([0.86, 0.22, 0.028, 0.54])
    cb = fig.colorbar(sc, cax=cax)
    cb.set_label(style.get("cbar_label", "Weighted KDE density"), color="white", fontsize=8.5)
    cb.ax.tick_params(colors="#d0d0dc", labelsize=7.5)
    cb.outline.set_edgecolor("#555568")


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
