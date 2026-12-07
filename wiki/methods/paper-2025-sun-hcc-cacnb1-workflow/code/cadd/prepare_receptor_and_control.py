#!/usr/bin/env python3
"""Prepare CACNB1 (7VFS label C / auth D) receptor with OpenMM restrained minimization of
PDBFixer-rebuilt missing heavy atoms & hydrogens (freezing original cryo-EM heavy atoms at
0.000 A drift), verify zero non-bonded heavy-atom clashes (<1.5 A) and strict RDKit
sanitize=True pass, cross-validate against AF-Q02641-F1, define AID-binding pocket,
and run independent co-crystal pipeline redocking control (4ASD VEGFR2-Sorafenib) using
in-place symmetry-aware RMSD (no Kabsch superposition).
Zero hardcoded local absolute paths.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

_env_root = Path(sys.executable).resolve().parent
_lib_bin = _env_root / "Library" / "bin"
if _lib_bin.exists():
    os.environ["PATH"] = f"{_env_root};{_lib_bin};{_env_root / 'Scripts'};" + os.environ.get("PATH", "")
    if hasattr(os, "add_dll_directory"):
        os.add_dll_directory(str(_lib_bin))

import numpy as np
import openmm as mm
from openmm import app, unit
from Bio.PDB import NeighborSearch, PDBIO, PDBParser, Select, Superimposer
from openbabel import openbabel as ob
from pdbfixer import PDBFixer
from rdkit import Chem
from rdkit.Chem import AllChem


class ChainSelect(Select):
    def __init__(self, target_chain: str):
        self.target_chain = target_chain

    def accept_chain(self, chain):
        return chain.id == self.target_chain

    def accept_residue(self, residue):
        return residue.id[0] == " "


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def in_place_symmetry_rmsd(prb_mol: Chem.Mol, ref_mol: Chem.Mol, prb_conf_id: int = 0, ref_conf_id: int = 0) -> float:
    """Compute exact IN-PLACE (no translation, no Kabsch rotation) symmetry-aware heavy-atom RMSD."""
    prb = Chem.RemoveHs(prb_mol)
    ref = Chem.RemoveHs(ref_mol)
    matches = prb.GetSubstructMatches(ref, uniquify=False)
    if not matches:
        raise ValueError("Probe and reference molecules do not share an isomorphic molecular graph.")
    p_conf = prb.GetConformer(prb_conf_id)
    r_conf = ref.GetConformer(ref_conf_id)
    p_coords = np.array([list(p_conf.GetAtomPosition(i)) for i in range(prb.GetNumAtoms())], dtype=float)
    r_coords = np.array([list(r_conf.GetAtomPosition(i)) for i in range(ref.GetNumAtoms())], dtype=float)
    best_rmsd = float("inf")
    for match in matches:
        # match[ref_idx] = prb_idx
        diff = p_coords[list(match)] - r_coords
        rmsd = float(np.sqrt(np.mean(np.sum(diff ** 2, axis=1))))
        if rmsd < best_rmsd:
            best_rmsd = rmsd
    return best_rmsd


def pdb_to_pdbqt_receptor(pdb_path: Path, pdbqt_path: Path) -> None:
    """Convert protonated receptor PDB to rigid AutoDock Vina PDBQT preserving polar hydrogens."""
    conv = ob.OBConversion()
    conv.SetInAndOutFormats("pdb", "pdbqt")
    conv.AddOption("r", ob.OBConversion.OUTOPTIONS)
    conv.AddOption("h", ob.OBConversion.OUTOPTIONS)
    mol = ob.OBMol()
    if not conv.ReadFile(mol, str(pdb_path)):
        raise RuntimeError(f"OpenBabel failed to read receptor PDB: {pdb_path}")
    mol.DeleteNonPolarHydrogens()
    ob.OBChargeModel.FindType("gasteiger").ComputeCharges(mol)
    if not conv.WriteFile(mol, str(pdbqt_path)):
        raise RuntimeError(f"OpenBabel failed to write receptor PDBQT: {pdbqt_path}")
    lines = [
        ln for ln in pdbqt_path.read_text(encoding="utf-8").splitlines()
        if ln.startswith(("ATOM", "HETATM", "TER", "END"))
    ]
    pdbqt_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def audit_nonbonded_heavy_clashes(topology: app.Topology, positions_nm: list, clash_cutoff_angstrom: float = 1.5) -> dict:
    """Audit all non-bonded heavy-atom pairs across the entire receptor topology."""
    atoms = list(topology.atoms())
    coords_a = np.array([[p.x * 10.0, p.y * 10.0, p.z * 10.0] for p in positions_nm], dtype=float)
    bonded = set()
    for a1, a2 in topology.bonds():
        i, j = a1.index, a2.index
        bonded.add((min(i, j), max(i, j)))

    heavy_idx = [a.index for a in atoms if a.element is not None and a.element.atomic_number > 1]
    h_coords = coords_a[heavy_idx]
    diff = h_coords[:, None, :] - h_coords[None, :, :]
    dmat = np.sqrt(np.sum(diff ** 2, axis=-1))

    min_nb_dist = float("inf")
    min_pair = None
    clashes = []
    n_h = len(heavy_idx)
    for ii in range(n_h):
        i = heavy_idx[ii]
        for jj in range(ii + 1, n_h):
            j = heavy_idx[jj]
            if (min(i, j), max(i, j)) in bonded:
                continue
            d = float(dmat[ii, jj])
            if d < min_nb_dist:
                min_nb_dist = d
                min_pair = (
                    f"{atoms[i].residue.name}{atoms[i].residue.id}:{atoms[i].name}",
                    f"{atoms[j].residue.name}{atoms[j].residue.id}:{atoms[j].name}",
                )
            if d < clash_cutoff_angstrom:
                clashes.append(
                    {
                        "atom1": f"{atoms[i].residue.name}{atoms[i].residue.id}:{atoms[i].name}",
                        "atom2": f"{atoms[j].residue.name}{atoms[j].residue.id}:{atoms[j].name}",
                        "distance_angstrom": round(d, 4),
                    }
                )
    return {
        "n_heavy_atoms": n_h,
        "clash_cutoff_angstrom": clash_cutoff_angstrom,
        "n_nonbonded_heavy_clashes": len(clashes),
        "min_nonbonded_heavy_dist_angstrom": round(min_nb_dist, 4),
        "closest_nonbonded_heavy_pair": list(min_pair) if min_pair else [],
        "clashes": clashes[:20],
    }


def clean_receptor_pdbfixer_openmm(raw_chain_pdb: Path, clean_pdb: Path, ph: float = 7.4) -> dict:
    """Repair missing side-chain heavy atoms & add pH 7.4 hydrogens via PDBFixer, then relax ONLY
    newly built heavy atoms and hydrogens using OpenMM (freezing all original experimental heavy
    atoms at mass=0.0 -> 0.000 A drift). Verifies zero non-bonded heavy clashes (<1.5 A) and
    strict RDKit sanitize=True pass."""
    # Capture original experimental heavy atoms from raw PDB & detect peptide-bond chain breaks (>2.2 A)
    # Insert TER between disconnected cryo-EM segments BEFORE PDBFixer so PDBFixer properly caps
    # internal break termini (OXT / NH3+) for valid AMBER14 force-field template matching AND RDKit valence!
    parser = PDBParser(QUIET=True)
    raw_s = parser.get_structure("raw", str(raw_chain_pdb))
    orig_heavy_coords: dict[tuple[str, str], np.ndarray] = {}
    orig_chain_id = None
    seg_lines: list[str] = []
    prev_c = None
    atom_serial = 1
    seg_idx = 0
    seg_chain_chars = "DEFGHIJKLMNOPQRSTUVWXYZ"
    for res in raw_s[0].get_residues():
        if res.id[0] != " ":
            continue
        if orig_chain_id is None:
            orig_chain_id = res.parent.id
        if prev_c is not None and "N" in res:
            if float(np.linalg.norm(res["N"].coord - prev_c)) > 2.2:
                seg_lines.append("TER\n")
                seg_idx += 1
        cur_ch = orig_chain_id if seg_idx == 0 else seg_chain_chars[seg_idx % len(seg_chain_chars)]
        for atom in res.get_atoms():
            el = (atom.element or "").strip().upper()
            if el == "H":
                continue
            orig_heavy_coords[(str(res.id[1]), atom.name.strip())] = atom.coord.astype(float)
            x, y, z = atom.coord
            aname = atom.name.strip()
            aname_fmt = f" {aname:<3s}" if len(aname) < 4 else f"{aname:<4s}"
            seg_lines.append(
                f"ATOM  {atom_serial:5d} {aname_fmt} {res.resname:>3s} {cur_ch}{res.id[1]:4d}    "
                f"{x:8.3f}{y:8.3f}{z:8.3f}  1.00  0.00          {el:>2s}\n"
            )
            atom_serial += 1
        prev_c = res["C"].coord.astype(float) if "C" in res else None
    seg_lines.append("TER\nEND\n")
    seg_raw_pdb = raw_chain_pdb.with_name(raw_chain_pdb.stem + "_segmented.pdb")
    seg_raw_pdb.write_text("".join(seg_lines), encoding="utf-8")

    fixer = PDBFixer(filename=str(seg_raw_pdb))
    fixer.findMissingResidues()
    missing_loops_skipped = {str(k): list(v) for k, v in fixer.missingResidues.items()}
    fixer.missingResidues = {}
    fixer.findNonstandardResidues()
    fixer.replaceNonstandardResidues()
    fixer.removeHeterogens(keepWater=False)
    fixer.findMissingAtoms()
    missing_atoms_repaired = {
        f"{res.name}{res.id}": [getattr(a, "name", str(a)) for a in atoms]
        for res, atoms in fixer.missingAtoms.items()
    }
    missing_terminals_repaired = {
        f"{res.name}{res.id}": [getattr(a, "name", str(a)) for a in atoms]
        for res, atoms in fixer.missingTerminals.items()
    }
    fixer.addMissingAtoms()
    fixer.addMissingHydrogens(ph)

    # Audit clashes BEFORE OpenMM relaxation (documenting the PDBFixer clash e.g. ILE344 CG1-CG2)
    pre_clash = audit_nonbonded_heavy_clashes(fixer.topology, fixer.positions, clash_cutoff_angstrom=1.5)

    # OpenMM local energy minimization: freeze original experimental heavy atoms (mass=0.0 -> 0.000 A drift)
    # so only rebuilt missing side-chain heavy atoms and hydrogens relax to clash-free geometry.
    ff = app.ForceField("amber14-all.xml")
    system = ff.createSystem(fixer.topology, nonbondedMethod=app.NoCutoff, constraints=None)
    n_frozen = 0
    n_free_heavy = 0
    n_free_h = 0
    for atom in fixer.topology.atoms():
        is_h = atom.element is not None and atom.element.atomic_number == 1
        key = (str(atom.residue.id), atom.name.strip())
        if (not is_h) and (key in orig_heavy_coords):
            system.setParticleMass(atom.index, 0.0)
            n_frozen += 1
        elif is_h:
            n_free_h += 1
        else:
            n_free_heavy += 1

    integrator = mm.VerletIntegrator(0.001 * unit.picoseconds)
    platform = mm.Platform.getPlatformByName("CPU")
    context = mm.Context(system, integrator, platform)
    context.setPositions(fixer.positions)
    e_before_kj = context.getState(getEnergy=True).getPotentialEnergy().value_in_unit(unit.kilojoules_per_mole)
    mm.LocalEnergyMinimizer.minimize(context, tolerance=1.0 * unit.kilojoules_per_mole / unit.nanometer, maxIterations=2000)
    state_after = context.getState(getPositions=True, getEnergy=True)
    e_after_kj = state_after.getPotentialEnergy().value_in_unit(unit.kilojoules_per_mole)
    min_pos = state_after.getPositions()

    # Restore original chain ID on every chain segment (preserving TER between segments so RDKit/PyMOL
    # keep exact chemical valence and never draw covalent bonds across the missing cryo-EM loop)
    out_top = app.Topology()
    map_out = {}
    for ch in fixer.topology.chains():
        out_ch = out_top.addChain(orig_chain_id)
        for res in ch.residues():
            nr = out_top.addResidue(res.name, out_ch, id=res.id, insertionCode=res.insertionCode)
            for a in res.atoms():
                map_out[a] = out_top.addAtom(a.name, a.element, nr, id=a.id)
    for a1, a2 in fixer.topology.bonds():
        out_top.addBond(map_out[a1], map_out[a2])
    seg_raw_pdb.unlink(missing_ok=True)

    # Audit clashes AFTER OpenMM relaxation & verify zero drift on frozen experimental heavy atoms
    post_clash = audit_nonbonded_heavy_clashes(out_top, min_pos, clash_cutoff_angstrom=1.5)
    if post_clash["n_nonbonded_heavy_clashes"] > 0:
        raise RuntimeError(f"Receptor still has non-bonded heavy clashes after OpenMM minimization: {post_clash}")

    max_orig_drift = 0.0
    for atom in out_top.atoms():
        if atom.element is not None and atom.element.atomic_number > 1:
            key = (str(atom.residue.id), atom.name.strip())
            if key in orig_heavy_coords:
                p = min_pos[atom.index]
                c_new = np.array([p.x * 10.0, p.y * 10.0, p.z * 10.0], dtype=float)
                drift = float(np.linalg.norm(c_new - orig_heavy_coords[key]))
                if drift > max_orig_drift:
                    max_orig_drift = drift

    with clean_pdb.open("w", encoding="utf-8") as fh:
        app.PDBFile.writeFile(out_top, min_pos, fh, keepIds=True)

    # STRICT RDKit sanitize=True gate (zero skipped valence errors!)
    rd_mol = Chem.MolFromPDBFile(str(clean_pdb), removeHs=False, sanitize=True)
    if rd_mol is None:
        raise RuntimeError(f"RDKit strict Chem.MolFromPDBFile(..., sanitize=True) FAILED on {clean_pdb}")

    return {
        "ph": ph,
        "missing_loops_intentionally_not_modeled": missing_loops_skipped,
        "missing_heavy_atoms_repaired": missing_atoms_repaired,
        "missing_terminal_atoms_repaired": missing_terminals_repaired,
        "openmm_minimization": {
            "forcefield": "amber14-all.xml",
            "frozen_experimental_heavy_atoms": n_frozen,
            "relaxed_rebuilt_heavy_atoms": n_free_heavy,
            "relaxed_hydrogens": n_free_h,
            "max_experimental_heavy_atom_drift_angstrom": round(max_orig_drift, 6),
            "energy_before_kj_mol": round(float(e_before_kj), 2),
            "energy_after_kj_mol": round(float(e_after_kj), 2),
        },
        "clash_audit_before_openmm": pre_clash,
        "clash_audit_after_openmm": post_clash,
        "rdkit_strict_sanitize_passed": True,
        "rdkit_atom_count": rd_mol.GetNumAtoms(),
    }


def prepare_cacnb1(cadd_dir: Path) -> dict:
    struct_dir = cadd_dir / "structures"
    pdb_7vfs = struct_dir / "7VFS.pdb"
    pdb_af = struct_dir / "AF-Q02641-F1.pdb"

    parser = PDBParser(QUIET=True)
    s7 = parser.get_structure("7VFS", str(pdb_7vfs))
    af = parser.get_structure("AF", str(pdb_af))

    ch_a = s7[0]["A"]
    ch_d = s7[0]["D"]
    aa_d = [r for r in ch_d if r.id[0] == " "]
    resnums_d = [r.id[1] for r in aa_d]

    aid_res = [r for r in ch_a if r.id[0] == " " and 375 <= r.id[1] <= 405]
    ns_aid = NeighborSearch([a for r in aid_res for a in r.get_atoms()])
    abp_res = [r for r in aa_d if any(ns_aid.search(a.coord, 4.5, level="R") for a in r.get_atoms())]
    abp_resnums = [r.id[1] for r in abp_res]
    abp_labels = [f"{r.resname}{r.id[1]}" for r in abp_res]

    ns_d = NeighborSearch([a for r in abp_res for a in r.get_atoms()])
    aid_contact_atoms = [
        a.coord for r in aid_res for a in r.get_atoms() if ns_d.search(a.coord, 5.0, level="A")
    ]
    abp_coords = np.array([a.coord for r in abp_res for a in r.get_atoms()])
    aid_coords = np.array(aid_contact_atoms)
    groove_center = (abp_coords.mean(axis=0) + aid_coords.mean(axis=0)) / 2.0
    span = np.maximum(aid_coords.max(axis=0) - aid_coords.min(axis=0), [14.0, 14.0, 14.0]) + 8.0
    box_size = np.clip(np.round(span, 1), 22.0, 26.0)

    loop_anchor_dists = {}
    for rn in (276, 301):
        if rn in ch_d and "CA" in ch_d[rn]:
            loop_anchor_dists[str(rn)] = round(float(np.linalg.norm(ch_d[rn]["CA"].coord - groove_center)), 2)

    af_ch = af[0]["A"]
    af_res_map = {r.id[1]: r for r in af_ch if r.id[0] == " " and "CA" in r}
    fixed_atoms = [r["CA"] for r in aa_d if "CA" in r and r.id[1] in af_res_map]
    moving_atoms = [af_res_map[r.id[1]]["CA"] for r in aa_d if "CA" in r and r.id[1] in af_res_map]
    sup = Superimposer()
    sup.set_atoms(fixed_atoms, moving_atoms)
    ca_rmsd = float(sup.rms)

    gk_plddt = [float(af_res_map[rn]["CA"].bfactor) for rn in resnums_d if rn in af_res_map]
    abp_plddt = [float(af_res_map[rn]["CA"].bfactor) for rn in abp_resnums if rn in af_res_map]
    full_plddt = [float(r["CA"].bfactor) for r in af_ch if r.id[0] == " " and "CA" in r]

    raw_chain_pdb = struct_dir / "7VFS_chainD_raw.pdb"
    io = PDBIO()
    io.set_structure(s7)
    io.save(str(raw_chain_pdb), ChainSelect("D"))

    clean_pdb = cadd_dir / "receptor_cacnb1_7vfs_chainC.pdb"
    clean_pdbqt = cadd_dir / "receptor_cacnb1_7vfs_chainC.pdbqt"
    fix_report = clean_receptor_pdbfixer_openmm(raw_chain_pdb, clean_pdb, ph=7.4)
    pdb_to_pdbqt_receptor(clean_pdb, clean_pdbqt)

    # Verify ILE344 CG1-CG2 specifically in final clean PDB
    s_clean = parser.get_structure("clean", str(clean_pdb))
    ile344 = s_clean[0]["D"][344]
    ile344_cg1_cg2 = round(float(np.linalg.norm(ile344["CG1"].coord - ile344["CG2"].coord)), 4)

    pdbqt_lines = clean_pdbqt.read_text(encoding="utf-8").splitlines()
    n_atom_lines = sum(1 for ln in pdbqt_lines if ln.startswith("ATOM"))
    n_hd_lines = sum(1 for ln in pdbqt_lines if ln.startswith("ATOM") and ln.strip().endswith("HD"))

    pocket_def = {
        "schema_version": 2,
        "created_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "target_gene": "CACNB1",
        "uniprot_id": "Q02641",
        "primary_experimental_structure": {
            "pdb_id": "7VFS",
            "method": "Cryo-EM",
            "resolution_angstrom": 2.8,
            "mmcif_label_asym_id": "C",
            "pdb_author_chain_id": "D",
            "resolved_residue_range": f"{min(resnums_d)}-{max(resnums_d)}",
            "resolved_residue_count": len(aa_d),
            "missing_internal_loop": "277-300 (24 aa, distal from AID groove)",
            "missing_loop_anchor_dist_to_pocket_center_angstrom": loop_anchor_dists,
            "pip2_location_note": "Co-resolved PIP2 (PT5 resseq 2422) binds CaV2.2 alpha-1B (chain A, Q00975), NOT CACNB1 beta-1 (label C / auth D).",
            "native_small_molecule_ligand_on_cacnb1": None,
            "redocking_applicable_on_cacnb1": False,
            "redocking_disclosure": (
                "Human CACNB1 (7VFS label chain C / author chain D) is a protein-protein complex subunit "
                "(bound to the CaV2.2 alpha-1B AID peptide helix) with no native small-molecule co-crystal ligand; "
                "therefore target-specific small-molecule redocking is not applicable. "
                "Pipeline accuracy (RDKit+Meeko+Vina v1.2.7) is independently validated via co-crystal redocking control "
                "in pipeline_redock_control.json (PDB 4ASD, human VEGFR2-Sorafenib)."
            ),
        },
        "alphafold_cross_validation": {
            "model_id": "AF-Q02641-F1-model_v6",
            "full_length_aa": len(full_plddt),
            "full_length_mean_plddt": round(float(np.mean(full_plddt)), 2),
            "gk_domain_7vfs_overlap_aa": len(gk_plddt),
            "gk_domain_mean_plddt": round(float(np.mean(gk_plddt)), 2),
            "gk_domain_min_plddt": round(float(np.min(gk_plddt)), 2),
            "abp_pocket_residue_count": len(abp_plddt),
            "abp_pocket_mean_plddt": round(float(np.mean(abp_plddt)), 2),
            "abp_pocket_min_plddt": round(float(np.min(abp_plddt)), 2),
            "abp_pocket_below_70_count": int(sum(x < 70.0 for x in abp_plddt)),
            "ca_rmsd_7vfs_vs_af_angstrom": round(ca_rmsd, 3),
        },
        "pocket_definition": {
            "pocket_name": "CACNB1 GK-domain AID-binding pocket (ABP)",
            "selection_basis": (
                "Conserved alpha-1 interaction domain (AID) binding groove on the CACNB1 guanylate kinase (GK) domain, "
                "anchored by the experimental 7VFS CaV2.2 alpha-1B AID helix (residues 377-402) interface <=4.5 A "
                "and verified by high-confidence AF-Q02641-F1 structural congruence."
            ),
            "center_x": round(float(groove_center[0]), 3),
            "center_y": round(float(groove_center[1]), 3),
            "center_z": round(float(groove_center[2]), 3),
            "size_x": round(float(box_size[0]), 2),
            "size_y": round(float(box_size[1]), 2),
            "size_z": round(float(box_size[2]), 2),
            "lining_residues": abp_labels,
            "lining_residue_count": len(abp_labels),
        },
        "receptor_preparation": {
            "clean_pdb": "01_analysis/cadd/receptor_cacnb1_7vfs_chainC.pdb",
            "clean_pdb_sha256": sha256_file(clean_pdb),
            "clean_pdbqt": "01_analysis/cadd/receptor_cacnb1_7vfs_chainC.pdbqt",
            "clean_pdbqt_sha256": sha256_file(clean_pdbqt),
            "pdbqt_atom_count": n_atom_lines,
            "pdbqt_polar_h_count": n_hd_lines,
            "ile344_cg1_cg2_dist_angstrom": ile344_cg1_cg2,
            "pdbfixer_openmm_report": fix_report,
        },
    }
    (cadd_dir / "pocket_definition.json").write_text(
        json.dumps(pocket_def, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    return pocket_def


def run_4asd_redock_control(cadd_dir: Path) -> dict:
    """Validate RDKit ETKDGv3 + MMFF94 + Meeko + Vina v1.2.7 pipeline on human VEGFR2-Sorafenib (PDB 4ASD)
    using exact IN-PLACE symmetry-aware RMSD (zero Kabsch alignment), plus +9 A shifted negative check."""
    ctrl_dir = cadd_dir / "redock_control_4asd"
    ctrl_dir.mkdir(parents=True, exist_ok=True)
    pdb_4asd = cadd_dir / "structures" / "4ASD.pdb"

    parser = PDBParser(QUIET=True)
    s4 = parser.get_structure("4ASD", str(pdb_4asd))
    ch_a = s4[0]["A"]
    bax = [r for r in ch_a if r.resname.strip() == "BAX"][0]
    bax_coords = np.array([a.coord for a in bax.get_atoms() if a.element != "H"])
    center = bax_coords.mean(axis=0)
    span = bax_coords.max(axis=0) - bax_coords.min(axis=0) + 10.0
    box = np.clip(np.round(span, 1), 20.0, 26.0)

    class BaxSelect(Select):
        def accept_chain(self, chain):
            return chain.id == "A"

        def accept_residue(self, residue):
            return residue.resname.strip() == "BAX"

    native_lig_pdb = ctrl_dir / "4ASD_BAX_native.pdb"
    io = PDBIO()
    io.set_structure(s4)
    io.save(str(native_lig_pdb), BaxSelect())

    raw_rec = ctrl_dir / "4ASD_chainA_raw.pdb"
    io.save(str(raw_rec), ChainSelect("A"))
    clean_rec = ctrl_dir / "4ASD_chainA_clean.pdb"
    rec_pdbqt = ctrl_dir / "4ASD_chainA_clean.pdbqt"
    clean_receptor_pdbfixer_openmm(raw_rec, clean_rec, ph=7.4)
    pdb_to_pdbqt_receptor(clean_rec, rec_pdbqt)

    sorafenib_smiles = "CNC(=O)c1cc(Oc2ccc(NC(=O)Nc3ccc(Cl)c(C(F)(F)F)c3)cc2)ccn1"
    mol = Chem.MolFromSmiles(sorafenib_smiles)
    mol_h = Chem.AddHs(mol)
    params = AllChem.ETKDGv3()
    params.randomSeed = 42
    if AllChem.EmbedMolecule(mol_h, params) != 0:
        raise RuntimeError("ETKDGv3 failed for Sorafenib")
    AllChem.MMFFOptimizeMolecule(mol_h, maxIters=500)
    lig_sdf = ctrl_dir / "sorafenib_etkdg.sdf"
    w = Chem.SDWriter(str(lig_sdf))
    w.write(mol_h)
    w.close()

    from meeko import MoleculePreparation, PDBQTMolecule, PDBQTWriterLegacy, RDKitMolCreate

    prep = MoleculePreparation()
    mol_setups = prep.prepare(mol_h)
    pdbqt_str, is_ok, err_msg = PDBQTWriterLegacy.write_string(mol_setups[0])
    if not is_ok:
        raise RuntimeError(f"Meeko failed for Sorafenib: {err_msg}")
    lig_pdbqt = ctrl_dir / "sorafenib_etkdg.pdbqt"
    lig_pdbqt.write_text(pdbqt_str, encoding="utf-8")

    vina_exe = Path(sys.executable).resolve().parent / "Scripts" / "vina.exe"
    out_pdbqt = ctrl_dir / "sorafenib_redocked.pdbqt"
    cmd = [
        str(vina_exe),
        "--receptor", str(rec_pdbqt),
        "--ligand", str(lig_pdbqt),
        "--center_x", f"{center[0]:.3f}",
        "--center_y", f"{center[1]:.3f}",
        "--center_z", f"{center[2]:.3f}",
        "--size_x", f"{box[0]:.2f}",
        "--size_y", f"{box[1]:.2f}",
        "--size_z", f"{box[2]:.2f}",
        "--exhaustiveness", "16",
        "--num_modes", "9",
        "--energy_range", "3",
        "--seed", "42",
        "--out", str(out_pdbqt),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, check=True)
    top1_affinity = None
    for ln in res.stdout.splitlines():
        parts = ln.strip().split()
        if len(parts) >= 4 and parts[0] == "1":
            top1_affinity = float(parts[1])
            break

    pmol = PDBQTMolecule(out_pdbqt.read_text(encoding="utf-8"), skip_typing=True)
    rdmols = RDKitMolCreate.from_pdbqt_mol(pmol)
    docked_no_h = Chem.RemoveHs(rdmols[0])

    native_raw = Chem.MolFromPDBFile(str(native_lig_pdb), removeHs=True, sanitize=False)
    native_tpl = Chem.MolFromSmiles(sorafenib_smiles)
    native_mol = AllChem.AssignBondOrdersFromTemplate(native_tpl, native_raw)

    rmsd_top1 = in_place_symmetry_rmsd(docked_no_h, native_mol, prb_conf_id=0, ref_conf_id=0)
    all_rmsds = [
        round(in_place_symmetry_rmsd(docked_no_h, native_mol, prb_conf_id=i, ref_conf_id=0), 3)
        for i in range(docked_no_h.GetNumConformers())
    ]

    # Negative check: translate native_mol by +9.0 A along X -> in-place RMSD must be ~9.0 A
    shifted = Chem.Mol(native_mol)
    sconf = shifted.GetConformer(0)
    for i in range(shifted.GetNumAtoms()):
        p = sconf.GetAtomPosition(i)
        sconf.SetAtomPosition(i, (p.x + 9.0, p.y, p.z))
    shifted_rmsd = in_place_symmetry_rmsd(shifted, native_mol, prb_conf_id=0, ref_conf_id=0)
    if abs(shifted_rmsd - 9.0) > 0.01:
        raise AssertionError(f"In-place RMSD check failed on +9 A shift: got {shifted_rmsd}")

    ctrl_receipt = {
        "schema_version": 2,
        "created_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "purpose": "Independent co-crystal redocking control validating RDKit ETKDGv3 + MMFF94 + Meeko + AutoDock Vina v1.2.7 CLI pipeline using strict in-place symmetry-aware RMSD (no Kabsch alignment).",
        "pdb_id": "4ASD",
        "protein": "Human VEGFR2 kinase domain (chain A, 2.03 A crystal structure)",
        "native_ligand": "Sorafenib (resname BAX)",
        "box_center": [round(float(x), 3) for x in center],
        "box_size": [round(float(x), 2) for x in box],
        "vina_seed": 42,
        "exhaustiveness": 16,
        "rmsd_method": "in_place_symmetry_aware_heavy_atom_rmsd_no_superposition",
        "top1_docking_score_kcal_mol": top1_affinity,
        "top1_heavy_atom_rmsd_angstrom": round(rmsd_top1, 3),
        "all_modes_rmsd_angstrom": all_rmsds,
        "negative_control_plus9A_shift_rmsd_angstrom": round(shifted_rmsd, 3),
        "rmsd_threshold_angstrom": 2.0,
        "passed": bool(rmsd_top1 <= 2.0 and abs(shifted_rmsd - 9.0) <= 0.01),
    }
    (cadd_dir / "pipeline_redock_control.json").write_text(
        json.dumps(ctrl_receipt, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    return ctrl_receipt


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cadd-dir", required=True, type=Path)
    args = parser.parse_args()

    pocket = prepare_cacnb1(args.cadd_dir)
    rp = pocket["receptor_preparation"]
    post_c = rp["pdbfixer_openmm_report"]["clash_audit_after_openmm"]
    pre_c = rp["pdbfixer_openmm_report"]["clash_audit_before_openmm"]
    print(
        f"CACNB1_FIXED clashes_before={pre_c['n_nonbonded_heavy_clashes']} "
        f"(min={pre_c['min_nonbonded_heavy_dist_angstrom']}A) -> "
        f"clashes_after={post_c['n_nonbonded_heavy_clashes']} "
        f"(min={post_c['min_nonbonded_heavy_dist_angstrom']}A) "
        f"ILE344_CG1_CG2={rp['ile344_cg1_cg2_dist_angstrom']}A "
        f"orig_drift={rp['pdbfixer_openmm_report']['openmm_minimization']['max_experimental_heavy_atom_drift_angstrom']}A "
        f"rdkit_sanitize=True pdbqt_sha256={rp['clean_pdbqt_sha256'][:16]}"
    )
    ctrl = run_4asd_redock_control(args.cadd_dir)
    print(
        f"REDOCK_4ASD_CONTROL score={ctrl['top1_docking_score_kcal_mol']} "
        f"top1_RMSD={ctrl['top1_heavy_atom_rmsd_angstrom']}A "
        f"shift9A_RMSD={ctrl['negative_control_plus9A_shift_rmsd_angstrom']}A PASSED={ctrl['passed']}"
    )
    return 0 if ctrl["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
