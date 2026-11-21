import numpy as np
from scipy.stats import gaussian_kde, kruskal
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["scores"].dropna(subset=["group", "score"]).copy()
    groups = list(dict.fromkeys(df["group"].astype(str)))
    pal = ["#e64b35", "#4dbbd5", "#00a087", "#3c5488", "#f39b7f", "#8491b4"]

    fig.patch.set_facecolor("white")
    ax_top = fig.add_axes([0.22, 0.44, 0.74, 0.45])
    ax_bot = fig.add_axes([0.22, 0.12, 0.74, 0.28], sharex=ax_top)

    vals_all = df["score"].to_numpy(float)
    xmin, xmax = np.percentile(vals_all, [0.5, 99.5])
    pad = (xmax - xmin) * 0.10 + 1e-6
    grid = np.linspace(xmin - pad, xmax + pad, 240)

    grouped_vals = []
    for i, g in enumerate(groups):
        v = df.loc[df["group"] == g, "score"].to_numpy(float)
        grouped_vals.append(v)
        col = pal[i % len(pal)]
        if len(v) > 3 and np.std(v) > 1e-8:
            kde = gaussian_kde(v)
            dens = kde(grid)
            ax_top.fill_between(grid, 0, dens, color=col, alpha=0.28, label=f"{g} (n={len(v)})")
            ax_top.plot(grid, dens, color=col, lw=1.6)
        ax_top.plot(v, np.full_like(v, -0.04 * (i + 1)), "|", color=col, alpha=0.5, markersize=4)

    p_txt = ""
    if len(grouped_vals) >= 2:
        stat, pval = kruskal(*grouped_vals)
        p_txt = f"Kruskal-Wallis P = {pval:.2e}" if pval < 1e-3 else f"Kruskal-Wallis P = {pval:.4f}"
        ax_top.text(0.98, 0.94, p_txt, transform=ax_top.transAxes, ha="right", va="top",
                    fontsize=8.5, fontweight="bold", color="#222222",
                    bbox=dict(boxstyle="round,pad=0.25", fc="#f8f9fb", ec="#cccccc", lw=0.7))

    ax_top.set_ylabel("Density", fontsize=9.5)
    ax_top.set_title(style.get("title", "Raincloud Density & Horizontal Boxplot Comparison"), fontsize=10.2, fontweight="bold", pad=8)
    ax_top.legend(loc="center right", bbox_to_anchor=(0.99, 0.56), frameon=True, facecolor="white", framealpha=0.85, fontsize=7.6)
    ax_top.tick_params(labelbottom=False, labelsize=8)
    for sp in ("top", "right"): ax_top.spines[sp].set_visible(False)

    bp = ax_bot.boxplot(grouped_vals, vert=False, patch_artist=True, widths=0.55,
                        showfliers=False, medianprops=dict(color="#111111", lw=1.5),
                        whiskerprops=dict(color="#444444", lw=1.0), capprops=dict(color="#444444", lw=1.0))
    for i, patch in enumerate(bp["boxes"]):
        patch.set_facecolor(pal[i % len(pal)])
        patch.set_alpha(0.75)
        patch.set_edgecolor("#222222")
    ax_bot.set_yticks(range(1, len(groups) + 1))
    ax_bot.set_yticklabels(groups, fontsize=8.5)
    ax_bot.set_xlabel(style.get("xlabel", "Signature / Pathway Score"), fontsize=9.5)
    ax_bot.tick_params(labelsize=8)
    for sp in ("top", "right"): ax_bot.spines[sp].set_visible(False)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
