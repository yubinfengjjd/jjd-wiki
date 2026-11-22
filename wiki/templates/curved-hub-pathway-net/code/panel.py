import numpy as np
import matplotlib.pyplot as plt

def render_panel(fig, tables, style):
    df = tables["edges"].copy()
    hub_name = str(df["hub"].iloc[0])
    nodes = df["pathway"].astype(str).tolist()
    rs = df["r"].to_numpy(float)

    fig.patch.set_facecolor("white")
    ax = fig.add_axes([0.05, 0.06, 0.90, 0.84])
    ax.set_xlim(-2.05, 2.05); ax.set_ylim(-1.55, 1.55); ax.axis("off")

    pal = ["#F39C12", "#2E86C1", "#27AE60", "#7D3C98", "#E74C3C", "#16A085"]
    angles = np.linspace(np.pi / 2, np.pi / 2 + 2 * np.pi, len(nodes), endpoint=False)
    for i, (nm, ang, r) in enumerate(zip(nodes, angles, rs)):
        x, y = 0.92 * np.cos(ang), 0.92 * np.sin(ang)
        lw = max(1.0, min(6.0, abs(r) * 10.0 + 0.8))
        ec = "#D94A38" if r >= 0 else "#4A7BB7"
        ls = "-" if r >= 0 else "--"
        t = np.linspace(0, 1, 40)
        mx, my = 0.5 * x - 0.16 * y, 0.5 * y + 0.16 * x
        bx = (1 - t)**2 * 0 + 2 * (1 - t) * t * mx + t**2 * x
        by = (1 - t)**2 * 0 + 2 * (1 - t) * t * my + t**2 * y
        ax.plot(bx, by, color=ec, lw=lw, ls=ls, alpha=0.82, zorder=1)
        ax.text(mx * 1.05, my * 1.05, f"r={r:.2f}", ha="center", va="center", fontsize=7.2,
                color=ec, fontweight="bold", bbox=dict(boxstyle="round,pad=0.14", fc="white", ec="none", alpha=0.82), zorder=3)
        ax.scatter(x, y, s=420, color=pal[i % len(pal)], edgecolors="white", linewidths=1.4, zorder=4)
        lx, ly = (0.92 + 0.26) * np.cos(ang), (0.92 + 0.26) * np.sin(ang)
        ha = "left" if np.cos(ang) > 0.25 else ("right" if np.cos(ang) < -0.25 else "center")
        va = "bottom" if np.sin(ang) > 0.6 else ("top" if np.sin(ang) < -0.6 else "center")
        ax.text(lx, ly, nm, ha=ha, va=va, fontsize=8.4, fontweight="bold", color="#1a1a1a")

    ax.scatter(0, 0, s=620, color="#D96459", edgecolors="white", linewidths=1.8, zorder=5)
    ax.text(0, 0, hub_name, ha="center", va="center", fontsize=8.5, fontweight="bold", color="white", zorder=6)
    ax.set_title(style.get("title", f"{hub_name} -> Oncogenic Pathway Correlation Network"), fontsize=10.5, fontweight="bold", pad=8)


def draw(fig, rect, tables, style):
    render_panel(fig, tables, style)
