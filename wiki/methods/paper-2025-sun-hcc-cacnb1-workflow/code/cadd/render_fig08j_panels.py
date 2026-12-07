#!/usr/bin/env python3
"""Publication-grade Stage 6 Fig 8J atomic 3D PyMOL + 2D ProLIF/RDKit panel renderer
for Sun et al. IJBM 2025 (2025-sun-hcc-cacnb1) and future Stage 7 Research-Wiki
`docking-3d-2d-panel` gold visualization template.

Strict contracts:
  - Read-only consumption of frozen T2-CADD assets (zero re-docking, zero score changes).
  - Strict write isolation: writes ONLY into --out-dir (01_analysis/cadd/figures/fig08j/).
  - Serial single-core execution (OPENBLAS/OMP/MKL_NUM_THREADS=1) + QT_QPA_PLATFORM=offscreen.
  - Iron Law 7A canvas purity: zero uninvited grey disclaimer text on figures; all caveats
    belong in companion fig08j_notes.md.
  - Strict ProLIF 2.2.3 true H-bond honesty: ONLY verified chemical H-bonds (D-A <= 3.50 A,
    DHA_angle >= 130 deg) receive dashed H-bond lines & Å labels (3D gold / 2D green);
    non-H-bond polar contacts (blue spoked arcs) and ProLIF hydrophobic contacts (red
    LigPlot+-style spoked eyelash arcs) are visually distinct and NEVER mislabeled as H-bonds.
  - Zero hardcoded local absolute paths.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import io
import json
import math
import os
import subprocess
import sys
from pathlib import Path

# Single-core discipline & Windows conda Library/bin DLL bootstrap
os.environ.setdefault("OMP_NUM_THREADS", "1")
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
os.environ.setdefault("MKL_NUM_THREADS", "1")

_env_root = Path(sys.executable).resolve().parent
_lib_bin = _env_root / "Library" / "bin"
if _lib_bin.exists():
    os.environ["PATH"] = f"{_env_root};{_lib_bin};{_env_root / 'Scripts'};" + os.environ.get("PATH", "")
    if hasattr(os, "add_dll_directory"):
        os.add_dll_directory(str(_lib_bin))

import pymupdf as fitz
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch, FancyBboxPatch, Polygon, Rectangle
import numpy as np
import pandas as pd
from PIL import Image
from rdkit import Chem
from rdkit.Chem import rdDepictor

# Exact 5x2 column-major drug ordering matching Sun et al. IJBM 2025 Fig 8J
SUN2025_FIG8J_ORDER = [
    # (row, col, drug_key, display_name)
    (0, 0, "amlodipine", "Amlodipine"),
    (1, 0, "dronedarone", "Dronedarone"),
    (2, 0, "gabapentin", "Gabapentin"),
    (3, 0, "gabapentin-enacarbil", "Gabapentin-enacarbil"),
    (4, 0, "ibutilide", "Ibutilide"),
    (0, 1, "mibefradil", "Mibefradil"),
    (1, 1, "nimodipine", "Nimodipine"),
    (2, 1, "pregabalin", "Pregabalin"),
    (3, 1, "spironolactone", "Spironolactone"),
    (4, 1, "verapamil", "Verapamil"),
]

# Physical inch geometry (1:1 parity with original Fig 8J aspect ratio ~1.32)
CARD_W_IN = 5.10
CARD_H_IN = 1.48
COMP_W_IN = 10.70
COMP_H_IN = 8.10

# Atom element colors (LigPlot+ / publication 2D convention)
ELEM_COLORS = {
    "C": "#1A1A1A",
    "N": "#1D4ED8",
    "O": "#DC2626",
    "S": "#CA8A04",
    "Cl": "#15803D",
    "F": "#0D9488",
    "Br": "#991B1B",
    "P": "#EA580C",
}

PYMOL_WORKER_SRC = r'''
import json
import math
import sys
from pathlib import Path
from pymol import cmd

complex_pdb = Path(sys.argv[1])
inter_json = Path(sys.argv[2])
drug_name = sys.argv[3]
out_overview = Path(sys.argv[4])
out_zoom = Path(sys.argv[5])
out_meta = Path(sys.argv[6])
ov_w = int(sys.argv[7])
ov_h = int(sys.argv[8])
zm_w = int(sys.argv[9])
zm_h = int(sys.argv[10])

payload = json.loads(inter_json.read_text(encoding="utf-8"))
inter = payload["by_drug_best_enantiomer"][drug_name]
true_hbonds = inter.get("true_hbonds", [])

cmd.reinitialize()
cmd.load(str(complex_pdb), "cplx")

# Publication styling matched 1:1 to Sun 2025 Fig 8J eyedropper palette
cmd.bg_color("white")
cmd.set("ray_opaque_background", 1)
cmd.set("antialias", 2)
cmd.set("orthoscopic", 1)
cmd.set("depth_cue", 0)
cmd.set("ray_shadow", 0)
cmd.set("spec_reflect", 0.25)
cmd.set("cartoon_fancy_helices", 1)
cmd.set("cartoon_smooth_loops", 1)
cmd.set("cartoon_loop_radius", 0.22)
cmd.set("stick_radius", 0.23)
cmd.set("dash_color", "tv_yellow")
cmd.set("dash_width", 3.2)
cmd.set("dash_gap", 0.25)

cmd.set_color("sun_cyan", [0.00, 0.80, 0.85])
cmd.set_color("sun_magenta", [0.78, 0.02, 0.72])
cmd.set_color("sun_salmon", [0.80, 0.56, 0.56])
cmd.set_color("sun_lig_red", [0.80, 0.06, 0.08])

cmd.select("prot", "cplx and polymer.protein")
cmd.select("lig", "cplx and resn LIG")

def project_3d_to_2d(xyz, view, fov, W, H):
    dx = xyz[0] - view[12]
    dy = xyz[1] - view[13]
    dz = xyz[2] - view[14]
    cx = view[0]*dx + view[3]*dy + view[6]*dz + view[9]
    cy = view[1]*dx + view[4]*dy + view[7]*dz + view[10]
    half_h = abs(view[11]) * math.tan(math.radians(fov / 2.0))
    half_w = half_h * (W / float(H))
    u = (cx / half_w + 1.0) * 0.5 * W
    v = (1.0 - cy / half_h) * 0.5 * H
    return [round(u, 2), round(v, 2)]

# ---- 1. 3D OVERVIEW ----
cmd.hide("everything", "all")
cmd.show("cartoon", "prot")
cmd.color("sun_cyan", "prot and ss h")
cmd.color("sun_magenta", "prot and ss s")
cmd.color("sun_salmon", "prot and ss l+''")

cmd.show("sticks", "lig and not elem H")
cmd.color("sun_lig_red", "lig")
cmd.hide("everything", "elem H")

cmd.orient("prot")
cmd.turn("y", 8)
cmd.turn("x", -8)
cmd.zoom("prot or lig", 0.4)
cmd.viewport(ov_w, ov_h)
ov_view = cmd.get_view()
ov_fov = float(cmd.get("field_of_view"))

lig_model = cmd.get_model("lig and not elem H")
ov_lig_2d = [project_3d_to_2d(a.coord, ov_view, ov_fov, ov_w, ov_h) for a in lig_model.atom]
cmd.ray(ov_w, ov_h)
cmd.png(str(out_overview), dpi=600)

# ---- 2. 3D POCKET ZOOM ----
# Translucent protein cartoon matching Sun 2025 Fig 8J middle box
cmd.set("cartoon_transparency", 0.78, "prot")

hb_resis = []
seen_resi = set()
hb_midpoints = []
for i, hb in enumerate(true_hbonds):
    resi = str(hb["resnum"])
    resn = hb["resname"]
    ratom = hb["protein_atom_name"]
    lcoord = hb["ligand_atom_coord"]
    sel_r = f"prot and resi {resi}"
    if resi not in seen_resi:
        seen_resi.add(resi)
        hb_resis.append((resi, resn))
        cmd.show("sticks", f"{sel_r} and not elem H")
        cmd.color("sun_cyan", f"{sel_r} and elem C")
        cmd.color("blue", f"{sel_r} and elem N")
        cmd.color("red", f"{sel_r} and elem O")
        cmd.color("yellow", f"{sel_r} and elem S")
        cmd.hide("everything", f"{sel_r} and elem H")
    best_la = min(
        lig_model.atom,
        key=lambda a: (a.coord[0]-lcoord[0])**2 + (a.coord[1]-lcoord[1])**2 + (a.coord[2]-lcoord[2])**2,
    )
    r_m = cmd.get_model(f"{sel_r} and name {ratom}")
    if r_m.atom:
        rc = r_m.atom[0].coord
        lc = best_la.coord
        hb_midpoints.append({
            "text": f"{hb['distance_angstrom']:.2f} Å",
            "anchor_3d": [(rc[0]+lc[0])/2.0, (rc[1]+lc[1])/2.0, (rc[2]+lc[2])/2.0],
        })
    dname = f"hb_{i}"
    cmd.distance(dname, f"{sel_r} and name {ratom}", f"lig and index {best_la.index}")
    cmd.set("dash_color", "orange", dname)

cmd.hide("labels", "all")

if hb_resis:
    focus = "lig or (prot and resi " + "+".join(r[0] for r in hb_resis) + ")"
    pad_a = 2.8
else:
    focus = "lig"
    pad_a = 2.2

cmd.select("pocket_focus", focus)
cmd.orient("pocket_focus")
cmd.turn("x", 10)
cmd.turn("y", -8)
cmd.zoom("pocket_focus", pad_a)
cmd.viewport(zm_w, zm_h)
zm_view = cmd.get_view()
zm_fov = float(cmd.get("field_of_view"))

zm_lig_2d = [project_3d_to_2d(a.coord, zm_view, zm_fov, zm_w, zm_h) for a in lig_model.atom]
zm_res_labels = []
for resi, resn in hb_resis:
    m_r = cmd.get_model(f"prot and resi {resi} and not elem H")
    if m_r.atom:
        rc = [sum(a.coord[k] for a in m_r.atom)/len(m_r.atom) for k in range(3)]
        zm_res_labels.append({
            "text": f"{resn.capitalize()}{resi}",
            "anchor_2d": project_3d_to_2d(rc, zm_view, zm_fov, zm_w, zm_h),
        })
zm_hb_labels = [
    {"text": hm["text"], "anchor_2d": project_3d_to_2d(hm["anchor_3d"], zm_view, zm_fov, zm_w, zm_h)}
    for hm in hb_midpoints
]

out_meta.write_text(
    json.dumps({
        "ov_size": [ov_w, ov_h],
        "ov_lig_2d": ov_lig_2d,
        "zm_size": [zm_w, zm_h],
        "zm_lig_2d": zm_lig_2d,
        "zm_res_labels": zm_res_labels,
        "zm_hb_labels": zm_hb_labels,
    }, indent=2),
    encoding="utf-8",
)

cmd.ray(zm_w, zm_h)
cmd.png(str(out_zoom), dpi=600)
print(f"PYMOL_OK drug={drug_name} true_hb={len(true_hbonds)}")
'''


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def fmt_res_pretty(res_code: str) -> str:
    """Convert 'GLU391' -> 'Glu391' matching LigPlot+ / Sun 2025 convention."""
    resn = res_code[:3].capitalize()
    resi = res_code[3:]
    return f"{resn}{resi}"


def _box_overlaps(a: tuple[float, float, float, float], b: tuple[float, float, float, float], pad: float = 0.0) -> bool:
    return not (a[2] + pad < b[0] or b[2] + pad < a[0] or a[3] + pad < b[1] or b[3] + pad < a[1])


def draw_zoom_vector_annotations(ax, meta: dict) -> None:
    """Draw crisp vector H-bond residue & Å labels inside the 3D pocket zoom axes (data coords 0..W, H..0)."""
    W, H = meta["zm_size"]
    lig_pts = meta["zm_lig_2d"]
    if not meta["zm_res_labels"] and not meta["zm_hb_labels"]:
        return

    if lig_pts:
        lx = sum(p[0] for p in lig_pts) / len(lig_pts)
        ly = sum(p[1] for p in lig_pts) / len(lig_pts)
        lig_box = (
            min(p[0] for p in lig_pts) - W * 0.05,
            min(p[1] for p in lig_pts) - H * 0.05,
            max(p[0] for p in lig_pts) + W * 0.05,
            max(p[1] for p in lig_pts) + H * 0.05,
        )
    else:
        lx, ly = W * 0.5, H * 0.5
        lig_box = (lx - 50, ly - 50, lx + 50, ly + 50)

    placed: list[tuple[float, float, float, float]] = []
    # Reserve top-left corner for score badge
    placed.append((0.0, 0.0, W * 0.52, H * 0.16))

    def place_box(ax_pt, bw, bh, avoid_lig: bool, radii):
        px, py = ax_pt
        base_ang = math.atan2(py - ly, px - lx)
        offsets = [0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.1, -2.1, 2.6, -2.6, 3.14]
        for r in radii:
            best = None
            best_cost = 1e18
            for da in offsets:
                ang = base_ang + da
                cx = min(max(bw / 2 + W * 0.04, px + r * math.cos(ang)), W - bw / 2 - W * 0.04)
                cy = min(max(bh / 2 + H * 0.04, py + r * math.sin(ang)), H - bh / 2 - H * 0.04)
                cand = (cx - bw / 2, cy - bh / 2, cx + bw / 2, cy + bh / 2)
                if any(_box_overlaps(cand, b, pad=W * 0.025) for b in placed):
                    continue
                if avoid_lig and _box_overlaps(cand, lig_box, pad=W * 0.01):
                    continue
                cost = math.hypot(cx - px, cy - py) + abs(da) * W * 0.08
                if cost < best_cost:
                    best_cost = cost
                    best = cand
            if best is not None:
                placed.append(best)
                return best
        cx = min(max(bw / 2 + W * 0.04, px + W * 0.22), W - bw / 2 - W * 0.04)
        cy = min(max(bh / 2 + H * 0.04, py - H * 0.16), H - bh / 2 - H * 0.04)
        cand = (cx - bw / 2, cy - bh / 2, cx + bw / 2, cy + bh / 2)
        placed.append(cand)
        return cand

    # Place H-bond distance pills first
    for item in meta["zm_hb_labels"]:
        bw, bh = W * 0.24, H * 0.13
        box = place_box(item["anchor_2d"], bw, bh, avoid_lig=False, radii=[W * 0.12, W * 0.18, W * 0.25, W * 0.34])
        cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
        ax.plot([item["anchor_2d"][0], cx], [item["anchor_2d"][1], cy], color="#C25E00", lw=0.75, zorder=6)
        ax.text(
            cx, cy, item["text"],
            fontsize=6.0, fontweight="bold", color="#B45309",
            ha="center", va="center", zorder=8,
            bbox=dict(boxstyle="round,pad=0.16", facecolor="#FFFBEB", edgecolor="#D97706", lw=0.6),
        )

    # Place H-bonding residue labels
    for item in meta["zm_res_labels"]:
        bw, bh = W * 0.28, H * 0.14
        box = place_box(item["anchor_2d"], bw, bh, avoid_lig=True, radii=[W * 0.18, W * 0.26, W * 0.35, W * 0.44])
        cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
        ax.plot([item["anchor_2d"][0], cx], [item["anchor_2d"][1], cy], color="#0E7490", lw=0.75, zorder=6)
        ax.text(
            cx, cy, item["text"],
            fontsize=6.2, fontweight="bold", color="#0F172A",
            ha="center", va="center", zorder=8,
            bbox=dict(boxstyle="round,pad=0.16", facecolor="white", edgecolor="#0891B2", lw=0.65),
        )


def draw_spoked_arc(ax, cx: float, cy: float, target_x: float, target_y: float, radius: float, color: str) -> None:
    """Draw a crisp LigPlot+-style spoked eyelash arc facing toward (target_x, target_y)."""
    ang_mid = math.atan2(target_y - cy, target_x - cx)
    span = math.radians(110)
    thetas = np.linspace(ang_mid - span / 2, ang_mid + span / 2, 24)
    ax.plot(cx + radius * np.cos(thetas), cy + radius * np.sin(thetas), color=color, lw=0.85, zorder=5)
    # 7 outward radiating spokes facing the ligand
    spoke_angles = np.linspace(ang_mid - span / 2 + 0.08, ang_mid + span / 2 - 0.08, 7)
    for sa in spoke_angles:
        x0, y0 = cx + radius * math.cos(sa), cy + radius * math.sin(sa)
        x1, y1 = cx + (radius * 1.48) * math.cos(sa), cy + (radius * 1.48) * math.sin(sa)
        ax.plot([x0, x1], [y0, y1], color=color, lw=0.62, zorder=5)


def draw_2d_prolif_panel(ax, lig_sdf: Path, inter: dict) -> None:
    """Draw true-vector LigPlot+-style 2D interaction diagram on Matplotlib axes (coords [-1, 1] x [-1, 1]).
    - RDKit 2D ball-and-stick ligand centered cleanly in [-0.46, 0.46].
    - ProLIF true chemical H-bonds: green dashed line (#15803D) + Å distance + green residue label.
    - Non-H-bond polar contacts: steel-blue spoked arc (#2563EB) + blue label (NEVER green H-bond dash!).
    - ProLIF hydrophobic contacts: crimson LigPlot+ spoked eyelash arc (#C82333) + dark label.
    """
    ax.set_xlim(-1.0, 1.0)
    ax.set_ylim(-1.0, 1.0)
    ax.set_aspect("equal")
    ax.set_xticks([])
    ax.set_yticks([])
    for sp in ax.spines.values():
        sp.set_edgecolor("#111111")
        sp.set_linewidth(1.15)
    ax.set_facecolor("white")

    mol_3d = Chem.SDMolSupplier(str(lig_sdf), removeHs=False)[0]
    mol_2d = Chem.RemoveHs(mol_3d)
    rdDepictor.SetPreferCoordGen(True)
    rdDepictor.Compute2DCoords(mol_2d)
    conf2 = mol_2d.GetConformer()

    pts = np.array([[conf2.GetAtomPosition(i).x, conf2.GetAtomPosition(i).y] for i in range(mol_2d.GetNumAtoms())], dtype=float)
    # Center & scale ligand cleanly into inner box radius ~0.37 so peripheral arcs & labels have ample margin
    pmin, pmax = pts.min(axis=0), pts.max(axis=0)
    center = (pmin + pmax) / 2.0
    pts = pts - center
    max_ext = max(float(np.max(np.abs(pts[:, 0]))), float(np.max(np.abs(pts[:, 1]))), 1e-6)
    scale = 0.37 / max_ext
    pts = pts * scale

    # Draw covalent bonds (single/double/triple/aromatic)
    for bond in mol_2d.GetBonds():
        i, j = bond.GetBeginAtomIdx(), bond.GetEndAtomIdx()
        x0, y0 = pts[i]
        x1, y1 = pts[j]
        bt = bond.GetBondType()
        dx, dy = x1 - x0, y1 - y0
        blen = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / blen, dx / blen
        if bt == Chem.BondType.DOUBLE:
            off = 0.017
            ax.plot([x0 + nx * off, x1 + nx * off], [y0 + ny * off, y1 + ny * off], color="#1E293B", lw=0.85, zorder=2)
            ax.plot([x0 - nx * off, x1 - nx * off], [y0 - ny * off, y1 - ny * off], color="#1E293B", lw=0.85, zorder=2)
        elif bt == Chem.BondType.TRIPLE:
            for sgn in (-1, 0, 1):
                off = 0.020 * sgn
                ax.plot([x0 + nx * off, x1 + nx * off], [y0 + ny * off, y1 + ny * off], color="#1E293B", lw=0.72, zorder=2)
        elif bt == Chem.BondType.AROMATIC:
            ax.plot([x0, x1], [y0, y1], color="#1E293B", lw=1.05, zorder=2)
            off = 0.018
            ax.plot([x0 + nx * off, x1 + nx * off], [y0 + ny * off, y1 + ny * off], color="#475569", lw=0.65, ls="--", zorder=2)
        else:
            ax.plot([x0, x1], [y0, y1], color="#1E293B", lw=0.95, zorder=2)

    # Draw atom spheres (LigPlot+ ball-and-stick style)
    for idx, atom in enumerate(mol_2d.GetAtoms()):
        sym = atom.GetSymbol()
        col = ELEM_COLORS.get(sym, "#334155")
        sz = 14 if sym == "C" else 22
        ax.scatter([pts[idx, 0]], [pts[idx, 1]], s=sz, color=col, edgecolor="white", linewidth=0.35, zorder=4)

    # Collect interaction nodes around perimeter:
    # 1. True ProLIF H-bonds (highest priority, anchored to exact ligand_atom_index)
    # 2. Non-H-bond polar contacts (unique residues not already listed as true H-bond, capped cleanly)
    # 3. ProLIF hydrophobic contacts (unique residues not already listed, capped cleanly at max 7 total peripheral nodes)
    nodes: list[dict] = []
    used_res: set[str] = set()

    for hb in inter.get("true_hbonds", []):
        l_idx = int(hb["ligand_atom_index"])
        if l_idx >= len(pts):
            l_idx = 0
        ax_pt = pts[l_idx]
        pref_ang = math.atan2(ax_pt[1], ax_pt[0]) if math.hypot(ax_pt[0], ax_pt[1]) > 0.05 else 0.4
        nodes.append({
            "kind": "hbond",
            "residue": hb["residue"],
            "label": fmt_res_pretty(hb["residue"]),
            "dist": f"{hb['distance_angstrom']:.2f} Å",
            "lig_pt": ax_pt,
            "pref_ang": pref_ang,
        })
        used_res.add(hb["residue"])

    # Polar contacts (deduplicated per residue, shortest distance)
    pol_best: dict[str, dict] = {}
    for p in inter.get("polar_contacts", []):
        r = p["residue"]
        if r in used_res:
            continue
        if r not in pol_best or p["distance_angstrom"] < pol_best[r]["distance_angstrom"]:
            pol_best[r] = p
    for r, p in sorted(pol_best.items(), key=lambda kv: kv[1]["distance_angstrom"]):
        l_idx = int(p.get("ligand_atom_index", 0))
        if l_idx >= len(pts):
            l_idx = 0
        ax_pt = pts[l_idx]
        pref_ang = math.atan2(ax_pt[1], ax_pt[0]) if math.hypot(ax_pt[0], ax_pt[1]) > 0.05 else 1.2
        nodes.append({
            "kind": "polar",
            "residue": r,
            "label": fmt_res_pretty(r),
            "lig_pt": ax_pt,
            "pref_ang": pref_ang,
        })
        used_res.add(r)

    # Hydrophobic contacts (ProLIF)
    for h in inter.get("hydrophobic_contacts", []):
        r = h["residue"]
        if r in used_res:
            continue
        # Spread evenly around available slots
        nodes.append({
            "kind": "hydrophobic",
            "residue": r,
            "label": fmt_res_pretty(r),
            "lig_pt": np.array([0.0, 0.0]),
            "pref_ang": None,
        })
        used_res.add(r)

    # Limit total peripheral symbols to 8 max so zero crowding at 1:1 print scale
    nodes = nodes[:8]
    n_tot = len(nodes)
    if n_tot == 0:
        return

    # Deterministic angular slot assignment around the ellipse (rx=0.73, ry=0.73) minimizing angular error
    # while guaranteeing minimum angular separation >= 2*pi / max(n_tot, 6)
    slot_angles = np.linspace(0.0, 2.0 * math.pi, n_tot, endpoint=False) + math.pi / 6.0
    assigned = [None] * n_tot
    taken_slots: set[int] = set()

    # Assign anchored nodes (hbond & polar) first to their nearest free slot
    for node in [n for n in nodes if n["pref_ang"] is not None]:
        pa = node["pref_ang"] % (2.0 * math.pi)
        best_s = min(
            (s for s in range(n_tot) if s not in taken_slots),
            key=lambda s: min(abs(slot_angles[s] - pa), 2 * math.pi - abs(slot_angles[s] - pa)),
        )
        assigned[best_s] = node
        taken_slots.add(best_s)

    # Fill remaining slots with hydrophobic nodes
    rem_nodes = [n for n in nodes if n["pref_ang"] is None]
    for s in range(n_tot):
        if assigned[s] is None and rem_nodes:
            assigned[s] = rem_nodes.pop(0)

    placed_hb_lbls: list[tuple[float, float]] = []

    for s, node in enumerate(assigned):
        if node is None:
            continue
        ang = float(slot_angles[s])

        if node["kind"] == "hbond":
            # Green H-bond residue pills sit near outer perimeter while staying strictly inside frame
            nx = max(-0.74, min(0.74, 0.76 * math.cos(ang)))
            ny = max(-0.82, min(0.82, 0.78 * math.sin(ang)))
            lx, ly = float(node["lig_pt"][0]), float(node["lig_pt"][1])
            ax.plot([lx, nx], [ly, ny], color="#15803D", lw=1.05, ls="--", zorder=6)

            # Place Å distance label at t=0.40 along ligand->residue segment with collision avoidance
            dx, dy = nx - lx, ny - ly
            seg_len = math.hypot(dx, dy) or 1.0
            px_u, py_u = -dy / seg_len, dx / seg_len
            t_pos = 0.38 if seg_len < 0.65 else 0.44
            mx = lx + dx * t_pos
            my = ly + dy * t_pos
            # Nudge perpendicular if too close to pill center or a previously placed H-bond distance label
            for shift in (0.0, 0.11, -0.11, 0.18, -0.18):
                cx = max(-0.78, min(0.78, mx + px_u * shift))
                cy = max(-0.86, min(0.86, my + py_u * shift))
                far_from_pill = math.hypot(cx - nx, cy - ny) >= 0.24
                far_from_prev = all(math.hypot(cx - ox0, cy - oy0) >= 0.22 for ox0, oy0 in placed_hb_lbls)
                if far_from_pill and far_from_prev:
                    mx, my = cx, cy
                    break
            placed_hb_lbls.append((mx, my))

            ax.text(
                mx, my, node["dist"],
                fontsize=5.2, fontweight="bold", color="#15803D",
                ha="center", va="center", zorder=10,
                bbox=dict(boxstyle="round,pad=0.09", facecolor="white", edgecolor="none", alpha=0.92),
            )
            # Residue pill in crisp green (distinct from spoked arcs)
            ax.text(
                nx, ny, node["label"],
                fontsize=5.6, fontweight="bold", color="#14532D",
                ha="center", va="center", zorder=9,
                bbox=dict(boxstyle="round,pad=0.16", facecolor="#F0FDF4", edgecolor="#15803D", lw=0.75),
            )
        else:
            # Spoked eyelash arcs pulled comfortably inward so outer labels NEVER touch left/right borders
            nx = 0.59 * math.cos(ang)
            ny = 0.63 * math.sin(ang)
            if node["kind"] == "polar":
                lx, ly = float(node["lig_pt"][0]), float(node["lig_pt"][1])
                draw_spoked_arc(ax, nx, ny, lx, ly, radius=0.064, color="#2563EB")
                lbl_color, lbl_weight = "#1D4ED8", "bold"
            else:
                draw_spoked_arc(ax, nx, ny, 0.0, 0.0, radius=0.064, color="#C82333")
                lbl_color, lbl_weight = "#222222", "normal"

            # For near-horizontal slots (|cos| > 0.68), stack text slightly above/below arc to keep inside x in [-0.73, 0.73]
            if abs(math.cos(ang)) > 0.68:
                ox = nx + 0.04 * math.copysign(1.0, math.cos(ang))
                oy = ny + (0.145 if ny >= 0 else -0.145)
            else:
                ox = nx + 0.13 * math.cos(ang)
                oy = ny + 0.145 * math.sin(ang)
            ox = max(-0.73, min(0.73, ox))
            oy = max(-0.86, min(0.86, oy))
            ax.text(
                ox, oy, node["label"],
                fontsize=5.3, fontweight=lbl_weight, color=lbl_color,
                ha="center", va="center", zorder=8,
                bbox=dict(boxstyle="round,pad=0.05", facecolor="white", edgecolor="none", alpha=0.84),
            )


def compose_single_drug_atomic_card(
    drug_key: str,
    display_name: str,
    score_row: pd.Series,
    inter: dict,
    ov_png: Path,
    zm_png: Path,
    meta: dict,
    lig_sdf: Path,
    out_pdf: Path,
    out_png: Path,
    dpi: int = 600,
) -> None:
    """Compose one atomic drug card (5.10 x 1.48 in) with 3D overview + black ROI zoom trapezoid
    + 3D pocket zoom + arrow + true-vector 2D ProLIF/RDKit interaction diagram."""
    fig = plt.figure(figsize=(CARD_W_IN, CARD_H_IN), dpi=dpi, facecolor="white")

    # Normalized figure coordinates (card fixed at 5.10 x 1.48 in, 10.70 x 8.10 in composite):
    # - Left 3D overview enlarged so cyan receptor silhouette spans ~13.9% of composite width (matching Sun 2025 13.6-13.9%)
    # - Middle 3D pocket zoom: 1.204 x 1.184 in
    # - Right 2D ProLIF box: exact 1.362 x 1.362 in square (unchanged size, zero clipping)
    ov_rect = [0.004, 0.015, 0.404, 0.970]
    zm_rect = [0.436, 0.04, 0.236, 0.80]
    d2_rect = [0.720, 0.04, 0.267, 0.92]

    # 1. Left: 3D Overview + ROI square + trapezoid connector lines to middle zoom box
    # Deterministically tight-frame the PyMOL overview around the protein+ligand foreground to match
    # ov_rect's exact aspect ratio so cyan receptor silhouette hits ~13.9% of composite width cleanly
    ax_ov = fig.add_axes(ov_rect)
    im_ov_raw = np.asarray(Image.open(ov_png).convert("RGB"))
    raw_h, raw_w = im_ov_raw.shape[:2]
    ov_pts_raw = meta["ov_lig_2d"]

    r_ch, g_ch, b_ch = im_ov_raw[:, :, 0].astype(int), im_ov_raw[:, :, 1].astype(int), im_ov_raw[:, :, 2].astype(int)
    cyan_mask = (g_ch > 130) & (b_ch > 130) & (r_ch < 110)
    fg_mask = (im_ov_raw < 248).any(axis=2)
    cy_cols = np.where(cyan_mask.any(axis=0))[0]
    fg_cols = np.where(fg_mask.any(axis=0))[0]
    fg_rows = np.where(fg_mask.any(axis=1))[0]

    ov_target_aspect = (ov_rect[2] * CARD_W_IN) / (ov_rect[3] * CARD_H_IN)
    if len(cy_cols) and len(fg_cols) and len(fg_rows):
        cyan_w_raw = float(cy_cols[-1] - cy_cols[0] + 1)
        # Target cyan_w / canvas_w = 0.720 -> cyan_w / W_comp = 0.720 * 0.404 * (5.10 / 10.70) = 13.86%
        target_canvas_w = int(round(cyan_w_raw / 0.720))
        fg_w_raw = int(fg_cols[-1] - fg_cols[0] + 1)
        fg_h_raw = int(fg_rows[-1] - fg_rows[0] + 1)
        # Ensure full protein + ligand + ROI box padding fits vertically & horizontally without clipping
        min_canvas_w_from_h = int(math.ceil((fg_h_raw * 1.14) * ov_target_aspect))
        min_canvas_w_from_w = int(math.ceil(fg_w_raw * 1.12))
        canvas_w = max(target_canvas_w, min_canvas_w_from_h, min_canvas_w_from_w)
        canvas_h = int(round(canvas_w / ov_target_aspect))

        # Place foreground left-biased slightly (left pad ~5% of canvas_w) leaving ample right space for ROI box
        left_pad = max(int(round(canvas_w * 0.045)), (canvas_w - fg_w_raw) // 3)
        top_pad = max(6, (canvas_h - fg_h_raw) // 2)
        fg_crop = im_ov_raw[fg_rows[0]:fg_rows[-1] + 1, fg_cols[0]:fg_cols[-1] + 1]
        canvas = np.full((canvas_h, canvas_w, 3), 255, dtype=np.uint8)
        ch, cw = fg_crop.shape[:2]
        y_dst = max(0, min(canvas_h - ch, top_pad))
        x_dst = max(0, min(canvas_w - cw, left_pad))
        canvas[y_dst:y_dst + ch, x_dst:x_dst + cw] = fg_crop

        im_ov = canvas
        ov_w, ov_h = canvas_w, canvas_h
        dx_shift = x_dst - int(fg_cols[0])
        dy_shift = y_dst - int(fg_rows[0])
        ov_pts = [[p[0] + dx_shift, p[1] + dy_shift] for p in ov_pts_raw]
    else:
        im_ov = im_ov_raw
        ov_w, ov_h = raw_w, raw_h
        ov_pts = ov_pts_raw

    ax_ov.imshow(im_ov)
    ax_ov.set_axis_off()

    if ov_pts:
        xs = [p[0] for p in ov_pts]
        ys = [p[1] for p in ov_pts]
        pad_x = max((max(xs) - min(xs)) * 0.34, ov_w * 0.085)
        pad_y = max((max(ys) - min(ys)) * 0.34, ov_h * 0.115)
        rx0 = max(4.0, min(xs) - pad_x)
        rx1 = min(ov_w - 4.0, max(xs) + pad_x)
        ry0 = max(4.0, min(ys) - pad_y)
        ry1 = min(ov_h - 4.0, max(ys) + pad_y)
        ax_ov.add_patch(Rectangle((rx0, ry0), rx1 - rx0, ry1 - ry0, fill=False, edgecolor="#111111", lw=1.0, zorder=10))
        # Convert ROI right-top & right-bottom corners to figure coordinates for trapezoid zoom lines
        # Image y=0 is top, y=ov_h is bottom inside ax_ov
        fx_r = ov_rect[0] + ov_rect[2] * (rx1 / ov_w)
        fy_top = ov_rect[1] + ov_rect[3] * (1.0 - ry0 / ov_h)
        fy_bot = ov_rect[1] + ov_rect[3] * (1.0 - ry1 / ov_h)
        fig.lines.append(
            plt.Line2D([fx_r, zm_rect[0]], [fy_top, zm_rect[1] + zm_rect[3]], transform=fig.transFigure, color="#111111", lw=0.85)
        )
        fig.lines.append(
            plt.Line2D([fx_r, zm_rect[0]], [fy_bot, zm_rect[1]], transform=fig.transFigure, color="#111111", lw=0.85)
        )

    # 2. Middle: 3D Pocket Zoom + Drug Title + Score Badge
    ax_zm = fig.add_axes(zm_rect)
    im_zm = np.asarray(Image.open(zm_png).convert("RGB"))
    ax_zm.imshow(im_zm)
    ax_zm.set_xticks([])
    ax_zm.set_yticks([])
    for sp in ax_zm.spines.values():
        sp.set_edgecolor("#111111")
        sp.set_linewidth(1.15)
    draw_zoom_vector_annotations(ax_zm, meta)

    # Clean dark-ink Vina score badge inside top-left of zoom box (true Unicode minus U+2212)
    score_val = float(score_row["best_affinity_kcal_mol"])
    score_str = f"\u2212{abs(score_val):.2f} kcal/mol" if score_val < 0 else f"{score_val:.2f} kcal/mol"
    ax_zm.text(
        0.03, 0.96, score_str,
        transform=ax_zm.transAxes,
        fontsize=6.2, fontweight="bold", color="#111111",
        ha="left", va="top", zorder=9,
        bbox=dict(boxstyle="round,pad=0.14", facecolor="white", edgecolor="none", alpha=0.85),
    )

    # Drug title centered directly above middle zoom box (exact Sun 2025 placement)
    enant = str(score_row["best_enantiomer"])
    title_txt = f"{display_name} ({enant})" if enant in ("R", "S") else display_name
    title_fs = 7.7 if len(title_txt) > 18 else 8.6
    fig.text(
        zm_rect[0] + zm_rect[2] / 2.0,
        zm_rect[1] + zm_rect[3] + 0.035,
        title_txt,
        fontsize=title_fs, fontweight="bold", color="#111111",
        ha="center", va="bottom", family="DejaVu Sans",
    )

    # 3. Crisp black right-pointing arrow between middle zoom box and 2D interaction box
    arr = FancyArrowPatch(
        (zm_rect[0] + zm_rect[2] + 0.008, zm_rect[1] + zm_rect[3] * 0.50),
        (d2_rect[0] - 0.008, zm_rect[1] + zm_rect[3] * 0.50),
        transform=fig.transFigure,
        arrowstyle="-|>,head_length=4.5,head_width=2.8",
        color="#111111",
        lw=1.15,
    )
    fig.patches.append(arr)

    # 4. Right: True-vector 2D ProLIF/RDKit Interaction Diagram
    ax_2d = fig.add_axes(d2_rect)
    draw_2d_prolif_panel(ax_2d, lig_sdf, inter)

    out_pdf.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_pdf, format="pdf", facecolor="white")
    fig.savefig(out_png, format="png", dpi=dpi, facecolor="white")
    plt.close(fig)


def compose_5x2_fig08j(atomic_pdfs: dict[str, Path], out_pdf: Path, out_png: Path, dpi: int = 400) -> None:
    """Losslessly impose all 10 atomic drug PDFs at 1:1 scale (zero rescaling!) into the
    5x2 Sun 2025 Fig 8J composite PDF inside a crisp black dashed outer frame using PyMuPDF."""
    W_pt = COMP_W_IN * 72.0
    H_pt = COMP_H_IN * 72.0
    card_w_pt = CARD_W_IN * 72.0
    card_h_pt = CARD_H_IN * 72.0

    doc = fitz.open()
    page = doc.new_page(width=W_pt, height=H_pt)

    # Generous inset so atomic card canvases never overlap the dashed outer border
    pad_x = 10.0
    pad_top = 10.0
    pad_bot = 24.0
    margin_x = (W_pt - 2 * pad_x - 2 * card_w_pt) / 3.0
    margin_y = (H_pt - pad_top - pad_bot - 5 * card_h_pt) / 6.0

    for row, col, drug_key, _ in SUN2025_FIG8J_ORDER:
        x0 = pad_x + margin_x + col * (card_w_pt + margin_x)
        y0 = pad_top + margin_y + row * (card_h_pt + margin_y)
        target = fitz.Rect(x0, y0, x0 + card_w_pt, y0 + card_h_pt)
        src = fitz.open(str(atomic_pdfs[drug_key]))
        # 1:1 lossless vector imposition (source PDF size == card_w_pt x card_h_pt)
        page.show_pdf_page(target, src, 0)
        src.close()

    # Draw outer dashed border AFTER show_pdf_page so it is 100% crisp and unbroken on all 4 sides
    outer_rect = fitz.Rect(6.0, 6.0, W_pt - 6.0, H_pt - 6.0)
    shape = page.new_shape()
    shape.draw_rect(outer_rect)
    shape.finish(color=(0.15, 0.15, 0.15), width=0.95, dashes="[4 3] 0")
    shape.commit()

    # Compact, clean 2D visual legend strip rendered as pure vector PDF via Matplotlib (native Unicode ≤, –, Å)
    leg_h_in = 0.28
    fig_leg = plt.figure(figsize=(COMP_W_IN - 0.20, leg_h_in), facecolor="none")
    ax_l = fig_leg.add_axes([0.0, 0.0, 1.0, 1.0])
    ax_l.set_xlim(0.0, 10.5)
    ax_l.set_ylim(0.0, 1.0)
    ax_l.set_axis_off()

    # 1. Green dashed H-bond key
    ax_l.plot([1.25, 1.65], [0.50, 0.50], color="#15803D", lw=1.4, ls="--")
    ax_l.text(1.75, 0.50, "True H-bond (ProLIF, D\u2013A \u2264 3.5 \u00c5)", fontsize=7.6, color="#14532D", va="center", ha="left", family="DejaVu Sans")

    # 2. Blue spoked-arc Polar contact key
    th = np.linspace(-math.pi * 0.32, math.pi * 0.32, 20)
    ax_l.plot(4.78 + 0.09 * np.cos(th), 0.50 + 0.24 * np.sin(th), color="#2563EB", lw=1.1)
    for sa in np.linspace(-math.pi * 0.28, math.pi * 0.28, 5):
        ax_l.plot([4.78 + 0.09 * math.cos(sa), 4.78 + 0.14 * math.cos(sa)], [0.50 + 0.24 * math.sin(sa), 0.50 + 0.38 * math.sin(sa)], color="#2563EB", lw=0.75)
    ax_l.text(5.02, 0.50, "Polar contact (non-H-bond, \u2264 3.5 \u00c5)", fontsize=7.6, color="#1D4ED8", va="center", ha="left", family="DejaVu Sans")

    # 3. Red spoked-arc Hydrophobic contact key
    ax_l.plot(7.92 + 0.09 * np.cos(th), 0.50 + 0.24 * np.sin(th), color="#C82333", lw=1.1)
    for sa in np.linspace(-math.pi * 0.28, math.pi * 0.28, 5):
        ax_l.plot([7.92 + 0.09 * math.cos(sa), 7.92 + 0.14 * math.cos(sa)], [0.50 + 0.24 * math.sin(sa), 0.50 + 0.38 * math.sin(sa)], color="#C82333", lw=0.75)
    ax_l.text(8.16, 0.50, "Hydrophobic contact", fontsize=7.6, color="#B91C1C", va="center", ha="left", family="DejaVu Sans")

    buf = io.BytesIO()
    fig_leg.savefig(buf, format="pdf", transparent=True)
    plt.close(fig_leg)
    leg_doc = fitz.open(stream=buf.getvalue(), filetype="pdf")
    leg_rect = fitz.Rect(7.2, H_pt - 27.0, W_pt - 7.2, H_pt - 27.0 + leg_h_in * 72.0)
    page.show_pdf_page(leg_rect, leg_doc, 0)
    leg_doc.close()

    doc.save(str(out_pdf), garbage=4, deflate=True)
    pix = page.get_pixmap(dpi=dpi, alpha=False)
    pix.save(str(out_png))
    doc.close()


def main() -> int:
    parser = argparse.ArgumentParser(description="Render Sun 2025 Fig 8J 3D PyMOL + 2D ProLIF atomic panels.")
    parser.add_argument("--cadd-dir", required=True, type=Path, help="Frozen 01_analysis/cadd directory (read-only)")
    parser.add_argument("--out-dir", required=True, type=Path, help="Output directory (01_analysis/cadd/figures/fig08j)")
    parser.add_argument("--dpi", type=int, default=600, help="Atomic PNG output DPI (default 600)")
    args = parser.parse_args()

    cadd_dir = args.cadd_dir.resolve()
    out_dir = args.out_dir.resolve()
    atomic_dir = out_dir / "atomic_panels"
    tmp_pymol_dir = out_dir / "_pymol_raw"
    atomic_dir.mkdir(parents=True, exist_ok=True)
    tmp_pymol_dir.mkdir(parents=True, exist_ok=True)

    scores_df = pd.read_csv(cadd_dir / "docking_scores_10drugs.tsv", sep="\t").set_index("drug_name")
    inter_json_path = cadd_dir / "interactions_10drugs.json"
    inter_all = json.loads(inter_json_path.read_text(encoding="utf-8"))["by_drug_best_enantiomer"]

    worker_py = tmp_pymol_dir / "_pymol_fig08j_worker.py"
    worker_py.write_text(PYMOL_WORKER_SRC, encoding="utf-8")

    env = os.environ.copy()
    env["QT_QPA_PLATFORM"] = "offscreen"
    env["OMP_NUM_THREADS"] = "1"
    env["OPENBLAS_NUM_THREADS"] = "1"
    env["MKL_NUM_THREADS"] = "1"
    if _lib_bin.exists():
        env["PATH"] = f"{_env_root};{_lib_bin};{_env_root / 'Scripts'};" + env.get("PATH", "")

    # High-res PyMOL overview & zoom pixel budgets (>=600 DPI physical sub-box sizes after tight framing)
    ov_w, ov_h = 1360, 960
    zm_w, zm_h = 800, 780

    atomic_pdfs: dict[str, Path] = {}
    manifest_panels = []

    for row, col, drug_key, display_name in SUN2025_FIG8J_ORDER:
        srow = scores_df.loc[drug_key]
        best_iso = str(srow["best_iso_id"])
        cplx_pdb = cadd_dir / "complexes" / f"{drug_key}_top1_complex.pdb"
        lig_sdf = cadd_dir / "complexes" / f"{best_iso}_top1_ligand.sdf"
        if not lig_sdf.exists():
            lig_sdf = cadd_dir / "complexes" / f"{drug_key}_top1_ligand.sdf"

        ov_png = tmp_pymol_dir / f"{drug_key}_ov.png"
        zm_png = tmp_pymol_dir / f"{drug_key}_zm.png"
        meta_json = tmp_pymol_dir / f"{drug_key}_meta.json"

        cmd = [
            sys.executable, "-m", "pymol", "-cq", str(worker_py), "--",
            str(cplx_pdb), str(inter_json_path), drug_key,
            str(ov_png), str(zm_png), str(meta_json),
            str(ov_w), str(ov_h), str(zm_w), str(zm_h),
        ]
        res = subprocess.run(cmd, capture_output=True, text=True, env=env, check=True)
        print(f"  [{row+1},{col+1}] {res.stdout.strip()}", flush=True)

        meta = json.loads(meta_json.read_text(encoding="utf-8"))
        out_pdf = atomic_dir / f"fig08j_{drug_key}.pdf"
        out_png = atomic_dir / f"fig08j_{drug_key}.png"
        compose_single_drug_atomic_card(
            drug_key=drug_key,
            display_name=display_name,
            score_row=srow,
            inter=inter_all[drug_key],
            ov_png=ov_png,
            zm_png=zm_png,
            meta=meta,
            lig_sdf=lig_sdf,
            out_pdf=out_pdf,
            out_png=out_png,
            dpi=args.dpi,
        )
        atomic_pdfs[drug_key] = out_pdf

        im_check = Image.open(out_png)
        manifest_panels.append({
            "grid_row": row + 1,
            "grid_col": col + 1,
            "drug_key": drug_key,
            "display_name": display_name,
            "best_enantiomer": str(srow["best_enantiomer"]),
            "best_iso_id": best_iso,
            "best_affinity_kcal_mol": float(srow["best_affinity_kcal_mol"]),
            "n_true_hbonds": int(srow["n_hbonds"]),
            "true_hbond_residues": str(srow["hbond_residues"]),
            "true_hbond_atom_pairs": str(srow["hbond_atom_pairs"]),
            "n_polar_contacts": int(srow["n_polar_contacts"]),
            "polar_contacts": str(srow["polar_contacts"]),
            "n_hydrophobic": int(srow["n_hydrophobic"]),
            "hydrophobic_residues": str(srow["hydrophobic_residues"]),
            "width_in": CARD_W_IN,
            "height_in": CARD_H_IN,
            "png_px": [im_check.width, im_check.height],
            "png_dpi": args.dpi,
            "pdf_relpath": f"01_analysis/cadd/figures/fig08j/atomic_panels/{out_pdf.name}",
            "pdf_sha256": sha256_file(out_pdf),
            "png_relpath": f"01_analysis/cadd/figures/fig08j/atomic_panels/{out_png.name}",
            "png_sha256": sha256_file(out_png),
        })

    # Clean up raw intermediate PyMOL temp files so output dir is spotless
    for p in tmp_pymol_dir.glob("*"):
        p.unlink(missing_ok=True)
    tmp_pymol_dir.rmdir()

    comp_pdf = out_dir / "fig08j_composite.pdf"
    comp_png = out_dir / "fig08j_composite.png"
    compose_5x2_fig08j(atomic_pdfs, comp_pdf, comp_png, dpi=400)
    im_comp = Image.open(comp_png)

    # Also build 2 zoomed 5-panel contact sheets (left col 5 drugs + right col 5 drugs) for crisp 1:1 visual QA
    for sheet_idx, col_filter in [(1, 0), (2, 1)]:
        sheet_imgs = [
            Image.open(atomic_dir / f"fig08j_{dk}.png").convert("RGB")
            for r, c, dk, _ in SUN2025_FIG8J_ORDER if c == col_filter
        ]
        sw = max(im.width for im in sheet_imgs)
        sh = sum(im.height for im in sheet_imgs) + 20 * (len(sheet_imgs) + 1)
        canvas = Image.new("RGB", (sw + 40, sh), (255, 255, 255))
        y = 20
        for im in sheet_imgs:
            canvas.paste(im, (20, y))
            y += im.height + 20
        canvas.save(out_dir / f"fig08j_qa_col{sheet_idx}_contact_sheet.png", dpi=(300, 300))

    manifest = {
        "schema_version": 1,
        "created_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "figure_panel": "Fig 8J",
        "paper_id": "2025-sun-hcc-cacnb1",
        "renderer_script": "src/cadd/render_fig08j_panels.py",
        "frozen_inputs_sha256": {
            "docking_scores_10drugs.tsv": sha256_file(cadd_dir / "docking_scores_10drugs.tsv"),
            "interactions_10drugs.json": sha256_file(inter_json_path),
            "receptor_cacnb1_7vfs_chainC.pdbqt": sha256_file(cadd_dir / "receptor_cacnb1_7vfs_chainC.pdbqt"),
        },
        "composite": {
            "grid": "5x2_column_major_matching_Sun2025_Fig8J",
            "width_in": COMP_W_IN,
            "height_in": COMP_H_IN,
            "imposition_scale": 1.0,
            "pdf_relpath": "01_analysis/cadd/figures/fig08j/fig08j_composite.pdf",
            "pdf_sha256": sha256_file(comp_pdf),
            "png_relpath": "01_analysis/cadd/figures/fig08j/fig08j_composite.png",
            "png_px": [im_comp.width, im_comp.height],
            "png_dpi": 400,
            "png_sha256": sha256_file(comp_png),
        },
        "atomic_panels": manifest_panels,
        "companion_notes_relpath": "01_analysis/cadd/figures/fig08j/fig08j_notes.md",
    }
    (out_dir / "fig08j_handoff_manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    print(
        f"FIG08J_RENDER_COMPLETE atomic=10 composite={COMP_W_IN}x{COMP_H_IN}in "
        f"pdf_sha256={manifest['composite']['pdf_sha256'][:16]}",
        flush=True,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
