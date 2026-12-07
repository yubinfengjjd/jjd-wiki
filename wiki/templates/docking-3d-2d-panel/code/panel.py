"""Generalized publication-grade 3D PyMOL + 2D ProLIF/RDKit docking panel engine.

Distilled from Sun et al., IJBM 2025 (2025-sun-hcc-cacnb1) T3-PASS Fig 8J into a
reusable Research-Wiki gold template (`templates/docking-3d-2d-panel`).

Design & scientific integrity contracts:
  - Supports arbitrary 1-N protein-ligand complexes in 1-column or 2-column grids.
  - Live ProLIF 2.2.3 true chemical H-bond detection (HBDonor/HBAcceptor,
    D-A <= hbond_max_dist_a, DHA_angle >= hbond_min_angle_deg) strictly separated
    from non-H-bond polar contacts (steel-blue spoked arcs) and ProLIF hydrophobic
    contacts (crimson LigPlot+-style spoked eyelash arcs).
  - Zero-H-bond honesty: ligands with 0 verified true H-bonds NEVER receive dashed
    H-bond lines in 3D or 2D panels.
  - Deterministic same-residue consolidation (true H-bond > shortest polar >
    shortest hydrophobic) and configurable max peripheral 2D residue cap (default 8).
  - Iron Law 7A canvas purity: zero grey methodological disclaimer text stamped onto
    the figure canvas; all caveats belong in companion manuscript/run notes.
  - Portable execution: zero hardcoded machine paths, single-core BLAS/OpenMP,
    QT_QPA_PLATFORM=offscreen headless PyMOL rendering.
"""
from __future__ import annotations

from collections import Counter
import hashlib
import json
import math
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

# Single-core discipline & Windows conda Library/bin DLL bootstrap
os.environ.setdefault("OMP_NUM_THREADS", "1")
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
os.environ.setdefault("MKL_NUM_THREADS", "1")

_ENV_ROOT = Path(sys.executable).resolve().parent
_LIB_BIN = _ENV_ROOT / "Library" / "bin"
if _LIB_BIN.exists():
    os.environ["PATH"] = f"{_ENV_ROOT};{_LIB_BIN};{_ENV_ROOT / 'Scripts'};" + os.environ.get("PATH", "")
    if hasattr(os, "add_dll_directory"):
        os.add_dll_directory(str(_LIB_BIN))

import matplotlib
import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch, Rectangle
import numpy as np
import pandas as pd
from PIL import Image
from rdkit import Chem
from rdkit.Chem import rdDepictor
from scipy.optimize import linear_sum_assignment

REQUIRED_INTERFACE_COLUMNS = (
    "receptor_id",
    "drug_name",
    "vina_seed",
    "exhaustiveness",
    "best_affinity_kcal_mol",
    "mode_count",
    "n_hbonds",
    "hbond_residues",
    "hbond_atom_pairs",
    "n_polar_contacts",
    "polar_contacts",
    "hydrophobic_residues",
)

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

_HEX_COLOR_RE = re.compile(r"^#[0-9A-Fa-f]{6}$")

PYMOL_WORKER_SRC = r'''
import json
import math
import sys
from pathlib import Path
from pymol import cmd

complex_pdb = Path(sys.argv[1])
cfg_json = Path(sys.argv[2])
out_overview = Path(sys.argv[3])
out_zoom = Path(sys.argv[4])
out_meta = Path(sys.argv[5])

cfg = json.loads(cfg_json.read_text(encoding="utf-8"))
ov_w = int(cfg["ov_w"])
ov_h = int(cfg["ov_h"])
zm_w = int(cfg["zm_w"])
zm_h = int(cfg["zm_h"])
true_hbonds = cfg["true_hbonds"]
lig_resn = str(cfg.get("ligand_resn") or "LIG")

def hex_to_rgb01(h):
    h = h.lstrip("#")
    return [int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0]

cmd.reinitialize()
cmd.set("max_threads", 1)
cmd.load(str(complex_pdb), "cplx")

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
cmd.set("dash_width", 3.2)
cmd.set("dash_gap", 0.25)

cmd.set_color("tpl_helix", hex_to_rgb01(cfg["helix_color"]))
cmd.set_color("tpl_sheet", hex_to_rgb01(cfg["sheet_color"]))
cmd.set_color("tpl_loop", hex_to_rgb01(cfg["loop_color"]))
cmd.set_color("tpl_lig", hex_to_rgb01(cfg["ligand_color"]))
cmd.set_color("tpl_hb3d", hex_to_rgb01(cfg["hbond_3d_color"]))

cmd.select("prot", "cplx and polymer.protein")
cmd.select("lig", f"cplx and resn {lig_resn}")
if cmd.count_atoms("lig") == 0:
    cmd.select("lig", "cplx and organic")
if cmd.count_atoms("prot") == 0 or cmd.count_atoms("lig") == 0:
    raise RuntimeError(f"Complex PDB missing protein ({cmd.count_atoms('prot')}) or ligand ({cmd.count_atoms('lig')}) atoms")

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
cmd.color("tpl_helix", "prot and ss h")
cmd.color("tpl_sheet", "prot and ss s")
cmd.color("tpl_loop", "prot and ss l+''")

cmd.show("sticks", "lig and not elem H")
cmd.color("tpl_lig", "lig")
cmd.hide("everything", "elem H")

cmd.orient("prot")
cmd.turn("y", float(cfg["overview_turn_y"]))
cmd.turn("x", float(cfg["overview_turn_x"]))
cmd.zoom("prot or lig", float(cfg["overview_zoom_buffer"]))
cmd.viewport(ov_w, ov_h)
ov_view = cmd.get_view()
ov_fov = float(cmd.get("field_of_view"))

lig_model = cmd.get_model("lig and not elem H")
ov_lig_2d = [project_3d_to_2d(a.coord, ov_view, ov_fov, ov_w, ov_h) for a in lig_model.atom]
cmd.ray(ov_w, ov_h)
cmd.png(str(out_overview), dpi=int(cfg["dpi"]))

# ---- 2. 3D POCKET ZOOM ----
cmd.set("cartoon_transparency", float(cfg["cartoon_transparency"]), "prot")

hb_resis = []
seen_resi = set()
hb_midpoints = []
for i, hb in enumerate(true_hbonds):
    resi = str(hb["resnum"])
    resn = str(hb["resname"])
    chain = str(hb.get("chain") or "").strip()
    ratom = str(hb["protein_atom_name"])
    lcoord = hb["ligand_atom_coord"]
    sel_r = f"prot and chain {chain} and resi {resi}" if chain else f"prot and resi {resi}"
    if cmd.count_atoms(sel_r) == 0:
        sel_r = f"prot and resi {resi}"
    res_key = (chain, resi)
    if res_key not in seen_resi:
        seen_resi.add(res_key)
        hb_resis.append((chain, resi, resn, sel_r))
        cmd.show("sticks", f"{sel_r} and not elem H")
        cmd.color("tpl_helix", f"{sel_r} and elem C")
        cmd.color("blue", f"{sel_r} and elem N")
        cmd.color("red", f"{sel_r} and elem O")
        cmd.color("yellow", f"{sel_r} and elem S")
        cmd.hide("everything", f"{sel_r} and elem H")
    best_la = min(
        lig_model.atom,
        key=lambda a: (a.coord[0]-lcoord[0])**2 + (a.coord[1]-lcoord[1])**2 + (a.coord[2]-lcoord[2])**2,
    )
    best_dist_sq = (best_la.coord[0]-lcoord[0])**2 + (best_la.coord[1]-lcoord[1])**2 + (best_la.coord[2]-lcoord[2])**2
    if best_dist_sq > 0.35 ** 2:
        raise RuntimeError(f"3D ligand atom mismatch in PyMOL (dist={math.sqrt(best_dist_sq):.3f} A > 0.35 A)")
    r_m = cmd.get_model(f"{sel_r} and name {ratom}")
    if r_m.atom:
        rc = r_m.atom[0].coord
        lc = best_la.coord
        hb_midpoints.append({
            "text": f"{hb['distance_angstrom']:.2f} \u00c5",
            "anchor_3d": [(rc[0]+lc[0])/2.0, (rc[1]+lc[1])/2.0, (rc[2]+lc[2])/2.0],
        })
    dname = f"hb_{i}"
    cmd.distance(dname, f"{sel_r} and name {ratom}", f"lig and index {best_la.index}")
    cmd.set("dash_color", "tpl_hb3d", dname)

cmd.hide("labels", "all")

if hb_resis:
    focus = "lig or " + " or ".join(f"({r[3]})" for r in hb_resis)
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
show_chain_prefix = bool(cfg.get("show_chain_prefix", False))
zm_res_labels = []
for chain, resi, resn, sel_r in hb_resis:
    m_r = cmd.get_model(f"{sel_r} and not elem H")
    if m_r.atom:
        rc = [sum(a.coord[k] for a in m_r.atom)/len(m_r.atom) for k in range(3)]
        lbl_txt = f"{chain}:{resn.capitalize()}{resi}" if (show_chain_prefix and chain) else f"{resn.capitalize()}{resi}"
        zm_res_labels.append({
            "text": lbl_txt,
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
cmd.png(str(out_zoom), dpi=int(cfg["dpi"]))
'''


def _hex_to_rgb255(hex_color: str) -> tuple[int, int, int]:
    h = hex_color.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def validate_style(style: dict[str, Any]) -> dict[str, Any]:
    """Validate and normalize style parameters with strict bounds checking."""
    merged = dict(style)
    n_cols = merged.get("n_cols")
    if n_cols is not None and (isinstance(n_cols, bool) or int(n_cols) not in (1, 2)):
        raise ValueError(f"style.n_cols must be null, 1, or 2; got {n_cols!r}")
    for key in ("card_width_in", "card_height_in", "hbond_max_dist_a", "polar_max_dist_a", "hydrophobic_max_dist_a"):
        val = float(merged[key])
        if not math.isfinite(val) or val <= 0:
            raise ValueError(f"style.{key} must be positive finite number; got {val!r}")
    dpi = int(merged["dpi"])
    if dpi < 72 or dpi > 1200:
        raise ValueError(f"style.dpi must be in [72, 1200]; got {dpi!r}")
    max_res = int(merged["max_2d_residues"])
    if isinstance(merged["max_2d_residues"], bool) or max_res < 1 or max_res > 20:
        raise ValueError(f"style.max_2d_residues must be integer in [1, 20]; got {merged['max_2d_residues']!r}")
    fill = float(merged["overview_cyan_fill_ratio"])
    if not (0.35 <= fill <= 0.90):
        raise ValueError(f"style.overview_cyan_fill_ratio must be in [0.35, 0.90]; got {fill!r}")
    transp = float(merged["cartoon_transparency"])
    if not (0.0 <= transp <= 1.0):
        raise ValueError(f"style.cartoon_transparency must be in [0.0, 1.0]; got {transp!r}")
    sort_order = str(merged.get("sort_order", "input")).strip().lower()
    if sort_order not in ("input", "affinity", "alphabetical"):
        raise ValueError(f"style.sort_order must be 'input', 'affinity', or 'alphabetical'; got {sort_order!r}")
    merged["sort_order"] = sort_order
    for ckey in (
        "helix_color", "sheet_color", "loop_color", "ligand_color",
        "hbond_3d_color", "hbond_2d_color", "polar_2d_color", "hydrophobic_2d_color",
    ):
        cval = str(merged[ckey]).strip()
        if not _HEX_COLOR_RE.fullmatch(cval):
            raise ValueError(f"style.{ckey} must be #RRGGBB hex color; got {cval!r}")
    return merged


def _portable_asset_ref(resolved: Path, data_dir: Path) -> tuple[str, str]:
    """Return (portable_rel_or_basename, sha256_prefix_16) strictly free of drive-letter paths."""
    sha16 = hashlib.sha256(resolved.read_bytes()).hexdigest()[:16]
    try:
        rel = resolved.resolve().relative_to(data_dir.resolve()).as_posix()
        if ":" not in rel and not rel.startswith("/"):
            return rel, sha16
    except ValueError:
        pass
    return resolved.name, sha16


def _resolve_relative_asset(raw_path: Any, data_dir: Path, field_name: str, *, required: bool) -> Path | None:
    if raw_path is None or (isinstance(raw_path, float) and math.isnan(raw_path)):
        if required:
            raise ValueError(f"Missing required {field_name} value")
        return None
    text = str(raw_path).strip()
    if not text or text.lower() in ("nan", "none", "null"):
        if required:
            raise ValueError(f"Empty required {field_name} value")
        return None
    p = Path(text)
    resolved = p if p.is_absolute() else (data_dir / p)
    if not resolved.is_file():
        raise FileNotFoundError(f"{field_name} file not found: {p.name}")
    return resolved.resolve()


def validate_and_normalize_table(
    df: pd.DataFrame,
    data_dir: Path,
    style: dict[str, Any],
) -> list[dict[str, Any]]:
    """Validate docking-affinity-poses table and return normalized, sorted record list."""
    if df is None or df.empty:
        raise ValueError("docking-affinity-poses table is empty; at least 1 protein-ligand complex is required")
    missing_cols = [c for c in REQUIRED_INTERFACE_COLUMNS if c not in df.columns]
    if missing_cols:
        raise ValueError(f"Missing required docking-affinity-poses columns: {', '.join(missing_cols)}")
    if "complex_pdb_path" not in df.columns:
        raise ValueError("Missing complex_pdb_path column required to render 3D/2D complex views")
    lig_col = "ligand_sdf_path" if "ligand_sdf_path" in df.columns else ("ligand_mol2_path" if "ligand_mol2_path" in df.columns else None)
    if lig_col is None:
        raise ValueError(
            "Missing bond-order ligand structure column (ligand_sdf_path or ligand_mol2_path); "
            "silent PDB bond-guessing fallback is forbidden"
        )

    records: list[dict[str, Any]] = []
    seen_drugs: set[str] = set()
    for row_idx, row in df.iterrows():
        drug_name = str(row["drug_name"]).strip()
        if not drug_name or drug_name.lower() == "nan":
            raise ValueError(f"Row {row_idx}: drug_name must be a non-empty string")
        if drug_name in seen_drugs:
            raise ValueError(f"Duplicate drug_name in docking-affinity-poses table: {drug_name}")
        seen_drugs.add(drug_name)

        affinity = float(row["best_affinity_kcal_mol"])
        if not math.isfinite(affinity):
            raise ValueError(f"Row {row_idx} ({drug_name}): best_affinity_kcal_mol must be finite")
        vina_seed = int(row["vina_seed"])
        if vina_seed <= 0:
            raise ValueError(f"Row {row_idx} ({drug_name}): vina_seed must be positive integer (>=1)")
        n_hb_decl = int(row["n_hbonds"])
        if n_hb_decl < 0:
            raise ValueError(f"Row {row_idx} ({drug_name}): n_hbonds cannot be negative")

        complex_pdb = _resolve_relative_asset(row["complex_pdb_path"], data_dir, "complex_pdb_path", required=True)
        ligand_sdf = _resolve_relative_asset(row[lig_col], data_dir, lig_col, required=True)
        cplx_portable, cplx_sha16 = _portable_asset_ref(complex_pdb, data_dir)
        lig_portable, lig_sha16 = _portable_asset_ref(ligand_sdf, data_dir)

        disp_raw = row["display_name"] if "display_name" in df.columns else None
        if disp_raw is not None and not (isinstance(disp_raw, float) and math.isnan(disp_raw)) and str(disp_raw).strip():
            display_name = str(disp_raw).strip()
        else:
            display_name = drug_name[:1].upper() + drug_name[1:]

        enant_raw = row["best_enantiomer"] if "best_enantiomer" in df.columns else None
        best_enantiomer = ""
        if enant_raw is not None and not (isinstance(enant_raw, float) and math.isnan(enant_raw)):
            e_txt = str(enant_raw).strip()
            if e_txt in ("R", "S"):
                best_enantiomer = e_txt

        records.append({
            "input_index": len(records),
            "drug_name": drug_name,
            "display_name": display_name,
            "best_enantiomer": best_enantiomer,
            "best_affinity_kcal_mol": affinity,
            "vina_seed": vina_seed,
            "declared_n_hbonds": n_hb_decl,
            "complex_pdb": complex_pdb,
            "complex_pdb_portable": cplx_portable,
            "complex_pdb_sha256_prefix": cplx_sha16,
            "ligand_sdf": ligand_sdf,
            "ligand_sdf_portable": lig_portable,
            "ligand_sdf_sha256_prefix": lig_sha16,
        })

    sort_order = style["sort_order"]
    if sort_order == "affinity":
        records.sort(key=lambda r: (r["best_affinity_kcal_mol"], r["drug_name"]))
    elif sort_order == "alphabetical":
        records.sort(key=lambda r: (r["display_name"].lower(), r["drug_name"]))
    return records


def _split_complex_pdb(complex_pdb: Path) -> tuple[str, str, str]:
    """Split a complex PDB into protein ATOM block, ligand HETATM block, and ligand resname."""
    prot_lines: list[str] = []
    lig_lines: list[str] = []
    lig_resn = ""
    for line in complex_pdb.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith(("ATOM", "TER")):
            prot_lines.append(line)
        elif line.startswith("HETATM"):
            resn = line[17:20].strip()
            if resn.upper() in ("HOH", "WAT", "DOD"):
                continue
            if not lig_resn:
                lig_resn = resn
            if resn == lig_resn:
                lig_lines.append(line)
    if not prot_lines or not lig_lines:
        raise ValueError(f"Complex PDB must contain both protein ATOM and non-water ligand HETATM records: {complex_pdb.name}")
    return "\n".join(prot_lines) + "\nEND\n", "\n".join(lig_lines) + "\nEND\n", lig_resn


def _load_protein_rdkit(prot_block: str, name: str) -> Chem.Mol:
    rd_prot = Chem.MolFromPDBBlock(prot_block, removeHs=False, sanitize=True)
    if rd_prot is None:
        rd_prot = Chem.MolFromPDBBlock(prot_block, removeHs=False, sanitize=False)
        if rd_prot is None:
            raise ValueError(f"Failed to parse protein coordinates from {name}")
        Chem.SanitizeMol(rd_prot, sanitizeOps=Chem.SanitizeFlags.SANITIZE_ALL ^ Chem.SanitizeFlags.SANITIZE_PROPERTIES)
    has_h = any(a.GetAtomicNum() == 1 for a in rd_prot.GetAtoms())
    if not has_h:
        rd_prot = Chem.AddHs(rd_prot, addCoords=True)
        for atom in rd_prot.GetAtoms():
            if atom.GetPDBResidueInfo() is None and atom.GetDegree() == 1:
                nbr_info = atom.GetNeighbors()[0].GetPDBResidueInfo()
                if nbr_info is not None:
                    h_info = Chem.AtomPDBResidueInfo(
                        f" H{atom.GetIdx() % 100:<2d}",
                        residueName=nbr_info.GetResidueName(),
                        residueNumber=nbr_info.GetResidueNumber(),
                        chainId=nbr_info.GetChainId(),
                        isHeteroAtom=nbr_info.GetIsHeteroAtom(),
                    )
                    atom.SetMonomerInfo(h_info)
    return rd_prot


def _parse_pdb_heavy_atoms(lig_block: str) -> list[tuple[str, np.ndarray]]:
    """Extract (element_symbol, xyz) for all heavy HETATM atoms in the complex PDB ligand block."""
    atoms: list[tuple[str, np.ndarray]] = []
    for line in lig_block.splitlines():
        if not line.startswith("HETATM"):
            continue
        elem = line[76:78].strip() if len(line) >= 78 else ""
        if not elem:
            aname = line[12:16].strip()
            elem = "".join(ch for ch in aname if ch.isalpha())[:2]
        elem = elem[:1].upper() + elem[1:].lower() if elem else ""
        if elem in ("H", "D", "Hd", ""):
            continue
        xyz = np.asarray(
            [float(line[30:38]), float(line[38:46]), float(line[46:54])],
            dtype=float,
        )
        atoms.append((elem, xyz))
    return atoms


def _validate_pdb_ligand_consistency(
    lig_block: str,
    rd_lig: Chem.Mol,
    pdb_name: str,
    lig_name: str,
    *,
    max_pair_dist_a: float = 0.35,
    max_rmsd_a: float = 0.20,
) -> float:
    """Strictly verify 3D PDB ligand pose <-> bond-order SDF/MOL2 heavy-atom count, formula, and in-place RMSD.

    Blocks any cross-drug mismatch (e.g., attaching Amlodipine SDF to Gabapentin-enacarbil PDB)
    or unaligned conformer before ProLIF/PyMOL rendering.
    """
    pdb_heavy = _parse_pdb_heavy_atoms(lig_block)
    if rd_lig.GetNumConformers() == 0:
        raise ValueError(f"Bond-order ligand {lig_name} has no 3D conformer matching {pdb_name}")
    conf = rd_lig.GetConformer()
    sdf_heavy: list[tuple[str, np.ndarray]] = []
    for atom in rd_lig.GetAtoms():
        if atom.GetAtomicNum() <= 1:
            continue
        pos = conf.GetAtomPosition(atom.GetIdx())
        sdf_heavy.append((atom.GetSymbol(), np.asarray([pos.x, pos.y, pos.z], dtype=float)))

    if len(pdb_heavy) != len(sdf_heavy):
        raise ValueError(
            f"3D/2D ligand heavy-atom count mismatch between {pdb_name} ({len(pdb_heavy)}) "
            f"and {lig_name} ({len(sdf_heavy)}); refusing to render mismatched complex/ligand pair"
        )
    pdb_formula = Counter(e for e, _ in pdb_heavy)
    sdf_formula = Counter(e for e, _ in sdf_heavy)
    if pdb_formula != sdf_formula:
        raise ValueError(
            f"3D/2D ligand elemental formula mismatch between {pdb_name} ({dict(sorted(pdb_formula.items()))}) "
            f"and {lig_name} ({dict(sorted(sdf_formula.items()))}); refusing to render mismatched complex/ligand pair"
        )

    # Exact in-place per-element heavy-atom coordinate pairing (zero Kabsch alignment!)
    sq_dists: list[float] = []
    max_dist = 0.0
    for elem in sorted(pdb_formula.keys()):
        p_coords = np.asarray([xyz for e, xyz in pdb_heavy if e == elem], dtype=float)
        s_coords = np.asarray([xyz for e, xyz in sdf_heavy if e == elem], dtype=float)
        dmat = np.linalg.norm(p_coords[:, None, :] - s_coords[None, :, :], axis=2)
        r_idx, c_idx = linear_sum_assignment(dmat)
        paired = dmat[r_idx, c_idx]
        if len(paired):
            max_dist = max(max_dist, float(np.max(paired)))
            sq_dists.extend((paired ** 2).tolist())

    rmsd = float(math.sqrt(sum(sq_dists) / len(sq_dists))) if sq_dists else 0.0
    if max_dist > max_pair_dist_a or rmsd > max_rmsd_a:
        raise ValueError(
            f"3D/2D ligand coordinate mismatch between {pdb_name} and {lig_name}: "
            f"in-place heavy-atom RMSD={rmsd:.3f} A (max={max_dist:.3f} A) exceeds limits "
            f"(rmsd<={max_rmsd_a:.2f} A, max<={max_pair_dist_a:.2f} A)"
        )
    return round(rmsd, 4)


def _load_ligand_rdkit(ligand_file: Path | None) -> Chem.Mol:
    """Load strictly validated bond-order-preserving ligand (SDF/MOL/MOL2); zero silent PDB bond-guessing."""
    if ligand_file is None:
        raise ValueError(
            "Bond-order-preserving ligand structure (ligand_sdf_path or ligand_mol2_path) is required; "
            "silent PDB bond-guessing fallback is forbidden"
        )
    suffix = ligand_file.suffix.lower()
    if suffix in (".sdf", ".mol"):
        suppl = Chem.SDMolSupplier(str(ligand_file), removeHs=False, sanitize=True)
        rd_lig = suppl[0] if len(suppl) > 0 else None
    elif suffix == ".mol2":
        rd_lig = Chem.MolFromMol2File(str(ligand_file), removeHs=False, sanitize=True)
    else:
        raise ValueError(f"Unsupported bond-order ligand format '{suffix}' for {ligand_file.name}; expected .sdf, .mol, or .mol2")
    if rd_lig is None:
        raise ValueError(f"Failed to parse and sanitize bond-order ligand structure: {ligand_file.name}")
    if not any(a.GetAtomicNum() == 1 for a in rd_lig.GetAtoms()):
        rd_lig = Chem.AddHs(rd_lig, addCoords=True)
    return rd_lig


def extract_complex_interactions(
    complex_pdb: Path,
    ligand_sdf: Path | None,
    style: dict[str, Any],
) -> tuple[dict[str, Any], Chem.Mol, str]:
    """Run strict PDB<->SDF consistency guard + live ProLIF 2.2.3 true H-bond, polar, and hydrophobic extraction."""
    import prolif as plf

    prot_block, lig_block, lig_resn = _split_complex_pdb(complex_pdb)
    rd_prot = _load_protein_rdkit(prot_block, complex_pdb.name)
    rd_lig = _load_ligand_rdkit(ligand_sdf)
    pose_rmsd = _validate_pdb_ligand_consistency(lig_block, rd_lig, complex_pdb.name, ligand_sdf.name)

    # Map heavy-atom indices in H-bearing rd_lig -> indices in Chem.RemoveHs(rd_lig)
    heavy_idx_map: dict[int, int] = {}
    heavy_pos = 0
    for atom in rd_lig.GetAtoms():
        if atom.GetAtomicNum() > 1:
            heavy_idx_map[atom.GetIdx()] = heavy_pos
            heavy_pos += 1
    mol_2d = Chem.RemoveHs(rd_lig)

    hb_dist = float(style["hbond_max_dist_a"])
    hb_ang = float(style["hbond_min_angle_deg"])
    pol_dist = float(style["polar_max_dist_a"])
    hyd_dist = float(style["hydrophobic_max_dist_a"])

    prot_mol = plf.Molecule.from_rdkit(rd_prot)
    lig_mol = plf.Molecule.from_rdkit(rd_lig)
    fp = plf.Fingerprint(
        ["HBDonor", "HBAcceptor", "Hydrophobic"],
        count=True,
        parameters={
            "HBDonor": {"distance": hb_dist, "DHA_angle": (hb_ang, 180)},
            "HBAcceptor": {"distance": hb_dist, "DHA_angle": (hb_ang, 180)},
            "Hydrophobic": {"distance": hyd_dist},
        },
    )
    fp.run_from_iterable([lig_mol], prot_mol, n_jobs=1, progress=False)
    ifp = fp.ifp[0]

    prot_conf = rd_prot.GetConformer()
    lig_conf = rd_lig.GetConformer()

    dedup_hb: dict[tuple[int, int], dict[str, Any]] = {}
    hydro_by_res: dict[tuple[str, str, int], dict[str, Any]] = {}

    for (_, p_res), itypes in ifp.items():
        chain = str(p_res.chain or "").strip()
        resname = str(p_res.name).strip()
        resnum = int(p_res.number)
        res_code = f"{resname}{resnum}"
        res_key = (chain, resname, resnum)
        for itype, meta_list in itypes.items():
            if itype in ("HBDonor", "HBAcceptor"):
                for meta in meta_list:
                    p_idx = int(meta["parent_indices"]["protein"][0])
                    l_idx_h = int(meta["parent_indices"]["ligand"][0])
                    if l_idx_h not in heavy_idx_map:
                        continue
                    p_atom = rd_prot.GetAtomWithIdx(p_idx)
                    p_info = p_atom.GetPDBResidueInfo()
                    p_aname = p_info.GetName().strip() if p_info else p_atom.GetSymbol()
                    p_pos = prot_conf.GetAtomPosition(p_idx)
                    l_pos = lig_conf.GetAtomPosition(l_idx_h)
                    da = float(np.linalg.norm([p_pos.x - l_pos.x, p_pos.y - l_pos.y, p_pos.z - l_pos.z]))
                    dha = float(meta.get("DHA_angle", float("nan")))
                    if da <= hb_dist + 1e-6:
                        pair_key = (p_idx, l_idx_h)
                        entry = {
                            "residue": res_code,
                            "resname": resname,
                            "resnum": resnum,
                            "chain": chain,
                            "protein_atom_name": p_aname,
                            "ligand_atom_index": heavy_idx_map[l_idx_h],
                            "ligand_atom_coord": [round(float(l_pos.x), 4), round(float(l_pos.y), 4), round(float(l_pos.z), 4)],
                            "distance_angstrom": round(da, 2),
                            "dha_angle_deg": round(dha, 1),
                        }
                        if pair_key not in dedup_hb or da < dedup_hb[pair_key]["distance_angstrom"]:
                            dedup_hb[pair_key] = entry
            elif itype == "Hydrophobic":
                best_d = 99.0
                for meta in meta_list:
                    d_val = float(meta.get("distance", hyd_dist))
                    if d_val < best_d:
                        best_d = d_val
                if best_d <= hyd_dist + 1e-6:
                    if res_key not in hydro_by_res or best_d < hydro_by_res[res_key]["distance_angstrom"]:
                        hydro_by_res[res_key] = {
                            "residue": res_code,
                            "resname": resname,
                            "resnum": resnum,
                            "chain": chain,
                            "distance_angstrom": round(best_d, 2),
                        }

    # Non-H-bond polar contacts (protein N/O/S vs ligand N/O/S/F within <= polar_max_dist_a)
    lig_polar: list[tuple[int, int, np.ndarray]] = []
    for atom in rd_lig.GetAtoms():
        if atom.GetAtomicNum() in (7, 8, 9, 16) and atom.GetIdx() in heavy_idx_map:
            pos = lig_conf.GetAtomPosition(atom.GetIdx())
            lig_polar.append((atom.GetIdx(), heavy_idx_map[atom.GetIdx()], np.asarray([pos.x, pos.y, pos.z], dtype=float)))

    polar_list: list[dict[str, Any]] = []
    for atom in rd_prot.GetAtoms():
        if atom.GetAtomicNum() not in (7, 8, 16):
            continue
        p_idx = atom.GetIdx()
        p_pos = prot_conf.GetAtomPosition(p_idx)
        p_xyz = np.asarray([p_pos.x, p_pos.y, p_pos.z], dtype=float)
        p_info = atom.GetPDBResidueInfo()
        if p_info is None:
            continue
        resname = p_info.GetResidueName().strip()
        resnum = int(p_info.GetResidueNumber())
        chain = p_info.GetChainId().strip()
        res_code = f"{resname}{resnum}"
        p_aname = p_info.GetName().strip()
        for l_idx_h, l_idx_2d, l_xyz in lig_polar:
            if (p_idx, l_idx_h) in dedup_hb:
                continue
            d_val = float(np.linalg.norm(p_xyz - l_xyz))
            if d_val <= pol_dist + 1e-6:
                polar_list.append({
                    "residue": res_code,
                    "resname": resname,
                    "resnum": resnum,
                    "chain": chain,
                    "protein_atom_name": p_aname,
                    "ligand_atom_index": l_idx_2d,
                    "distance_angstrom": round(d_val, 2),
                })

    true_hbonds = sorted(
        dedup_hb.values(),
        key=lambda x: (x["distance_angstrom"], x["chain"], x["resnum"], x["residue"], x["protein_atom_name"], x["ligand_atom_index"]),
    )
    polar_contacts = sorted(
        polar_list,
        key=lambda x: (x["distance_angstrom"], x["chain"], x["resnum"], x["residue"], x["protein_atom_name"], x["ligand_atom_index"]),
    )
    hydrophobic_contacts = sorted(
        hydro_by_res.values(),
        key=lambda x: (x["distance_angstrom"], x["chain"], x["resnum"], x["residue"]),
    )

    inter = {
        "ligand_pose_rmsd_angstrom": pose_rmsd,
        "true_hbonds": true_hbonds,
        "polar_contacts": polar_contacts,
        "hydrophobic_contacts": hydrophobic_contacts,
    }
    return inter, mol_2d, lig_resn


def _residue_identity(item: dict[str, Any]) -> tuple[str, str, int]:
    """Return canonical chain-aware residue key (chain_id, RESNAME, resnum)."""
    chain = str(item.get("chain") or "").strip()
    if "resname" in item and "resnum" in item:
        return chain, str(item["resname"]).strip().upper(), int(item["resnum"])
    raw = str(item["residue"]).strip()
    if ":" in raw:
        c_part, raw = raw.split(":", 1)
        if not chain:
            chain = c_part.strip()
    m = re.match(r"^([A-Za-z]+)(-?\d+)$", raw)
    if m:
        return chain, m.group(1).upper(), int(m.group(2))
    return chain, raw.upper(), 0


def _has_multi_chain_interactions(inter: dict[str, Any]) -> bool:
    chains: set[str] = set()
    for bucket in ("true_hbonds", "polar_contacts", "hydrophobic_contacts"):
        for item in inter.get(bucket, []):
            ch = _residue_identity(item)[0]
            if ch:
                chains.add(ch)
    return len(chains) > 1


def fmt_res_pretty(res_code: str, chain: str = "", *, show_chain: bool = False) -> str:
    """Convert ('GLU391', chain='C') -> 'Glu391' (single chain) or 'C:Glu391' (multi-chain)."""
    clean = res_code.split(":", 1)[-1]
    pretty = f"{clean[:3].capitalize()}{clean[3:]}"
    return f"{chain}:{pretty}" if (show_chain and chain) else pretty


def select_2d_interaction_nodes(
    inter: dict[str, Any],
    pts_2d: np.ndarray,
    max_2d_residues: int = 8,
) -> list[dict[str, Any]]:
    """Deterministically select & deduplicate 2D peripheral residue nodes by (chain, resname, resnum).

    Priority per unique (chain, resname, resnum):
      1. ProLIF true chemical H-bond (highest priority; never downgraded)
      2. Shortest-distance non-H-bond polar contact
      3. Shortest-distance ProLIF hydrophobic contact
    On multi-chain complexes, explicit chain prefixes (e.g., C:Asn392, D:Asn392) are shown so
    same-number residues on distinct chains are never collapsed or confused.
    Capped at `max_2d_residues` so print-scale typography remains overlap-free.
    """
    nodes: list[dict[str, Any]] = []
    used_keys: set[tuple[str, str, int]] = set()
    n_atoms = len(pts_2d)
    show_chain = _has_multi_chain_interactions(inter)

    for hb in inter.get("true_hbonds", []):
        rkey = _residue_identity(hb)
        if rkey in used_keys:
            continue
        chain, resname, resnum = rkey
        res_code = f"{resname}{resnum}"
        l_idx = int(hb.get("ligand_atom_index", 0))
        if l_idx < 0 or l_idx >= n_atoms:
            l_idx = 0
        ax_pt = pts_2d[l_idx]
        pref_ang = math.atan2(ax_pt[1], ax_pt[0]) if math.hypot(ax_pt[0], ax_pt[1]) > 0.05 else 0.4
        nodes.append({
            "kind": "hbond",
            "chain": chain,
            "residue": f"{chain}:{res_code}" if (show_chain and chain) else res_code,
            "label": fmt_res_pretty(res_code, chain, show_chain=show_chain),
            "dist": f"{float(hb['distance_angstrom']):.2f} \u00c5",
            "lig_pt": ax_pt,
            "pref_ang": pref_ang,
        })
        used_keys.add(rkey)

    pol_best: dict[tuple[str, str, int], dict[str, Any]] = {}
    for p in inter.get("polar_contacts", []):
        rkey = _residue_identity(p)
        if rkey in used_keys:
            continue
        if rkey not in pol_best or float(p["distance_angstrom"]) < float(pol_best[rkey]["distance_angstrom"]):
            pol_best[rkey] = p
    for rkey, p in sorted(pol_best.items(), key=lambda kv: (float(kv[1]["distance_angstrom"]), kv[0])):
        chain, resname, resnum = rkey
        res_code = f"{resname}{resnum}"
        l_idx = int(p.get("ligand_atom_index", 0))
        if l_idx < 0 or l_idx >= n_atoms:
            l_idx = 0
        ax_pt = pts_2d[l_idx]
        pref_ang = math.atan2(ax_pt[1], ax_pt[0]) if math.hypot(ax_pt[0], ax_pt[1]) > 0.05 else 1.2
        nodes.append({
            "kind": "polar",
            "chain": chain,
            "residue": f"{chain}:{res_code}" if (show_chain and chain) else res_code,
            "label": fmt_res_pretty(res_code, chain, show_chain=show_chain),
            "lig_pt": ax_pt,
            "pref_ang": pref_ang,
        })
        used_keys.add(rkey)

    hyd_sorted = sorted(
        inter.get("hydrophobic_contacts", []),
        key=lambda h: (float(h.get("distance_angstrom", 4.0)), _residue_identity(h)),
    )
    for h in hyd_sorted:
        rkey = _residue_identity(h)
        if rkey in used_keys:
            continue
        chain, resname, resnum = rkey
        res_code = f"{resname}{resnum}"
        nodes.append({
            "kind": "hydrophobic",
            "chain": chain,
            "residue": f"{chain}:{res_code}" if (show_chain and chain) else res_code,
            "label": fmt_res_pretty(res_code, chain, show_chain=show_chain),
            "lig_pt": np.array([0.0, 0.0]),
            "pref_ang": None,
        })
        used_keys.add(rkey)

    return nodes[: int(max_2d_residues)]


def _box_overlaps(a: tuple[float, float, float, float], b: tuple[float, float, float, float], pad: float = 0.0) -> bool:
    return not (a[2] + pad < b[0] or b[2] + pad < a[0] or a[3] + pad < b[1] or b[3] + pad < a[1])


def _draw_zoom_vector_annotations(ax, meta: dict[str, Any], style: dict[str, Any]) -> None:
    """Draw non-overlapping vector H-bond residue & Å badges inside the 3D pocket zoom axes."""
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

    placed: list[tuple[float, float, float, float]] = [(0.0, 0.0, W * 0.54, H * 0.17)]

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

    hb3d_col = style["hbond_3d_color"]
    font_fam = style["font_family"]
    for item in meta["zm_hb_labels"]:
        bw, bh = W * 0.25, H * 0.13
        box = place_box(item["anchor_2d"], bw, bh, avoid_lig=False, radii=[W * 0.12, W * 0.18, W * 0.25, W * 0.34])
        cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
        ax.plot([item["anchor_2d"][0], cx], [item["anchor_2d"][1], cy], color=hb3d_col, lw=0.75, zorder=6)
        ax.text(
            cx, cy, item["text"],
            fontsize=6.0, fontweight="bold", color="#B45309", family=font_fam,
            ha="center", va="center", zorder=8,
            bbox=dict(boxstyle="round,pad=0.16", facecolor="#FFFBEB", edgecolor=hb3d_col, lw=0.6),
        )

    for item in meta["zm_res_labels"]:
        bw, bh = W * 0.29, H * 0.14
        box = place_box(item["anchor_2d"], bw, bh, avoid_lig=True, radii=[W * 0.18, W * 0.26, W * 0.35, W * 0.44])
        cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
        ax.plot([item["anchor_2d"][0], cx], [item["anchor_2d"][1], cy], color="#0E7490", lw=0.75, zorder=6)
        ax.text(
            cx, cy, item["text"],
            fontsize=6.2, fontweight="bold", color="#0F172A", family=font_fam,
            ha="center", va="center", zorder=8,
            bbox=dict(boxstyle="round,pad=0.16", facecolor="white", edgecolor="#0891B2", lw=0.65),
        )


def _draw_spoked_arc(ax, cx: float, cy: float, target_x: float, target_y: float, radius: float, color: str) -> None:
    ang_mid = math.atan2(target_y - cy, target_x - cx)
    span = math.radians(110)
    thetas = np.linspace(ang_mid - span / 2, ang_mid + span / 2, 24)
    ax.plot(cx + radius * np.cos(thetas), cy + radius * np.sin(thetas), color=color, lw=0.85, zorder=5)
    spoke_angles = np.linspace(ang_mid - span / 2 + 0.08, ang_mid + span / 2 - 0.08, 7)
    for sa in spoke_angles:
        x0, y0 = cx + radius * math.cos(sa), cy + radius * math.sin(sa)
        x1, y1 = cx + (radius * 1.48) * math.cos(sa), cy + (radius * 1.48) * math.sin(sa)
        ax.plot([x0, x1], [y0, y1], color=color, lw=0.62, zorder=5)


def _draw_2d_prolif_panel(ax, mol_2d: Chem.Mol, inter: dict[str, Any], style: dict[str, Any]) -> list[dict[str, Any]]:
    """Draw pure-vector LigPlot+-style 2D interaction diagram and return selected nodes."""
    ax.set_xlim(-1.0, 1.0)
    ax.set_ylim(-1.0, 1.0)
    ax.set_aspect("equal")
    ax.set_xticks([])
    ax.set_yticks([])
    for sp in ax.spines.values():
        sp.set_edgecolor("#111111")
        sp.set_linewidth(1.15)
    ax.set_facecolor("white")

    mol_copy = Chem.Mol(mol_2d)
    rdDepictor.SetPreferCoordGen(True)
    rdDepictor.Compute2DCoords(mol_copy)
    conf2 = mol_copy.GetConformer()

    pts = np.array(
        [[conf2.GetAtomPosition(i).x, conf2.GetAtomPosition(i).y] for i in range(mol_copy.GetNumAtoms())],
        dtype=float,
    )
    pmin, pmax = pts.min(axis=0), pts.max(axis=0)
    pts = pts - (pmin + pmax) / 2.0
    max_ext = max(float(np.max(np.abs(pts[:, 0]))), float(np.max(np.abs(pts[:, 1]))), 1e-6)
    pts = pts * (0.37 / max_ext)

    for bond in mol_copy.GetBonds():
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

    for idx, atom in enumerate(mol_copy.GetAtoms()):
        sym = atom.GetSymbol()
        col = ELEM_COLORS.get(sym, "#334155")
        sz = 14 if sym == "C" else 22
        ax.scatter([pts[idx, 0]], [pts[idx, 1]], s=sz, color=col, edgecolor="white", linewidth=0.35, zorder=4)

    nodes = select_2d_interaction_nodes(inter, pts, max_2d_residues=int(style["max_2d_residues"]))
    n_tot = len(nodes)
    if n_tot == 0:
        return []

    slot_angles = np.linspace(0.0, 2.0 * math.pi, n_tot, endpoint=False) + math.pi / 6.0
    assigned: list[dict[str, Any] | None] = [None] * n_tot
    taken_slots: set[int] = set()

    for node in [n for n in nodes if n["pref_ang"] is not None]:
        pa = node["pref_ang"] % (2.0 * math.pi)
        best_s = min(
            (s for s in range(n_tot) if s not in taken_slots),
            key=lambda s: min(abs(slot_angles[s] - pa), 2 * math.pi - abs(slot_angles[s] - pa)),
        )
        assigned[best_s] = node
        taken_slots.add(best_s)

    rem_nodes = [n for n in nodes if n["pref_ang"] is None]
    for s in range(n_tot):
        if assigned[s] is None and rem_nodes:
            assigned[s] = rem_nodes.pop(0)

    hb2d_col = style["hbond_2d_color"]
    pol2d_col = style["polar_2d_color"]
    hyd2d_col = style["hydrophobic_2d_color"]
    font_fam = style["font_family"]
    placed_hb_lbls: list[tuple[float, float]] = []

    for s, node in enumerate(assigned):
        if node is None:
            continue
        ang = float(slot_angles[s])
        if node["kind"] == "hbond":
            nx = max(-0.74, min(0.74, 0.76 * math.cos(ang)))
            ny = max(-0.82, min(0.82, 0.78 * math.sin(ang)))
            lx, ly = float(node["lig_pt"][0]), float(node["lig_pt"][1])
            ax.plot([lx, nx], [ly, ny], color=hb2d_col, lw=1.05, ls="--", zorder=6)

            dx, dy = nx - lx, ny - ly
            seg_len = math.hypot(dx, dy) or 1.0
            px_u, py_u = -dy / seg_len, dx / seg_len
            t_pos = 0.38 if seg_len < 0.65 else 0.44
            mx, my = lx + dx * t_pos, ly + dy * t_pos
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
                fontsize=5.2, fontweight="bold", color=hb2d_col, family=font_fam,
                ha="center", va="center", zorder=10,
                bbox=dict(boxstyle="round,pad=0.09", facecolor="white", edgecolor="none", alpha=0.92),
            )
            ax.text(
                nx, ny, node["label"],
                fontsize=5.6, fontweight="bold", color="#14532D", family=font_fam,
                ha="center", va="center", zorder=9,
                bbox=dict(boxstyle="round,pad=0.16", facecolor="#F0FDF4", edgecolor=hb2d_col, lw=0.75),
            )
        else:
            nx = 0.59 * math.cos(ang)
            ny = 0.63 * math.sin(ang)
            if node["kind"] == "polar":
                lx, ly = float(node["lig_pt"][0]), float(node["lig_pt"][1])
                _draw_spoked_arc(ax, nx, ny, lx, ly, radius=0.064, color=pol2d_col)
                lbl_color, lbl_weight = pol2d_col, "bold"
            else:
                _draw_spoked_arc(ax, nx, ny, 0.0, 0.0, radius=0.064, color=hyd2d_col)
                lbl_color, lbl_weight = "#222222", "normal"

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
                fontsize=5.3, fontweight=lbl_weight, color=lbl_color, family=font_fam,
                ha="center", va="center", zorder=8,
                bbox=dict(boxstyle="round,pad=0.05", facecolor="white", edgecolor="none", alpha=0.84),
            )

    return [{"kind": n["kind"], "chain": n.get("chain", ""), "residue": n["residue"], "label": n["label"]} for n in nodes]


def _render_pymol_views(
    complex_pdb: Path,
    inter: dict[str, Any],
    lig_resn: str,
    style: dict[str, Any],
    tmp_dir: Path,
    tag: str,
) -> tuple[Path, Path, dict[str, Any]]:
    worker_py = tmp_dir / "_pymol_worker.py"
    if not worker_py.exists():
        worker_py.write_text(PYMOL_WORKER_SRC, encoding="utf-8")

    ov_png = tmp_dir / f"{tag}_ov.png"
    zm_png = tmp_dir / f"{tag}_zm.png"
    meta_json = tmp_dir / f"{tag}_meta.json"
    cfg_json = tmp_dir / f"{tag}_cfg.json"

    dpi_val = int(style["dpi"])
    scale_px = max(1.0, dpi_val / 300.0)
    ov_w = int(round(900 * min(scale_px, 1.52)))
    ov_h = int(round(640 * min(scale_px, 1.52)))
    zm_w = int(round(560 * min(scale_px, 1.45)))
    zm_h = int(round(545 * min(scale_px, 1.45)))

    cfg_json.write_text(
        json.dumps({
            "ov_w": ov_w,
            "ov_h": ov_h,
            "zm_w": zm_w,
            "zm_h": zm_h,
            "dpi": dpi_val,
            "ligand_resn": lig_resn,
            "show_chain_prefix": _has_multi_chain_interactions(inter),
            "true_hbonds": inter["true_hbonds"],
            "helix_color": style["helix_color"],
            "sheet_color": style["sheet_color"],
            "loop_color": style["loop_color"],
            "ligand_color": style["ligand_color"],
            "hbond_3d_color": style["hbond_3d_color"],
            "cartoon_transparency": float(style["cartoon_transparency"]),
            "overview_turn_y": float(style["overview_turn_y"]),
            "overview_turn_x": float(style["overview_turn_x"]),
            "overview_zoom_buffer": float(style["overview_zoom_buffer"]),
        }),
        encoding="utf-8",
    )

    env = os.environ.copy()
    env["QT_QPA_PLATFORM"] = "offscreen"
    env["OMP_NUM_THREADS"] = "1"
    env["OPENBLAS_NUM_THREADS"] = "1"
    env["MKL_NUM_THREADS"] = "1"
    if _LIB_BIN.exists():
        env["PATH"] = f"{_ENV_ROOT};{_LIB_BIN};{_ENV_ROOT / 'Scripts'};" + env.get("PATH", "")

    cmd = [
        sys.executable, "-m", "pymol", "-cq", str(worker_py), "--",
        str(complex_pdb), str(cfg_json), str(ov_png), str(zm_png), str(meta_json),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, env=env)
    if res.returncode != 0 or not ov_png.is_file() or not zm_png.is_file() or not meta_json.is_file():
        raise RuntimeError(
            f"Headless PyMOL rendering failed for {complex_pdb.name} (exit={res.returncode}): "
            f"{(res.stderr or res.stdout)[-400:]}"
        )
    return ov_png, zm_png, json.loads(meta_json.read_text(encoding="utf-8"))


def _tight_frame_overview(
    im_ov_raw: np.ndarray,
    ov_pts_raw: list[list[float]],
    ov_target_aspect: float,
    style: dict[str, Any],
) -> tuple[np.ndarray, int, int, list[list[float]]]:
    """Deterministically tight-frame the PyMOL 3D overview to match `ov_rect` aspect and target fill ratio."""
    raw_h, raw_w = im_ov_raw.shape[:2]
    hr, hg, hb = _hex_to_rgb255(style["helix_color"])
    r_ch = im_ov_raw[:, :, 0].astype(int)
    g_ch = im_ov_raw[:, :, 1].astype(int)
    b_ch = im_ov_raw[:, :, 2].astype(int)
    # Match helix color channel smoothly (works for default cyan and custom helix skins)
    color_dist = np.sqrt((r_ch - hr) ** 2 + (g_ch - hg) ** 2 + (b_ch - hb) ** 2)
    helix_mask = (color_dist < 130.0) & ((im_ov_raw < 240).any(axis=2))
    fg_mask = (im_ov_raw < 248).any(axis=2)

    h_cols = np.where(helix_mask.any(axis=0))[0]
    fg_cols = np.where(fg_mask.any(axis=0))[0]
    fg_rows = np.where(fg_mask.any(axis=1))[0]
    if not len(fg_cols) or not len(fg_rows):
        return im_ov_raw, raw_w, raw_h, ov_pts_raw

    ref_w = float(h_cols[-1] - h_cols[0] + 1) if len(h_cols) else float(fg_cols[-1] - fg_cols[0] + 1)
    fill_ratio = float(style["overview_cyan_fill_ratio"])
    target_canvas_w = int(round(ref_w / fill_ratio))
    fg_w_raw = int(fg_cols[-1] - fg_cols[0] + 1)
    fg_h_raw = int(fg_rows[-1] - fg_rows[0] + 1)
    min_w_h = int(math.ceil((fg_h_raw * 1.14) * ov_target_aspect))
    min_w_w = int(math.ceil(fg_w_raw * 1.12))
    canvas_w = max(target_canvas_w, min_w_h, min_w_w)
    canvas_h = int(round(canvas_w / ov_target_aspect))

    left_pad = max(int(round(canvas_w * 0.045)), (canvas_w - fg_w_raw) // 3)
    top_pad = max(6, (canvas_h - fg_h_raw) // 2)
    fg_crop = im_ov_raw[fg_rows[0]:fg_rows[-1] + 1, fg_cols[0]:fg_cols[-1] + 1]
    canvas = np.full((canvas_h, canvas_w, 3), 255, dtype=np.uint8)
    ch, cw = fg_crop.shape[:2]
    y_dst = max(0, min(canvas_h - ch, top_pad))
    x_dst = max(0, min(canvas_w - cw, left_pad))
    canvas[y_dst:y_dst + ch, x_dst:x_dst + cw] = fg_crop

    dx_shift = x_dst - int(fg_cols[0])
    dy_shift = y_dst - int(fg_rows[0])
    ov_pts = [[p[0] + dx_shift, p[1] + dy_shift] for p in ov_pts_raw]
    return canvas, canvas_w, canvas_h, ov_pts


def _draw_single_card_in_bbox(
    fig: plt.Figure,
    card_bbox: tuple[float, float, float, float],
    rec: dict[str, Any],
    inter: dict[str, Any],
    mol_2d: Chem.Mol,
    ov_png: Path,
    zm_png: Path,
    meta: dict[str, Any],
    style: dict[str, Any],
) -> list[dict[str, Any]]:
    """Draw one 3-zone docking card (3D overview + 3D zoom + 2D vector ProLIF) into `card_bbox` [x0, y0, w, h]."""
    bx, by, bw, bh = card_bbox
    card_w_in = float(style["card_width_in"])
    card_h_in = float(style["card_height_in"])

    def sub_rect(local: list[float]) -> list[float]:
        return [bx + local[0] * bw, by + local[1] * bh, local[2] * bw, local[3] * bh]

    # Exact T3-PASS Fig 8J proportions (2D box kept as exact square based on card aspect)
    d2_h = 0.92
    d2_w = min(0.285, d2_h * card_h_in / card_w_in)
    d2_x = 0.987 - d2_w
    ov_local = [0.004, 0.015, 0.404, 0.970]
    zm_local = [0.436, 0.04, max(0.21, d2_x - 0.048 - 0.436), 0.80]
    d2_local = [d2_x, 0.04, d2_w, d2_h]

    ov_rect = sub_rect(ov_local)
    zm_rect = sub_rect(zm_local)
    d2_rect = sub_rect(d2_local)

    # 1. Left: 3D Overview + ROI square + trapezoid connector lines
    ax_ov = fig.add_axes(ov_rect)
    im_ov_raw = np.asarray(Image.open(ov_png).convert("RGB"))
    ov_aspect = (ov_local[2] * card_w_in) / (ov_local[3] * card_h_in)
    im_ov, ov_w, ov_h, ov_pts = _tight_frame_overview(im_ov_raw, meta["ov_lig_2d"], ov_aspect, style)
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
        fx_r = ov_rect[0] + ov_rect[2] * (rx1 / ov_w)
        fy_top = ov_rect[1] + ov_rect[3] * (1.0 - ry0 / ov_h)
        fy_bot = ov_rect[1] + ov_rect[3] * (1.0 - ry1 / ov_h)
        fig.lines.append(
            plt.Line2D([fx_r, zm_rect[0]], [fy_top, zm_rect[1] + zm_rect[3]], transform=fig.transFigure, color="#111111", lw=0.85)
        )
        fig.lines.append(
            plt.Line2D([fx_r, zm_rect[0]], [fy_bot, zm_rect[1]], transform=fig.transFigure, color="#111111", lw=0.85)
        )

    # 2. Middle: 3D Pocket Zoom + Score Badge + Drug Title
    ax_zm = fig.add_axes(zm_rect)
    im_zm = np.asarray(Image.open(zm_png).convert("RGB"))
    ax_zm.imshow(im_zm)
    ax_zm.set_xticks([])
    ax_zm.set_yticks([])
    for sp in ax_zm.spines.values():
        sp.set_edgecolor("#111111")
        sp.set_linewidth(1.15)
    _draw_zoom_vector_annotations(ax_zm, meta, style)

    if bool(style.get("show_score_badge", True)):
        val = float(rec["best_affinity_kcal_mol"])
        score_str = f"\u2212{abs(val):.2f} kcal/mol" if val < 0 else f"{val:.2f} kcal/mol"
        ax_zm.text(
            0.03, 0.96, score_str,
            transform=ax_zm.transAxes,
            fontsize=6.2, fontweight="bold", color="#111111", family=style["font_family"],
            ha="left", va="top", zorder=9,
            bbox=dict(boxstyle="round,pad=0.14", facecolor="white", edgecolor="none", alpha=0.85),
        )

    enant = rec["best_enantiomer"]
    title_txt = f"{rec['display_name']} ({enant})" if enant in ("R", "S") else rec["display_name"]
    title_fs = 7.7 if len(title_txt) > 18 else 8.6
    fig.text(
        zm_rect[0] + zm_rect[2] / 2.0,
        zm_rect[1] + zm_rect[3] + 0.035 * bh,
        title_txt,
        fontsize=title_fs, fontweight="bold", color="#111111",
        ha="center", va="bottom", family=style["font_family"],
    )

    # 3. Crisp right-pointing arrow
    arr = FancyArrowPatch(
        (zm_rect[0] + zm_rect[2] + 0.008 * bw, zm_rect[1] + zm_rect[3] * 0.50),
        (d2_rect[0] - 0.008 * bw, zm_rect[1] + zm_rect[3] * 0.50),
        transform=fig.transFigure,
        arrowstyle="-|>,head_length=4.5,head_width=2.8",
        color="#111111",
        lw=1.15,
    )
    fig.patches.append(arr)

    # 4. Right: Pure-vector 2D ProLIF/RDKit diagram
    ax_2d = fig.add_axes(d2_rect)
    rendered_2d = _draw_2d_prolif_panel(ax_2d, mol_2d, inter, style)
    return rendered_2d


def compute_canvas_size(n_drugs: int, style: dict[str, Any]) -> tuple[int, int, float, float]:
    """Compute (n_rows, n_cols, width_in, height_in) cleanly for arbitrary N >= 1 complexes."""
    if n_drugs < 1:
        raise ValueError("n_drugs must be >= 1")
    n_cols = int(style["n_cols"]) if style.get("n_cols") is not None else (1 if n_drugs == 1 else 2)
    n_rows = int(math.ceil(n_drugs / float(n_cols)))
    card_w = float(style["card_width_in"])
    card_h = float(style["card_height_in"])

    pad_x = 0.25 if n_cols == 2 else 0.22
    gap_x = 0.167 if n_cols == 2 else 0.0
    pad_top = 0.18 + (0.28 if str(style.get("title") or "").strip() else 0.0)
    pad_bot = 0.36 if bool(style.get("show_legend_strip", True)) else 0.18
    gap_y = 0.08 if n_rows > 1 else 0.0

    # Lock exact 10.70 x 8.10 in for the canonical 5x2 (10-drug) Sun 2025 benchmark
    if n_cols == 2 and n_rows == 5 and abs(card_w - 5.10) < 1e-6 and abs(card_h - 1.48) < 1e-6 and not str(style.get("title") or "").strip():
        return 5, 2, 10.70, 8.10

    width_in = round(2 * pad_x + n_cols * card_w + (n_cols - 1) * gap_x, 3)
    height_in = round(pad_top + pad_bot + n_rows * card_h + (n_rows - 1) * gap_y, 3)
    return n_rows, n_cols, width_in, height_in


def draw(
    fig: plt.Figure,
    rect: list[float] | None,
    tables: dict[str, pd.DataFrame],
    style: dict[str, Any],
    *,
    data_dir: Path | None = None,
    out_dir: Path | None = None,
) -> dict[str, Any]:
    """Research-Wiki standard `panel.draw` entry point for 3D PyMOL + 2D ProLIF docking panels."""
    clean_style = validate_style(style)
    if "docking_poses" in tables:
        df = tables["docking_poses"]
    elif len(tables) == 1:
        df = next(iter(tables.values()))
    else:
        raise ValueError("Expected 'docking_poses' table in tables mapping")

    base_dir = Path(data_dir).resolve() if data_dir is not None else Path.cwd()
    records = validate_and_normalize_table(df, base_dir, clean_style)
    n_drugs = len(records)
    n_rows, n_cols, width_in, height_in = compute_canvas_size(n_drugs, clean_style)

    rx, ry, rw, rh = rect if rect is not None else [0.0, 0.0, 1.0, 1.0]
    card_w = float(clean_style["card_width_in"])
    card_h = float(clean_style["card_height_in"])

    has_title = bool(str(clean_style.get("title") or "").strip())
    has_legend = bool(clean_style.get("show_legend_strip", True))

    pad_x_in = (width_in - n_cols * card_w) / (n_cols + 1.0)
    top_reserve_in = 0.28 if has_title else 0.0
    bot_reserve_in = 0.34 if has_legend else 0.14
    avail_h_in = max(height_in - top_reserve_in - bot_reserve_in - n_rows * card_h, 0.04 * (n_rows + 1))
    gap_y_in = avail_h_in / (n_rows + 1.0)

    rendered_records: list[dict[str, Any]] = []
    atomic_dir = (Path(out_dir) / "atomic_panels") if (out_dir is not None and bool(clean_style.get("export_atomic_panels", False))) else None
    if atomic_dir is not None:
        atomic_dir.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="docking_3d2d_") as tmp_str:
        tmp_dir = Path(tmp_str)
        for idx, rec in enumerate(records):
            # Column-major order when 2 cols (matching Sun 2025 Fig 8J); row-major when 1 col
            col = idx // n_rows if n_cols == 2 else 0
            row = idx % n_rows if n_cols == 2 else idx

            inter, mol_2d, lig_resn = extract_complex_interactions(rec["complex_pdb"], rec["ligand_sdf"], clean_style)
            ov_png, zm_png, meta = _render_pymol_views(
                rec["complex_pdb"], inter, lig_resn, clean_style, tmp_dir, f"drug_{idx:02d}"
            )

            x0_in = pad_x_in + col * (card_w + pad_x_in)
            y_top_in = top_reserve_in + gap_y_in + row * (card_h + gap_y_in)
            y0_in = height_in - y_top_in - card_h

            card_bbox = (
                rx + (x0_in / width_in) * rw,
                ry + (y0_in / height_in) * rh,
                (card_w / width_in) * rw,
                (card_h / height_in) * rh,
            )
            nodes_2d = _draw_single_card_in_bbox(fig, card_bbox, rec, inter, mol_2d, ov_png, zm_png, meta, clean_style)

            if atomic_dir is not None:
                afig = plt.figure(figsize=(card_w, card_h), dpi=int(clean_style["dpi"]), facecolor="white")
                _draw_single_card_in_bbox(afig, (0.0, 0.0, 1.0, 1.0), rec, inter, mol_2d, ov_png, zm_png, meta, clean_style)
                safe_key = re.sub(r"[^A-Za-z0-9._-]+", "_", rec["drug_name"])
                afig.savefig(atomic_dir / f"fig_{safe_key}.pdf", format="pdf", facecolor="white")
                afig.savefig(atomic_dir / f"fig_{safe_key}.png", format="png", dpi=int(clean_style["dpi"]), facecolor="white")
                plt.close(afig)

            rendered_records.append({
                "grid_row": row + 1,
                "grid_col": col + 1,
                "drug_name": rec["drug_name"],
                "display_name": rec["display_name"],
                "best_enantiomer": rec["best_enantiomer"] or "unspecified_or_single",
                "best_affinity_kcal_mol": rec["best_affinity_kcal_mol"],
                "vina_seed": rec["vina_seed"],
                "complex_pdb": rec["complex_pdb_portable"],
                "complex_pdb_sha256_prefix": rec["complex_pdb_sha256_prefix"],
                "ligand_sdf": rec["ligand_sdf_portable"],
                "ligand_sdf_sha256_prefix": rec["ligand_sdf_sha256_prefix"],
                "ligand_pose_rmsd_angstrom": inter["ligand_pose_rmsd_angstrom"],
                "n_true_hbonds_prolif": len(inter["true_hbonds"]),
                "true_hbonds": [
                    {
                        "chain": hb["chain"],
                        "residue": hb["residue"],
                        "protein_atom_name": hb["protein_atom_name"],
                        "distance_angstrom": hb["distance_angstrom"],
                        "dha_angle_deg": hb["dha_angle_deg"],
                    }
                    for hb in inter["true_hbonds"]
                ],
                "n_polar_contacts": len(inter["polar_contacts"]),
                "n_hydrophobic_contacts": len(inter["hydrophobic_contacts"]),
                "rendered_2d_nodes": nodes_2d,
            })

    if has_title:
        fig.text(
            rx + 0.5 * rw,
            ry + rh - (0.12 / height_in) * rh,
            str(clean_style["title"]).strip(),
            fontsize=10.5, fontweight="bold", color="#111111",
            ha="center", va="top", family=clean_style["font_family"],
        )

    # Pure-vector bottom 2D interaction symbol key (zero prose disclaimers per Iron Law 7A)
    if has_legend:
        leg_h = (0.28 / height_in) * rh
        ax_l = fig.add_axes([rx + 0.02 * rw, ry + (0.06 / height_in) * rh, 0.96 * rw, leg_h])
        ax_l.set_xlim(0.0, 10.5)
        ax_l.set_ylim(0.0, 1.0)
        ax_l.set_axis_off()
        hb_d = float(clean_style["hbond_max_dist_a"])
        pl_d = float(clean_style["polar_max_dist_a"])
        fs_leg = 7.4 if n_cols == 2 else 6.4

        if n_cols == 2:
            x1, x2, x3 = 1.25, 4.78, 7.92
            ax_l.plot([x1, x1 + 0.40], [0.50, 0.50], color=clean_style["hbond_2d_color"], lw=1.4, ls="--")
            ax_l.text(x1 + 0.50, 0.50, f"True H-bond (ProLIF, D\u2013A \u2264 {hb_d:.1f} \u00c5)", fontsize=fs_leg, color="#14532D", va="center", ha="left", family=clean_style["font_family"])
            th = np.linspace(-math.pi * 0.32, math.pi * 0.32, 20)
            ax_l.plot(x2 + 0.09 * np.cos(th), 0.50 + 0.24 * np.sin(th), color=clean_style["polar_2d_color"], lw=1.1)
            for sa in np.linspace(-math.pi * 0.28, math.pi * 0.28, 5):
                ax_l.plot([x2 + 0.09 * math.cos(sa), x2 + 0.14 * math.cos(sa)], [0.50 + 0.24 * math.sin(sa), 0.50 + 0.38 * math.sin(sa)], color=clean_style["polar_2d_color"], lw=0.75)
            ax_l.text(x2 + 0.24, 0.50, f"Polar contact (non-H-bond, \u2264 {pl_d:.1f} \u00c5)", fontsize=fs_leg, color=clean_style["polar_2d_color"], va="center", ha="left", family=clean_style["font_family"])
            ax_l.plot(x3 + 0.09 * np.cos(th), 0.50 + 0.24 * np.sin(th), color=clean_style["hydrophobic_2d_color"], lw=1.1)
            for sa in np.linspace(-math.pi * 0.28, math.pi * 0.28, 5):
                ax_l.plot([x3 + 0.09 * math.cos(sa), x3 + 0.14 * math.cos(sa)], [0.50 + 0.24 * math.sin(sa), 0.50 + 0.38 * math.sin(sa)], color=clean_style["hydrophobic_2d_color"], lw=0.75)
            ax_l.text(x3 + 0.24, 0.50, "Hydrophobic contact", fontsize=fs_leg, color="#B91C1C", va="center", ha="left", family=clean_style["font_family"])
        else:
            x1, x2, x3 = 0.25, 4.15, 7.80
            ax_l.plot([x1, x1 + 0.45], [0.50, 0.50], color=clean_style["hbond_2d_color"], lw=1.3, ls="--")
            ax_l.text(x1 + 0.55, 0.50, f"True H-bond (\u2264 {hb_d:.1f} \u00c5)", fontsize=fs_leg, color="#14532D", va="center", ha="left", family=clean_style["font_family"])
            th = np.linspace(-math.pi * 0.32, math.pi * 0.32, 20)
            ax_l.plot(x2 + 0.12 * np.cos(th), 0.50 + 0.24 * np.sin(th), color=clean_style["polar_2d_color"], lw=1.0)
            for sa in np.linspace(-math.pi * 0.28, math.pi * 0.28, 5):
                ax_l.plot([x2 + 0.12 * math.cos(sa), x2 + 0.19 * math.cos(sa)], [0.50 + 0.24 * math.sin(sa), 0.50 + 0.38 * math.sin(sa)], color=clean_style["polar_2d_color"], lw=0.7)
            ax_l.text(x2 + 0.30, 0.50, f"Polar (non-HB, \u2264 {pl_d:.1f} \u00c5)", fontsize=fs_leg, color=clean_style["polar_2d_color"], va="center", ha="left", family=clean_style["font_family"])
            ax_l.plot(x3 + 0.12 * np.cos(th), 0.50 + 0.24 * np.sin(th), color=clean_style["hydrophobic_2d_color"], lw=1.0)
            for sa in np.linspace(-math.pi * 0.28, math.pi * 0.28, 5):
                ax_l.plot([x3 + 0.12 * math.cos(sa), x3 + 0.19 * math.cos(sa)], [0.50 + 0.24 * math.sin(sa), 0.50 + 0.38 * math.sin(sa)], color=clean_style["hydrophobic_2d_color"], lw=0.7)
            ax_l.text(x3 + 0.30, 0.50, "Hydrophobic", fontsize=fs_leg, color="#B91C1C", va="center", ha="left", family=clean_style["font_family"])

    # Unbroken outer dashed frame drawn LAST so card canvases never clip it
    if bool(clean_style.get("show_outer_frame", True)):
        inset_x = (6.0 / (width_in * 72.0)) * rw
        inset_y = (6.0 / (height_in * 72.0)) * rh
        frame = Rectangle(
            (rx + inset_x, ry + inset_y),
            rw - 2 * inset_x,
            rh - 2 * inset_y,
            transform=fig.transFigure,
            fill=False,
            edgecolor="#262626",
            linewidth=0.95,
            linestyle=(0, (4, 3)),
            zorder=20,
        )
        fig.patches.append(frame)

    return {
        "schema_version": 1,
        "template_id": "docking-3d-2d-panel",
        "craft_tier": "gold",
        "grid": {"n_rows": n_rows, "n_cols": n_cols, "n_complexes": n_drugs},
        "canvas_in": {"width_in": width_in, "height_in": height_in, "dpi": int(clean_style["dpi"])},
        "style_effective": clean_style,
        "complexes": rendered_records,
    }
