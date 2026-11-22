import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["matrix"].copy()
    mat = df.set_index(df.columns[0])
    vals = mat.to_numpy(float)
    nr, nc = vals.shape

    fig.patch.set_facecolor("white")
    ax_h = fig.add_axes([0.22, 0.24, 0.54, 0.62])
    ax_b = fig.add_axes([0.78, 0.24, 0.17, 0.62])

    ax_h.pcolormesh(np.arange(nc + 1), np.arange(nr + 1), vals, cmap="RdBu_r", edgecolors="white", linewidth=0.8)
    ax_h.invert_yaxis(); ax_h.set_xlim(0, nc); ax_h.set_ylim(nr, 0)
    vmax = vals.max() if vals.size else 1.0
    for r in range(nr):
        for c in range(nc):
            v = vals[r, c]
            txt = f"{v:.0f}" if abs(v - round(v)) < 1e-4 else f"{v:.2f}"
            ax_h.text(c + 0.5, r + 0.5, txt, ha="center", va="center", fontsize=7.5, fontweight="bold",
                      color="white" if v > vmax * 0.55 else "#111111")
    ax_h.set_yticks(np.arange(nr) + 0.5)
    ax_h.set_yticklabels([str(s).replace("_", " ") for s in mat.index], fontsize=8.0, fontweight="bold")
    ax_h.set_xticks(np.arange(nc) + 0.5)
    ax_h.set_xticklabels([str(s).replace("_", " ") for s in mat.columns], rotation=38, ha="right", fontsize=7.6, fontweight="bold")
    ax_h.set_title(style.get("title", "CellPhoneDB / CellChat Interaction Heatmap + Row Totals"), fontsize=10.2, fontweight="bold", pad=10)
    for sp in ax_h.spines.values(): sp.set_visible(False)

    rsums = vals.sum(axis=1)
    ys = np.arange(nr)
    ax_b.barh(ys, rsums, color="#1F78B4", height=0.66, edgecolor="#1c1c1c", lw=0.5)
    ax_b.invert_yaxis()
    for y, v in zip(ys, rsums):
        txt = f"{v:.0f}" if abs(v - round(v)) < 1e-4 else f"{v:.1f}"
        ax_b.text(v + rsums.max() * 0.04, y, txt, va="center", ha="left", fontsize=7.8, fontweight="bold")
    ax_b.set_xlim(0, max(rsums.max() * 1.32, 1.0))
    ax_b.set_yticks([])
    ax_b.set_xlabel("Row Total", fontsize=8.2, fontweight="bold")
    ax_b.tick_params(axis="x", labelsize=7.5)
    for sp in ("top", "right"): ax_b.spines[sp].set_visible(False)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
