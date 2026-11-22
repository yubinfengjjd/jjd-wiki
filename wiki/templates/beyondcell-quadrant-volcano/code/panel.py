import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["drugs"].dropna(subset=["avg_log2FC", "diff_pct"]).copy()
    fc_thr = float(style.get("fc_threshold", 1.2))
    dp_thr = float(style.get("diff_threshold", 0.20))
    sig = (df["avg_log2FC"] > fc_thr) & (df["diff_pct"] > dp_thr)

    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.14, 0.14, 0.80, 0.72])
    ax.scatter(df.loc[~sig, "avg_log2FC"], df.loc[~sig, "diff_pct"], s=10, color="#C2C2C2", alpha=0.65, linewidths=0, label="Not significant")
    ax.scatter(df.loc[sig, "avg_log2FC"], df.loc[sig, "diff_pct"], s=18, color="#D96B72", alpha=0.90, linewidths=0, label="Significant")
    ax.axvline(fc_thr, color="#444444", ls="--", lw=0.9)
    ax.axhline(dp_thr, color="#444444", ls="--", lw=0.9)

    top_n = df.loc[sig].drop_duplicates(subset=["drug"]).sort_values("diff_pct", ascending=False).head(6)
    if len(top_n):
        ys = np.linspace(df["diff_pct"].max() * 0.98, dp_thr + 0.02, len(top_n))
        x_txt = df["avg_log2FC"].min() + (fc_thr - df["avg_log2FC"].min()) * 0.35
        for i, (_, r) in enumerate(top_n.iterrows()):
            ax.annotate(str(r["drug"]), xy=(r["avg_log2FC"], r["diff_pct"]), xytext=(x_txt, ys[i]),
                        fontsize=7.2, fontweight="bold", color="#1a1a1a",
                        arrowprops=dict(arrowstyle="-", color="#555555", lw=0.6))

    ax.set_xlabel("Average Log2 Fold Change", fontsize=9.5, fontweight="bold")
    ax.set_ylabel("pct.1 - pct.2", fontsize=9.5, fontweight="bold")
    ax.set_title(style.get("title", "Beyondcell Drug Response (Dual-Threshold Quadrant)"), fontsize=10.5, fontweight="bold", pad=22)
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, 1.09), ncol=2, frameon=False, fontsize=8.0)
    ax.tick_params(labelsize=8)
    for sp in ("top", "right"):
        ax.spines[sp].set_visible(False)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
