import numpy as np
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
from matplotlib.colors import LinearSegmentedColormap

PHEATMAP_CMAP = LinearSegmentedColormap.from_list(
    "pheatmap_rdbu", ["#3B5BA5", "#7FA6CC", "#F7F7F7", "#E47A68", "#B2182B"], N=256
)

def render_panel(fig, tables, style):
    df = tables["matrix"].copy()
    feat_col = df.columns[0]
    mat = df.set_index(feat_col)
    z = mat.sub(mat.mean(axis=1), axis=0).div(mat.std(axis=1) + 1e-6, axis=0)
    z = z.loc[z.iloc[:, 0].sort_values(ascending=False).index]
    vmax = float(style.get("vmax", 1.5))
    vals = np.clip(z.values, -vmax, vmax)
    nr, nc = vals.shape
    gcols = ["#C74B4B", "#4B6A9B", "#63A375", "#D9D9D9", "#E69F00", "#8E6BBF"]

    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.14, 0.08, 0.24, 0.78])
    im = ax.pcolormesh(np.arange(nc + 1), np.arange(nr + 1), vals,
                       cmap=PHEATMAP_CMAP, vmin=-vmax, vmax=vmax,
                       edgecolors="#1c1c1c", linewidth=0.65, shading="flat")
    ax.invert_yaxis(); ax.set_xlim(0, nc); ax.set_ylim(nr, 0)
    for ci in range(nc):
        ax.add_patch(mpatches.Rectangle((ci, -0.95), 1.0, 0.72, facecolor=gcols[ci % len(gcols)],
                                        edgecolor="#1c1c1c", linewidth=0.6, clip_on=False))
    ax.set_yticks(np.arange(nr) + 0.5)
    ax.set_yticklabels([str(s).replace("_", " ")[:44] for s in z.index], fontsize=7.6, fontweight="bold", color="#1a1a1a")
    ax.yaxis.tick_right(); ax.tick_params(axis="y", length=0, pad=4)
    ax.set_xticks([])
    for sp in ax.spines.values():
        sp.set_visible(True); sp.set_edgecolor("#1c1c1c"); sp.set_linewidth(0.8)

    cax = fig.add_axes([0.07, 0.54, 0.024, 0.30])
    cb = fig.colorbar(im, cax=cax, orientation="vertical")
    cb.ax.yaxis.set_ticks_position("left")
    cb.ax.tick_params(labelsize=7.0)
    cb.set_label("Row Z-score", fontsize=7.5)

    handles = [mpatches.Patch(facecolor=gcols[i % len(gcols)], edgecolor="#1c1c1c", lw=0.5, label=str(c))
               for i, c in enumerate(z.columns)]
    fig.legend(handles=handles, loc="upper left", bbox_to_anchor=(0.02, 0.99), ncol=min(nc, 4),
               frameon=False, fontsize=7.5, handlelength=1.1)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
