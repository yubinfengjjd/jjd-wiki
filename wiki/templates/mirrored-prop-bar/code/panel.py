import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["proportions"].copy()
    df["diff"] = df["positive_pct"] - df["negative_pct"]
    df = df.sort_values("diff", ascending=True).reset_index(drop=True)
    y = np.arange(len(df))

    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.22, 0.13, 0.73, 0.70])
    pos_col = style.get("pos_color", "#d64550")
    neg_col = style.get("neg_color", "#3b7ddd")

    ax.barh(y, df["positive_pct"], color=pos_col, alpha=0.88, height=0.68, edgecolor="#222222", lw=0.45,
            label=style.get("pos_label", "LMIC-High (%)"))
    ax.barh(y, -df["negative_pct"], color=neg_col, alpha=0.88, height=0.68, edgecolor="#222222", lw=0.45,
            label=style.get("neg_label", "LMIC-Low (%)"))
    ax.axvline(0, color="#111111", lw=1.0)

    lim = max(df["positive_pct"].max(), df["negative_pct"].max()) * 1.24
    ax.set_xlim(-lim, lim)
    for i, r in df.iterrows():
        ax.text(r["positive_pct"] + lim * 0.02, i, f"{r['positive_pct']:.1f}%", va="center", ha="left", fontsize=7.5, color="#222222")
        ax.text(-r["negative_pct"] - lim * 0.02, i, f"{r['negative_pct']:.1f}%", va="center", ha="right", fontsize=7.5, color="#222222")

    ax.set_yticks(y)
    ax.set_yticklabels([c.replace("_", " ") for c in df["cell_type"]], fontsize=8.0)
    xticks = ax.get_xticks()
    ax.set_xticks(xticks)
    ax.set_xticklabels([f"{abs(t):.0f}%" for t in xticks], fontsize=8)
    ax.set_xlabel("Mean Deconvolved Proportion (%)", fontsize=9)
    ax.set_title(style.get("title", "Mirrored Lineage Proportion Comparison"), fontsize=9.8, fontweight="bold", pad=22)
    ax.legend(loc="lower center", bbox_to_anchor=(0.5, 1.00), ncol=2, frameon=False, fontsize=8)
    for sp in ("top", "right"): ax.spines[sp].set_visible(False)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
