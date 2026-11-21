import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["drugs"].copy()
    df["neg_log10_p"] = -np.log10(np.clip(df["pval"].to_numpy(float), 1e-12, 1.0))
    df = df.sort_values("delta_bcs", ascending=True).reset_index(drop=True)
    y = np.arange(len(df))

    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.30, 0.14, 0.56, 0.74])
    ax.axvline(0, color="#333333", ls="--", lw=0.9)
    colors = ["#c94c4c" if v >= 0 else "#2a7b9b" for v in df["delta_bcs"]]
    for i, r in df.iterrows():
        ax.plot([0, r["delta_bcs"]], [i, i], color=colors[i], lw=1.8, alpha=0.85, zorder=2)
    sizes = 35 + 24 * np.clip(df["neg_log10_p"], 0, 8)
    sc = ax.scatter(df["delta_bcs"], y, s=sizes, c=df["delta_bcs"], cmap="RdBu_r",
                    vmin=-max(abs(df["delta_bcs"]).max(), 0.1), vmax=max(abs(df["delta_bcs"]).max(), 0.1),
                    edgecolors="#1a1a24", linewidths=0.7, zorder=3)
    ax.set_yticks(y)
    ax.set_yticklabels([s[:30] for s in df["drug"]], fontsize=8)
    ax.set_xlabel(style.get("xlabel", "Differential Beyondcell Score (LMIC vs Other)"), fontsize=9)
    ax.set_title(style.get("title", "Beyondcell Single-Cell Drug Sensitivity Lollipop"), fontsize=10.5, fontweight="bold", pad=10)
    ax.tick_params(axis="x", labelsize=8)
    for sp in ("top", "right"): ax.spines[sp].set_visible(False)

    # Size legend for -log10(P)
    for pv, lbl in [(1.3, "P=0.05"), (3.0, "P=1e-3"), (6.0, "P=1e-6")]:
        ax.scatter([], [], s=35 + 24 * pv, color="#777777", edgecolors="#1a1a24", lw=0.6, label=lbl)
    ax.legend(title="-log10(P)", loc="lower right", frameon=True, facecolor="white", fontsize=7.5, title_fontsize=7.8)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
