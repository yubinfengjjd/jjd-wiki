import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    dep = tables["dependency"].set_index(tables["dependency"].columns[0])
    eff = tables["gene_effect"].set_index(tables["gene_effect"].columns[0])

    fig.patch.set_facecolor("white")
    ax1 = fig.add_axes([0.05, 0.64, 0.84, 0.21])
    ax2 = fig.add_axes([0.05, 0.24, 0.84, 0.21])

    im1 = ax1.pcolormesh(np.arange(dep.shape[1] + 1), np.arange(dep.shape[0] + 1), dep.values,
                         cmap="OrRd", vmin=0.0, vmax=1.0, edgecolors="#1c1c1c", linewidth=0.55)
    ax1.invert_yaxis(); ax1.set_xlim(0, dep.shape[1]); ax1.set_ylim(dep.shape[0], 0)
    ax1.set_yticks(np.arange(dep.shape[0]) + 0.5); ax1.set_yticklabels(dep.index, fontsize=8.5, style="italic", fontweight="bold")
    ax1.yaxis.tick_right(); ax1.set_xticks([])
    ax1.set_title(style.get("title", "Dual-Scale Gene Dependency & GeneEffect Horizontal Heatmap"), fontsize=10.2, fontweight="bold", pad=10)
    cax1 = fig.add_axes([0.30, 0.56, 0.34, 0.028])
    cb1 = fig.colorbar(im1, cax=cax1, orientation="horizontal")
    cb1.set_label("Gene Dependency (0–1)", fontsize=7.6); cb1.ax.tick_params(labelsize=6.8)

    im2 = ax2.pcolormesh(np.arange(eff.shape[1] + 1), np.arange(eff.shape[0] + 1), eff.values,
                         cmap="RdBu_r", vmin=-2.0, vmax=1.0, edgecolors="#1c1c1c", linewidth=0.55)
    ax2.invert_yaxis(); ax2.set_xlim(0, eff.shape[1]); ax2.set_ylim(eff.shape[0], 0)
    ax2.set_yticks(np.arange(eff.shape[0]) + 0.5); ax2.set_yticklabels(eff.index, fontsize=8.5, style="italic", fontweight="bold")
    ax2.yaxis.tick_right()
    ax2.set_xticks(np.arange(eff.shape[1]) + 0.5)
    ax2.set_xticklabels([f"C{i+1}" for i in range(eff.shape[1])], rotation=60, ha="right", fontsize=6.5)
    cax2 = fig.add_axes([0.30, 0.09, 0.34, 0.028])
    cb2 = fig.colorbar(im2, cax=cax2, orientation="horizontal")
    cb2.set_label("GeneEffect Score", fontsize=7.6); cb2.ax.tick_params(labelsize=6.8)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
