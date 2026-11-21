import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["cohorts"].copy()
    ccol = [c for c in df.columns if "cohort" in c.lower() or "study" in c.lower() or "dataset" in c.lower()][0]
    hcol = [c for c in df.columns if c.lower() in ("hr", "hazard_ratio", "te_hr")][0]
    lcol = [c for c in df.columns if "low" in c.lower() or "lci" in c.lower() or "ci_l" in c.lower()][0]
    ucol = [c for c in df.columns if "high" in c.lower() or "upper" in c.lower() or "uci" in c.lower() or "ci_u" in c.lower()][0]

    hr = df[hcol].to_numpy(float)
    lo = df[lcol].to_numpy(float)
    hi = df[ucol].to_numpy(float)
    log_hr = np.log(hr)
    se = (np.log(hi) - np.log(lo)) / (2 * 1.96)
    w_fe = 1.0 / (se**2 + 1e-12)
    mu_fe = np.sum(w_fe * log_hr) / np.sum(w_fe)
    Q = np.sum(w_fe * (log_hr - mu_fe)**2)
    k = len(df)
    C = np.sum(w_fe) - np.sum(w_fe**2) / np.sum(w_fe)
    tau2 = max(0.0, (Q - (k - 1)) / max(C, 1e-12))
    I2 = max(0.0, (Q - (k - 1)) / max(Q, 1e-12)) * 100.0
    w_re = 1.0 / (se**2 + tau2 + 1e-12)
    mu_re = np.sum(w_re * log_hr) / np.sum(w_re)
    se_re = np.sqrt(1.0 / np.sum(w_re))
    p_hr, p_lo, p_hi = np.exp(mu_re), np.exp(mu_re - 1.96 * se_re), np.exp(mu_re + 1.96 * se_re)
    weights_pct = 100.0 * w_re / np.sum(w_re)

    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.28, 0.14, 0.44, 0.74])
    ys = np.arange(k, 0, -1)
    ax.axvline(1.0, color="#666666", ls="--", lw=1.0, zorder=1)

    for i in range(k):
        y = ys[i]
        ax.plot([lo[i], hi[i]], [y, y], color="#2c3e50", lw=1.4, zorder=2)
        ax.scatter(hr[i], y, s=26 + 4.5 * weights_pct[i], marker="s", color="#c94c4c", edgecolors="#222222", linewidths=0.5, zorder=3)
        ax.text(1.03, y, f"{hr[i]:.2f} [{lo[i]:.2f}, {hi[i]:.2f}]  ({weights_pct[i]:.1f}%)",
                transform=ax.get_yaxis_transform(), ha="left", va="center", fontsize=7.8, color="#222222")

    # Pooled random-effects diamond at y=0
    dy = 0.28
    diamond_x = [p_lo, p_hr, p_hi, p_hr, p_lo]
    diamond_y = [0, dy, 0, -dy, 0]
    ax.fill(diamond_x, diamond_y, color="#1f4e79", edgecolor="#0f2942", lw=1.0, zorder=4)
    ax.axhline(0.5, color="#cccccc", lw=0.8)
    ax.text(1.03, 0, f"{p_hr:.2f} [{p_lo:.2f}, {p_hi:.2f}]  (100%)",
            transform=ax.get_yaxis_transform(), ha="left", va="center", fontsize=8.0, fontweight="bold", color="#1f4e79")

    ax.set_yticks(list(ys) + [0])
    ax.set_yticklabels(list(df[ccol].astype(str)) + ["Random-Effects Pooled"], fontsize=8.2)
    ax.set_xscale("log")
    xmin = max(0.3, min(lo.min(), p_lo) * 0.85)
    xmax = max(hi.max(), p_hi) * 1.15
    ax.set_xlim(xmin, xmax)
    ax.set_ylim(-0.7, k + 0.7)
    ax.set_xlabel("Hazard Ratio (95% CI, log scale)", fontsize=9)
    ax.set_title(style.get("title", "Multi-Cohort Survival Meta-Analysis Forest Plot"), fontsize=10.5, fontweight="bold", pad=10)
    ax.text(0.01, -0.15, f"Heterogeneity: I² = {I2:.1f}%, τ² = {tau2:.4f}, Q = {Q:.2f}",
            transform=ax.transAxes, fontsize=8, color="#444444")
    for sp in ("top", "right"): ax.spines[sp].set_visible(False)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
