import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["spots"].copy()
    xcol = [c for c in df.columns if c.lower() in ("x", "col", "array_col", "imagecol")][0]
    ycol = [c for c in df.columns if c.lower() in ("y", "row", "array_row", "imagerow")][0]
    cat_col = [c for c in df.columns if "cat" in c.lower() or "class" in c.lower() or "state" in c.lower() or "coloc" in c.lower()][0]
    sc_col = [c for c in df.columns if "score" in c.lower() or "lr" in c.lower() or "prod" in c.lower()]
    sc_col = [c for c in sc_col if c != cat_col][0]

    fig.patch.set_facecolor("white")
    ax1 = fig.add_axes([0.05, 0.14, 0.41, 0.74])
    ax2 = fig.add_axes([0.52, 0.14, 0.38, 0.74])

    cats = list(dict.fromkeys(df[cat_col].astype(str)))
    pal_map = {"Both": "#d62728", "SEMA3A+NRP1+": "#d62728", "Ligand+": "#ff9f1c", "SEMA3A+": "#ff9f1c",
               "Receptor+": "#2a9d8f", "NRP1+": "#2a9d8f", "Neither": "#d9dce3", "None": "#d9dce3"}
    fallback = ["#d9dce3", "#ff9f1c", "#2a9d8f", "#d62728", "#6c5ce7"]
    for idx, c in enumerate(cats):
        sub = df[df[cat_col].astype(str) == c]
        col = pal_map.get(c, fallback[idx % len(fallback)])
        zord = 4 if ("Both" in c or "+" in c and c.count("+") >= 2) else (2 if c in ("Neither", "None") else 3)
        ax1.scatter(sub[xcol], sub[ycol], c=col, s=float(style.get("spot_size", 22.0)), marker="h",
                    edgecolors="white", linewidths=0.2, label=f"{c} (n={len(sub)})", zorder=zord)
    ax1.invert_yaxis(); ax1.set_aspect("equal")
    ax1.set_title(style.get("left_title", "4-State Ligand/Receptor Co-localization"), fontsize=10, fontweight="bold", pad=8)
    ax1.legend(loc="upper center", bbox_to_anchor=(0.5, -0.05), ncol=2, frameon=False, fontsize=7.5, markerscale=1.1)
    for sp in ("top", "right"): ax1.spines[sp].set_visible(False)
    ax1.tick_params(labelsize=7)

    vals = df[sc_col].to_numpy(float)
    order = np.argsort(vals)
    sc = ax2.scatter(df[xcol].to_numpy()[order], df[ycol].to_numpy()[order], c=vals[order],
                     cmap=style.get("cmap", "inferno"), s=float(style.get("spot_size", 22.0)), marker="h", edgecolors="none")
    ax2.invert_yaxis(); ax2.set_aspect("equal")
    ax2.set_title(style.get("right_title", "Continuous Spatial LR Interaction Score"), fontsize=10, fontweight="bold", pad=8)
    for sp in ("top", "right"): ax2.spines[sp].set_visible(False)
    ax2.tick_params(labelsize=7)
    cax = fig.add_axes([0.92, 0.24, 0.022, 0.52])
    cb = fig.colorbar(sc, cax=cax)
    cb.set_label("LR Score", fontsize=8)
    cb.ax.tick_params(labelsize=7)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
