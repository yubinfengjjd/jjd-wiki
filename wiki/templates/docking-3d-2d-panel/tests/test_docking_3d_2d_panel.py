"""8-case negative test matrix + cross-process determinism suite for `templates/docking-3d-2d-panel`.

Run with isolated `cadd-python`:
  python -X utf8 tests/test_docking_3d_2d_panel.py
"""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

os.environ.setdefault("OMP_NUM_THREADS", "1")
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
os.environ.setdefault("MKL_NUM_THREADS", "1")

_ENV_ROOT = Path(sys.executable).resolve().parent
_LIB_BIN = _ENV_ROOT / "Library" / "bin"
if _LIB_BIN.exists():
    os.environ["PATH"] = f"{_ENV_ROOT};{_LIB_BIN};{_ENV_ROOT / 'Scripts'};" + os.environ.get("PATH", "")
    if hasattr(os, "add_dll_directory"):
        os.add_dll_directory(str(_LIB_BIN))

import numpy as np
import pandas as pd
from PIL import Image

TPL_DIR = Path(__file__).resolve().parents[1]
RENDER_PY = TPL_DIR / "code" / "render.py"
EXAMPLE_DIR = TPL_DIR / "example"

sys.path.insert(0, str(TPL_DIR / "code"))
import panel as docking_panel  # noqa: E402


def _run_render(data_dir: Path, out_dir: Path, style_dict: dict | None = None) -> subprocess.CompletedProcess:
    cmd = [sys.executable, "-X", "utf8", str(RENDER_PY), "--data", str(data_dir), "--out", str(out_dir)]
    style_path = None
    if style_dict is not None:
        style_path = out_dir.parent / f"style_{out_dir.name}.json"
        style_path.write_text(json.dumps(style_dict), encoding="utf-8")
        cmd += ["--style", str(style_path)]
    return subprocess.run(cmd, capture_output=True, text=True)


def _copy_example(dst: Path) -> Path:
    shutil.copytree(EXAMPLE_DIR, dst)
    return dst


def test_1_row_column_permutation_invariance(tmp: Path) -> None:
    """Case 1: Shuffled column order + reversed row order under sort_order='affinity' gives identical output."""
    d_a = _copy_example(tmp / "c1_data_a")
    d_b = _copy_example(tmp / "c1_data_b")
    df_b = pd.read_csv(d_b / "docking-affinity-poses.csv")
    df_b = df_b.iloc[::-1].reset_index(drop=True)
    cols_rev = list(reversed(df_b.columns.tolist()))
    df_b = df_b[cols_rev]
    df_b.to_csv(d_b / "docking-affinity-poses.csv", index=False)

    out_a, out_b = tmp / "c1_out_a", tmp / "c1_out_b"
    style = {"sort_order": "affinity", "dpi": 200}
    ra = _run_render(d_a, out_a, style)
    rb = _run_render(d_b, out_b, style)
    assert ra.returncode == 0, f"Run A failed: {ra.stderr}"
    assert rb.returncode == 0, f"Run B failed: {rb.stderr}"

    pa = json.loads((out_a / "params_used.json").read_text(encoding="utf-8"))
    pb = json.loads((out_b / "params_used.json").read_text(encoding="utf-8"))
    assert pa == pb, "Shuffled rows/columns under sort_order='affinity' diverged in params_used.json"

    img_a = np.asarray(Image.open(out_a / "figure.png").convert("RGB"), dtype=int)
    img_b = np.asarray(Image.open(out_b / "figure.png").convert("RGB"), dtype=int)
    assert img_a.shape == img_b.shape
    mean_diff = float(np.mean(np.abs(img_a - img_b)))
    assert mean_diff == 0.0, f"Permutation image diff expected 0.0, got {mean_diff}"


def test_2_missing_required_col_and_foreign_extra_col(tmp: Path) -> None:
    """Case 2: Missing required interface column raises explicit error; foreign extra column passes cleanly."""
    d_miss = _copy_example(tmp / "c2_miss")
    df = pd.read_csv(d_miss / "docking-affinity-poses.csv").drop(columns=["best_affinity_kcal_mol"])
    df.to_csv(d_miss / "docking-affinity-poses.csv", index=False)
    res_miss = _run_render(d_miss, tmp / "c2_miss_out", {"dpi": 150})
    assert res_miss.returncode != 0, "Missing required column should fail loudly, not skip silently"
    assert "best_affinity_kcal_mol" in (res_miss.stderr + res_miss.stdout)

    d_extra = _copy_example(tmp / "c2_extra")
    df_ex = pd.read_csv(d_extra / "docking-affinity-poses.csv").head(1)
    df_ex["custom_notes_col"] = "extra_user_metadata"
    df_ex.to_csv(d_extra / "docking-affinity-poses.csv", index=False)
    res_ex = _run_render(d_extra, tmp / "c2_extra_out", {"dpi": 150})
    assert res_ex.returncode == 0, f"Extra column should be tolerated cleanly: {res_ex.stderr}"


def test_3_zero_true_hbond_honesty(tmp: Path) -> None:
    """Case 3: Zero-true-H-bond ligand (amlodipine) must emit 0 true H-bonds and ZERO green dashed H-bond lines."""
    d_zero = _copy_example(tmp / "c3_zero")
    df = pd.read_csv(d_zero / "docking-affinity-poses.csv")
    df_zero = df[df["drug_name"] == "amlodipine"].copy()
    assert len(df_zero) == 1
    df_zero.to_csv(d_zero / "docking-affinity-poses.csv", index=False)

    out_dir = tmp / "c3_zero_out"
    res = _run_render(d_zero, out_dir, {"dpi": 150, "show_legend_strip": False, "hbond_2d_color": "#00AA55"})
    assert res.returncode == 0, f"Zero-HB render failed: {res.stderr}"

    params = json.loads((out_dir / "params_used.json").read_text(encoding="utf-8"))
    rec = params["complexes"][0]
    assert rec["n_true_hbonds_prolif"] == 0, f"Expected 0 true H-bonds, got {rec['n_true_hbonds_prolif']}"
    assert all(n["kind"] != "hbond" for n in rec["rendered_2d_nodes"]), "Zero-HB drug must not draw 2D H-bond node"
    assert any(n["kind"] == "polar" for n in rec["rendered_2d_nodes"]), "Expected non-H-bond polar contact preserved"
    svg_txt = (out_dir / "figure.svg").read_text(encoding="utf-8")
    # Distinct H-bond stroke color (#00aa55), H-bond pill fill (#f0fdf4), and Å distance labels must be absent
    assert "#00aa55" not in svg_txt.lower(), "Green H-bond stroke leaked onto 0-H-bond SVG!"
    assert "#f0fdf4" not in svg_txt.lower(), "Green H-bond residue pill leaked onto 0-H-bond SVG!"
    assert "\u00c5" not in svg_txt, "Å distance label leaked onto 0-H-bond SVG!"


def test_4_same_residue_priority_dedup_and_cap() -> None:
    """Case 4: Deterministic same-residue priority (hbond > polar > hydrophobic) and max_2d_residues cap."""
    synthetic_inter = {
        "true_hbonds": [
            {"residue": "GLU391", "ligand_atom_index": 0, "distance_angstrom": 3.00},
            {"residue": "ASN392", "ligand_atom_index": 1, "distance_angstrom": 3.02},
        ],
        "polar_contacts": [
            {"residue": "GLU391", "ligand_atom_index": 0, "distance_angstrom": 2.85},  # must be suppressed by hbond
            {"residue": "ASN392", "ligand_atom_index": 1, "distance_angstrom": 2.90},  # must be suppressed by hbond
            {"residue": "GLN393", "ligand_atom_index": 2, "distance_angstrom": 3.10},
            {"residue": "GLN393", "ligand_atom_index": 2, "distance_angstrom": 3.40},  # duplicate same residue
        ],
        "hydrophobic_contacts": [
            {"residue": "GLU391", "distance_angstrom": 3.60},  # must be suppressed by hbond
            {"residue": "GLN393", "distance_angstrom": 3.70},  # must be suppressed by polar
            {"residue": "ILE346", "distance_angstrom": 3.80},
            {"residue": "LEU252", "distance_angstrom": 3.90},
            {"residue": "MET247", "distance_angstrom": 4.00},
            {"residue": "MET248", "distance_angstrom": 4.10},
            {"residue": "VAL244", "distance_angstrom": 4.20},
            {"residue": "LEU355", "distance_angstrom": 4.30},
            {"residue": "LEU394", "distance_angstrom": 4.40},
        ],
    }
    pts = np.array([[0.1, 0.2], [-0.2, 0.1], [0.0, -0.2]], dtype=float)
    nodes = docking_panel.select_2d_interaction_nodes(synthetic_inter, pts, max_2d_residues=8)
    assert len(nodes) == 8, f"Expected cap=8, got {len(nodes)}"
    by_res = {n["residue"]: n["kind"] for n in nodes}
    assert len(by_res) == 8, "Duplicate residues appeared in 2D node selection!"
    assert by_res["GLU391"] == "hbond"
    assert by_res["ASN392"] == "hbond"
    assert by_res["GLN393"] == "polar"
    assert "LEU394" not in by_res, "9th lowest-priority hydrophobic residue should be deterministically trimmed"


def test_5_single_and_odd_even_grid_boundaries(tmp: Path) -> None:
    """Case 5: N=1 (1x1), N=2 (1x2), and N=3 (2x2 odd-count with empty slot) render cleanly."""
    # N=1
    d1 = _copy_example(tmp / "c5_n1")
    pd.read_csv(d1 / "docking-affinity-poses.csv").head(1).to_csv(d1 / "docking-affinity-poses.csv", index=False)
    o1 = tmp / "c5_out1"
    r1 = _run_render(d1, o1, {"dpi": 150})
    assert r1.returncode == 0, f"N=1 failed: {r1.stderr}"
    p1 = json.loads((o1 / "params_used.json").read_text(encoding="utf-8"))
    assert p1["grid"] == {"n_rows": 1, "n_cols": 1, "n_complexes": 1}

    # N=3 (odd multi-drug in 2-col grid)
    d3 = _copy_example(tmp / "c5_n3")
    df3 = pd.read_csv(d3 / "docking-affinity-poses.csv")
    row_extra = df3.iloc[[0]].copy()
    row_extra["drug_name"] = "gabapentin-enacarbil-rep"
    row_extra["display_name"] = "Gabapentin-enacarbil B"
    df3 = pd.concat([df3, row_extra], ignore_index=True)
    df3.to_csv(d3 / "docking-affinity-poses.csv", index=False)
    o3 = tmp / "c5_out3"
    r3 = _run_render(d3, o3, {"dpi": 150})
    assert r3.returncode == 0, f"N=3 failed: {r3.stderr}"
    p3 = json.loads((o3 / "params_used.json").read_text(encoding="utf-8"))
    assert p3["grid"] == {"n_rows": 2, "n_cols": 2, "n_complexes": 3}
    for ext in ("png", "pdf", "svg"):
        assert (o3 / f"figure.{ext}").stat().st_size > 0


def test_6_missing_complex_file_hard_error(tmp: Path) -> None:
    """Case 6: Nonexistent complex_pdb_path fails explicitly rather than rendering empty placeholder."""
    d_bad = _copy_example(tmp / "c6_bad")
    df = pd.read_csv(d_bad / "docking-affinity-poses.csv")
    df.loc[0, "complex_pdb_path"] = "complexes/does_not_exist.pdb"
    df.to_csv(d_bad / "docking-affinity-poses.csv", index=False)
    res = _run_render(d_bad, tmp / "c6_bad_out", {"dpi": 150})
    assert res.returncode != 0, "Missing complex PDB file MUST raise an explicit error"
    assert "does_not_exist.pdb" in (res.stderr + res.stdout)


def test_7_style_override_and_invalid_param_rejection(tmp: Path) -> None:
    """Case 7: Valid style overrides propagate into params_used.json; invalid style values fail fast."""
    d_ok = _copy_example(tmp / "c7_ok")
    o_ok = tmp / "c7_ok_out"
    res_ok = _run_render(
        d_ok,
        o_ok,
        {"dpi": 150, "n_cols": 1, "max_2d_residues": 4, "helix_color": "#0088AA", "sort_order": "alphabetical"},
    )
    assert res_ok.returncode == 0, f"Style override failed: {res_ok.stderr}"
    p_ok = json.loads((o_ok / "params_used.json").read_text(encoding="utf-8"))
    assert p_ok["grid"]["n_cols"] == 1
    assert p_ok["style_effective"]["max_2d_residues"] == 4
    assert p_ok["style_effective"]["helix_color"] == "#0088AA"
    assert [c["drug_name"] for c in p_ok["complexes"]] == ["amlodipine", "gabapentin-enacarbil"]
    assert all(len(c["rendered_2d_nodes"]) <= 4 for c in p_ok["complexes"])

    res_bad = _run_render(d_ok, tmp / "c7_bad_out", {"max_2d_residues": 0})
    assert res_bad.returncode != 0, "Invalid max_2d_residues=0 must be rejected"

    res_unk = _run_render(d_ok, tmp / "c7_unk_out", {"nonexistent_style_key": 123})
    assert res_unk.returncode != 0, "Unknown style key must be rejected"


def test_8_zero_drive_letter_leaks_and_canvas_purity(tmp: Path) -> None:
    """Case 8: Zero drive-letter paths across template assets/outputs and zero prose disclaimers on canvas."""
    d_run = _copy_example(tmp / "c8_run")
    o_run = tmp / "c8_out"
    res = _run_render(d_run, o_run, {"dpi": 200})
    assert res.returncode == 0, f"Case 8 render failed: {res.stderr}"

    pat = re.compile(r"(?<![A-Za-z0-9_])[A-Za-z]:[/\\]")
    scan_files = [
        TPL_DIR / "spec.json",
        TPL_DIR / "runtime.json",
        TPL_DIR / "code" / "render.py",
        TPL_DIR / "code" / "panel.py",
        TPL_DIR / "example" / "docking-affinity-poses.csv",
        o_run / "params_used.json",
        o_run / "figure.svg",
    ]
    for fp in scan_files:
        txt = fp.read_text(encoding="utf-8", errors="ignore")
        hits = pat.findall(txt)
        assert not hits, f"Drive-letter path leak {hits} found in {fp.name}"

    svg_txt = (o_run / "figure.svg").read_text(encoding="utf-8")
    for forbidden in ("NOT experimental", "DeltaG", "Disclaimer", "Ki/IC50"):
        assert forbidden.lower() not in svg_txt.lower(), f"Iron Law 7A violation: '{forbidden}' stamped on SVG canvas"


def test_9_cross_process_determinism(tmp: Path) -> None:
    """Case 9: Two independent subprocess executions produce identical params_used.json and 0.0-diff PNG."""
    d_det = _copy_example(tmp / "c9_det")
    o1, o2 = tmp / "c9_out1", tmp / "c9_out2"
    r1 = _run_render(d_det, o1, {"dpi": 200})
    r2 = _run_render(d_det, o2, {"dpi": 200})
    assert r1.returncode == 0 and r2.returncode == 0
    assert (o1 / "params_used.json").read_text(encoding="utf-8") == (o2 / "params_used.json").read_text(encoding="utf-8")
    im1 = np.asarray(Image.open(o1 / "figure.png").convert("RGB"), dtype=int)
    im2 = np.asarray(Image.open(o2 / "figure.png").convert("RGB"), dtype=int)
    assert float(np.mean(np.abs(im1 - im2))) == 0.0


def test_10_missing_bond_order_ligand_rejected(tmp: Path) -> None:
    """Case 10 (BLOCKER #1a): Dropping or emptying ligand_sdf_path fails loudly (zero silent PDB bond guessing)."""
    d_drop = _copy_example(tmp / "c10_drop")
    df = pd.read_csv(d_drop / "docking-affinity-poses.csv").drop(columns=["ligand_sdf_path"])
    df.to_csv(d_drop / "docking-affinity-poses.csv", index=False)
    r_drop = _run_render(d_drop, tmp / "c10_drop_out", {"dpi": 150})
    assert r_drop.returncode != 0, "Missing ligand_sdf_path column MUST raise ValueError"
    assert "ligand_sdf_path" in (r_drop.stderr + r_drop.stdout)

    d_empty = _copy_example(tmp / "c10_empty")
    df2 = pd.read_csv(d_empty / "docking-affinity-poses.csv")
    df2.loc[0, "ligand_sdf_path"] = ""
    df2.to_csv(d_empty / "docking-affinity-poses.csv", index=False)
    r_empty = _run_render(d_empty, tmp / "c10_empty_out", {"dpi": 150})
    assert r_empty.returncode != 0, "Empty ligand_sdf_path value MUST raise ValueError"


def test_11_cross_drug_and_shifted_sdf_mismatch_blocked(tmp: Path) -> None:
    """Case 11 (BLOCKER #1b): Cross-drug SDF/PDB mismatch (Amlodipine SDF on Gabapentin-enacarbil PDB)
    and same-molecule shifted conformer (+1.5 A) are both hard-blocked with ValueError."""
    # 11a: Cross-drug mismatch
    d_swap = _copy_example(tmp / "c11_swap")
    df = pd.read_csv(d_swap / "docking-affinity-poses.csv").head(1).copy()
    df.loc[0, "ligand_sdf_path"] = "complexes/amlodipine_S_top1_ligand.sdf"
    df.to_csv(d_swap / "docking-affinity-poses.csv", index=False)
    r_swap = _run_render(d_swap, tmp / "c11_swap_out", {"dpi": 150})
    assert r_swap.returncode != 0, "Cross-drug SDF/PDB mismatch MUST be blocked before rendering"
    assert "mismatch" in (r_swap.stderr + r_swap.stdout).lower()

    # 11b: Same-molecule +1.5 A shifted SDF coordinate mismatch
    from rdkit import Chem

    d_shift = _copy_example(tmp / "c11_shift")
    sdf_p = d_shift / "complexes" / "gabapentin-enacarbil_R_top1_ligand.sdf"
    mol = Chem.SDMolSupplier(str(sdf_p), removeHs=False)[0]
    conf = mol.GetConformer()
    for i in range(mol.GetNumAtoms()):
        pos = conf.GetAtomPosition(i)
        conf.SetAtomPosition(i, (pos.x + 1.5, pos.y, pos.z))
    shifted_sdf = d_shift / "complexes" / "shifted.sdf"
    w = Chem.SDWriter(str(shifted_sdf))
    w.write(mol)
    w.close()

    df_s = pd.read_csv(d_shift / "docking-affinity-poses.csv").head(1).copy()
    df_s.loc[0, "ligand_sdf_path"] = "complexes/shifted.sdf"
    df_s.to_csv(d_shift / "docking-affinity-poses.csv", index=False)
    r_shift = _run_render(d_shift, tmp / "c11_shift_out", {"dpi": 150})
    assert r_shift.returncode != 0, "Shifted same-molecule SDF (+1.5 A) MUST be blocked by in-place RMSD guard"
    assert "rmsd" in (r_shift.stderr + r_shift.stdout).lower()


def test_12_absolute_input_paths_sanitized_in_receipt(tmp: Path) -> None:
    """Case 12 (BLOCKER #3): Absolute drive-letter paths in input CSV never leak into params_used.json."""
    d_abs = _copy_example(tmp / "c12_abs")
    ext_dir = tmp / "c12_external_assets"
    shutil.copytree(EXAMPLE_DIR / "complexes", ext_dir)

    df = pd.read_csv(d_abs / "docking-affinity-poses.csv").head(1).copy()
    df.loc[0, "complex_pdb_path"] = str((ext_dir / "gabapentin-enacarbil_top1_complex.pdb").resolve())
    df.loc[0, "ligand_sdf_path"] = str((ext_dir / "gabapentin-enacarbil_R_top1_ligand.sdf").resolve())
    df.to_csv(d_abs / "docking-affinity-poses.csv", index=False)

    out_abs = tmp / "c12_abs_out"
    res = _run_render(d_abs, out_abs, {"dpi": 150})
    assert res.returncode == 0, f"Absolute path input render failed: {res.stderr}"

    receipt_txt = (out_abs / "params_used.json").read_text(encoding="utf-8")
    pat = re.compile(r"(?<![A-Za-z0-9_])[A-Za-z]:[/\\]")
    assert not pat.findall(receipt_txt), f"Drive-letter path leaked into params_used.json: {pat.findall(receipt_txt)}"
    payload = json.loads(receipt_txt)
    rec = payload["complexes"][0]
    assert rec["complex_pdb"] == "gabapentin-enacarbil_top1_complex.pdb"
    assert rec["ligand_sdf"] == "gabapentin-enacarbil_R_top1_ligand.sdf"
    assert len(rec["complex_pdb_sha256_prefix"]) == 16
    assert len(rec["ligand_sdf_sha256_prefix"]) == 16
    assert rec["ligand_pose_rmsd_angstrom"] <= 0.01


def test_13_multichain_same_resnum_preservation_and_labels() -> None:
    """Case 13 (MAJOR #1): Multi-chain same-resnum residues (C:Asn392 H-bond vs D:Asn392 polar)
    are preserved distinctly with explicit chain prefixes and obey priority + cap."""
    multi_inter = {
        "true_hbonds": [
            {"chain": "C", "resname": "ASN", "resnum": 392, "residue": "ASN392", "ligand_atom_index": 0, "distance_angstrom": 2.95},
        ],
        "polar_contacts": [
            {"chain": "C", "resname": "ASN", "resnum": 392, "residue": "ASN392", "ligand_atom_index": 0, "distance_angstrom": 3.10},  # same chain C -> suppressed by C H-bond
            {"chain": "D", "resname": "ASN", "resnum": 392, "residue": "ASN392", "ligand_atom_index": 1, "distance_angstrom": 3.05},  # chain D -> MUST be preserved!
        ],
        "hydrophobic_contacts": [
            {"chain": "C", "resname": "LEU", "resnum": 252, "residue": "LEU252", "distance_angstrom": 3.70},
            {"chain": "D", "resname": "LEU", "resnum": 252, "residue": "LEU252", "distance_angstrom": 3.85},
            {"chain": "D", "resname": "ASN", "resnum": 392, "residue": "ASN392", "distance_angstrom": 3.90},  # chain D -> suppressed by D polar
            {"chain": "C", "resname": "ILE", "resnum": 346, "residue": "ILE346", "distance_angstrom": 4.10},
        ],
    }
    pts = np.array([[0.1, 0.2], [-0.2, 0.1]], dtype=float)
    nodes = docking_panel.select_2d_interaction_nodes(multi_inter, pts, max_2d_residues=4)
    assert len(nodes) == 4, f"Expected cap=4, got {len(nodes)}"
    by_label = {n["label"]: n["kind"] for n in nodes}
    assert by_label["C:Asn392"] == "hbond", f"Missing or misclassified C:Asn392: {by_label}"
    assert by_label["D:Asn392"] == "polar", f"D:Asn392 was swallowed by C:Asn392! Got {by_label}"
    assert by_label["C:Leu252"] == "hydrophobic"
    assert by_label["D:Leu252"] == "hydrophobic"
    assert "C:Ile346" not in by_label, "5th residue should be trimmed cleanly by cap=4"


def test_14_native_prolif_hydrophobic_distance_passthrough() -> None:
    """Case 14 (MAJOR #2): Raising hydrophobic_max_dist_a from 4.5 A to 5.5 A passes through natively
    to ProLIF Hydrophobic and detects real 4.5-5.5 A hydrophobic contacts."""
    spec_style = json.loads((TPL_DIR / "spec.json").read_text(encoding="utf-8"))["style"]
    pdb_p = EXAMPLE_DIR / "complexes" / "gabapentin-enacarbil_top1_complex.pdb"
    sdf_p = EXAMPLE_DIR / "complexes" / "gabapentin-enacarbil_R_top1_ligand.sdf"

    s45 = dict(spec_style, hydrophobic_max_dist_a=4.5)
    s55 = dict(spec_style, hydrophobic_max_dist_a=5.5)
    inter45, _, _ = docking_panel.extract_complex_interactions(pdb_p, sdf_p, s45)
    inter55, _, _ = docking_panel.extract_complex_interactions(pdb_p, sdf_p, s55)

    res45 = {h["residue"] for h in inter45["hydrophobic_contacts"]}
    res55 = {h["residue"] for h in inter55["hydrophobic_contacts"]}
    shell_45_55 = [h for h in inter55["hydrophobic_contacts"] if 4.5 < h["distance_angstrom"] <= 5.5]
    assert len(res55) > len(res45), f"Expected more hydrophobic contacts at 5.5 A than 4.5 A ({len(res55)} vs {len(res45)})"
    assert len(shell_45_55) >= 1, f"Expected real 4.5-5.5 A hydrophobic contacts detected natively by ProLIF; got {inter55['hydrophobic_contacts']}"


def main() -> int:
    tests = [
        ("1_row_column_permutation_invariance", test_1_row_column_permutation_invariance, True),
        ("2_missing_required_col_and_foreign_extra_col", test_2_missing_required_col_and_foreign_extra_col, True),
        ("3_zero_true_hbond_honesty", test_3_zero_true_hbond_honesty, True),
        ("4_same_residue_priority_dedup_and_cap", test_4_same_residue_priority_dedup_and_cap, False),
        ("5_single_and_odd_even_grid_boundaries", test_5_single_and_odd_even_grid_boundaries, True),
        ("6_missing_complex_file_hard_error", test_6_missing_complex_file_hard_error, True),
        ("7_style_override_and_invalid_param_rejection", test_7_style_override_and_invalid_param_rejection, True),
        ("8_zero_drive_letter_leaks_and_canvas_purity", test_8_zero_drive_letter_leaks_and_canvas_purity, True),
        ("9_cross_process_determinism", test_9_cross_process_determinism, True),
        ("10_missing_bond_order_ligand_rejected", test_10_missing_bond_order_ligand_rejected, True),
        ("11_cross_drug_and_shifted_sdf_mismatch_blocked", test_11_cross_drug_and_shifted_sdf_mismatch_blocked, True),
        ("12_absolute_input_paths_sanitized_in_receipt", test_12_absolute_input_paths_sanitized_in_receipt, True),
        ("13_multichain_same_resnum_preservation_and_labels", test_13_multichain_same_resnum_preservation_and_labels, False),
        ("14_native_prolif_hydrophobic_distance_passthrough", test_14_native_prolif_hydrophobic_distance_passthrough, False),
    ]
    with tempfile.TemporaryDirectory(prefix="test_docking_3d2d_") as tmp_str:
        tmp = Path(tmp_str)
        for name, fn, needs_tmp in tests:
            if needs_tmp:
                fn(tmp)
            else:
                fn()
            print(f"PASS  {name}", flush=True)
    print(f"ALL_TESTS_PASSED ({len(tests)}/{len(tests)})", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
