import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["ranked"].dropna(subset=["gene", "rank_metric"]).copy().reset_index(drop=True)
    genes = df["gene"].astype(str).tolist()
    vals = df["rank_metric"].to_numpy(float)
    in_set = df["in_geneset"].to_numpy(int) > 0
    n = len(genes)
    n_hit = max(int(in_set.sum()), 1)
    n_miss = max(n - n_hit, 1)
    step = np.where(in_set, np.abs(vals) / (np.abs(vals[in_set]).sum() + 1e-8), -1.0 / n_miss)
    es = np.cumsum(step)
    x = np.arange(n)

    fig.patch.set_facecolor("white")
    ax_top = fig.add_axes([0.14, 0.42, 0.80, 0.44])
    ax_mid = fig.add_axes([0.14, 0.27, 0.80, 0.13], sharex=ax_top)
    ax_bot = fig.add_axes([0.14, 0.12, 0.80, 0.14], sharex=ax_top)

    ymax = max(es.max() * 1.18, 0.25)
    ymin = min(es.min() * 1.18, -0.15)
    ax_top.axhspan(0, ymax, facecolor="#F5C6CB", alpha=0.45)
    ax_top.axhspan(ymin, 0, facecolor="#C8D6F0", alpha=0.45)
    ax_top.axhline(0, color="#444444", lw=0.7, ls="--")
    ax_top.plot(x, es, color="#1F8A3A", lw=2.0)
    peak_i = int(np.argmax(np.abs(es)))
    ax_top.axvline(peak_i, color="#333333", lw=0.8, ls="--")
    le = [g for g in genes[:max(peak_i, 15)] if in_set[genes.index(g)]][:5]
    if le:
        ax_top.text(0.04, 0.90, "Leading-edge:\\n" + "\\n".join(le), transform=ax_top.transAxes,
                    fontsize=7.5, style="italic", color="#1a1a1a", va="top")
    ax_top.set_ylim(ymin, ymax)
    ax_top.set_ylabel("Enrichment Score", fontsize=9)
    ax_top.set_title(style.get("title", "GseaVis 3-Track Running Enrichment Plot"), fontsize=10.5, fontweight="bold", pad=8)
    ax_top.tick_params(labelbottom=False, labelsize=8)
    for sp in ("top", "right"): ax_top.spines[sp].set_visible(False)

    ax_mid.vlines(x[in_set], 0.28, 1.0, color="#111111", lw=0.9)
    grad = np.linspace(1.0, -1.0, max(n, 2))[None, :]
    ax_mid.imshow(grad, extent=[0, n, 0.0, 0.26], aspect="auto", cmap="RdBu_r", vmin=-1.0, vmax=1.0)
    ax_mid.set_ylim(0, 1.0); ax_mid.set_yticks([]); ax_mid.tick_params(labelbottom=False, length=0)
    for sp in ("top", "right"): ax_mid.spines[sp].set_visible(False)

    ax_bot.fill_between(x, 0, vals, color="#9A9A9A", alpha=0.75)
    ax_bot.axhline(0, color="#444444", lw=0.6)
    ax_bot.set_xlim(0, n)
    ax_bot.set_xlabel("Rank in Ordered Dataset", fontsize=9)
    ax_bot.set_ylabel("Ranked Metric", fontsize=8)
    ax_bot.tick_params(labelsize=8)
    for sp in ("top", "right"): ax_bot.spines[sp].set_visible(False)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
