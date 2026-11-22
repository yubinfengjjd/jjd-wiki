import numpy as np
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches

def p_stars(p):
    if p < 1e-4: return "****"
    if p < 1e-3: return "***"
    if p < 1e-2: return "**"
    if p < 0.05: return "*"
    return ""

def render_panel(fig, tables, style):
    df = tables["correlations"].copy()
    df["row_id"] = df["anchor"].astype(str) + "|" + df["module"].astype(str) + "|" + df["target"].astype(str)
    row_order = list(dict.fromkeys(df["row_id"]))
    col_order = list(dict.fromkeys(df["cohort"].astype(str)))
    r_piv = df.pivot(index="row_id", columns="cohort", values="r").reindex(index=row_order, columns=col_order).fillna(0.0)
    p_piv = df.pivot(index="row_id", columns="cohort", values="pval").reindex(index=row_order, columns=col_order).fillna(1.0)

    nr, nc = r_piv.shape
    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.18, 0.22, 0.58, 0.66])
    im = ax.pcolormesh(np.arange(nc + 1), np.arange(nr + 1), np.clip(r_piv.values, -0.6, 0.6),
                       cmap="RdBu_r", vmin=-0.6, vmax=0.6, edgecolors="white", linewidth=1.6)
    ax.invert_yaxis(); ax.set_xlim(0, nc); ax.set_ylim(nr, 0)

    anchors = [s.split("|")[0] for s in row_order]
    mods = [s.split("|")[1] for s in row_order]
    targs = [s.split("|")[2] for s in row_order]
    uniq_a = list(dict.fromkeys(anchors))
    uniq_m = list(dict.fromkeys(mods))
    apal = ["#D94A38", "#2E7DB2", "#00A087"]; mpal = ["#F5B7B1", "#F9E79F", "#AED6F1"]

    for ri in range(nr):
        ac = apal[uniq_a.index(anchors[ri]) % len(apal)]
        mc = mpal[uniq_m.index(mods[ri]) % len(mpal)]
        ax.add_patch(mpatches.Rectangle((-0.44, ri + 0.06), 0.18, 0.88, facecolor=ac, edgecolor="white", lw=0.4, clip_on=False))
        ax.add_patch(mpatches.Rectangle((-0.22, ri + 0.06), 0.18, 0.88, facecolor=mc, edgecolor="white", lw=0.4, clip_on=False))
        for ci in range(nc):
            st = p_stars(p_piv.values[ri, ci])
            if st:
                ax.text(ci + 0.5, ri + 0.5, st, ha="center", va="center", fontsize=7.5, fontweight="bold",
                        color="white" if abs(r_piv.values[ri, ci]) > 0.35 else "#111111")
    for ri in range(1, nr):
        if anchors[ri] != anchors[ri - 1]:
            ax.axhline(ri, color="white", lw=3.5)

    ax.set_yticks(np.arange(nr) + 0.5); ax.set_yticklabels(targs, fontsize=8.0, fontweight="bold")
    ax.yaxis.tick_right(); ax.tick_params(axis="y", length=0, pad=4)
    ax.set_xticks(np.arange(nc) + 0.5); ax.set_xticklabels(col_order, rotation=38, ha="right", fontsize=8.0, fontweight="bold")
    for sp in ax.spines.values(): sp.set_visible(False)
    ax.set_title(style.get("title", "ComplexHeatmap Split Correlation Matrix"), fontsize=10.5, fontweight="bold", pad=12)

    cax = fig.add_axes([0.18, 0.06, 0.42, 0.025])
    cb = fig.colorbar(im, cax=cax, orientation="horizontal")
    cb.set_label("Spearman r", fontsize=8.0); cb.ax.tick_params(labelsize=7.2)

    handles = [mpatches.Patch(facecolor=apal[i % len(apal)], label=a) for i, a in enumerate(uniq_a)] +               [mpatches.Patch(facecolor=mpal[i % len(mpal)], label=m) for i, m in enumerate(uniq_m)]
    fig.legend(handles=handles, loc="lower right", bbox_to_anchor=(0.98, 0.02), ncol=2, frameon=False, fontsize=7.5)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
