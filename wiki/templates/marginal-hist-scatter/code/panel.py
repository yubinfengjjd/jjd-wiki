import numpy as np
from scipy.stats import pearsonr
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["points"].dropna(subset=["x_val", "y_val"]).copy()
    if "group" not in df.columns:
        df["group"] = "All"
    groups = list(dict.fromkeys(df["group"].astype(str)))
    pal = ["#3c5488", "#e64b35", "#00a087", "#f39b7f", "#8491b4"]

    fig.patch.set_facecolor("white")
    ax_main = fig.add_axes([0.13, 0.13, 0.64, 0.62])
    ax_top = fig.add_axes([0.13, 0.77, 0.64, 0.14], sharex=ax_main)
    ax_right = fig.add_axes([0.79, 0.13, 0.14, 0.62], sharey=ax_main)

    for i, g in enumerate(groups):
        sub = df[df["group"].astype(str) == g]
        col = pal[i % len(pal)]
        ax_main.scatter(sub["x_val"], sub["y_val"], c=col, s=26, alpha=0.78, edgecolors="white", linewidths=0.4, label=f"{g} (n={len(sub)})")
        ax_top.hist(sub["x_val"], bins=18, color=col, alpha=0.45, edgecolor="white", linewidth=0.4)
        ax_right.hist(sub["y_val"], bins=18, orientation="horizontal", color=col, alpha=0.45, edgecolor="white", linewidth=0.4)

    x = df["x_val"].to_numpy(float); y = df["y_val"].to_numpy(float)
    r, p = pearsonr(x, y)
    slope, intercept = np.polyfit(x, y, 1)
    xs = np.linspace(x.min(), x.max(), 120)
    ys = slope * xs + intercept
    resid = y - (slope * x + intercept)
    se = np.sqrt(np.sum(resid**2) / max(len(x) - 2, 1)) * np.sqrt(1/len(x) + (xs - x.mean())**2 / (np.sum((x - x.mean())**2) + 1e-12))
    ax_main.plot(xs, ys, color="#1a1a24", lw=1.8)
    ax_main.fill_between(xs, ys - 1.96 * se, ys + 1.96 * se, color="#1a1a24", alpha=0.14)
    ptxt = f"r = {r:.3f}, P = {p:.2e}" if p < 1e-3 else f"r = {r:.3f}, P = {p:.4f}"
    ax_main.text(0.04, 0.94, ptxt, transform=ax_main.transAxes, ha="left", va="top",
                 fontsize=9, fontweight="bold", bbox=dict(boxstyle="round,pad=0.25", fc="#f8f9fb", ec="#bbbbbb", lw=0.7))

    ax_main.set_xlabel(style.get("xlabel", "Feature X Score"), fontsize=9.5)
    ax_main.set_ylabel(style.get("ylabel", "Feature Y Score"), fontsize=9.5)
    ax_main.legend(loc="lower right", frameon=True, facecolor="white", framealpha=0.88, fontsize=7.5)
    ax_main.tick_params(labelsize=8)
    for sp in ("top", "right"): ax_main.spines[sp].set_visible(False)

    ax_top.set_title(style.get("title", "Multi-Group Correlation & Marginal Histograms"), fontsize=10.5, fontweight="bold", pad=6)
    ax_top.tick_params(labelbottom=False, labelsize=7)
    ax_right.tick_params(labelleft=False, labelsize=7)
    for axm in (ax_top, ax_right):
        for sp in ("top", "right"): axm.spines[sp].set_visible(False)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
