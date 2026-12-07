#!/usr/bin/env python3
"""End-to-end deterministic 10-drug (15 R/S stereoisomer) CADD pipeline for Sun 2025 Fig 8J
(CACNB1 7VFS label C / auth D, OpenMM-minimized clash-free receptor).
Covers:
  1. PubChem CID & Isomeric SMILES verification (10 drugs)
  2. RDKit ADMET / Lipinski Ro5 / QED / PAINS / Brenk screening (zero drugs silently dropped)
  3. Explicit (R)/(S) enantiomer enumeration for all drugs with unspecified tetrahedral stereo centers
     (amlodipine, gabapentin-enacarbil, ibutilide, nimodipine, verapamil -> 15 stereoisomer states total)
  4. RDKit ETKDGv3(seed=42) + MMFF94/UFF 3D conformer generation (non-zero Z & chirality assertions) + Meeko PDBQT
  5. Deterministic AutoDock Vina v1.2.7 CLI docking (--seed 42, exhaustiveness=16) on all 15 stereoisomers
     + 2-drug independent cross-process determinism replay (diff == 0.0, PDBQT byte-identical)
  6. Strict RDKit sanitize=True receptor check + ProLIF 2.2.3 true chemical hydrogen bonds
     (HBDonor/HBAcceptor with explicit D-H...A geometry: D-A <= 3.5 A, angle >= 130 deg)
     strictly separated from non-H-bond polar contacts (<= 3.5 A), with unified atom-index contract
     consumed directly by PyMOL renderer.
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
import time
from pathlib import Path

_env_root = Path(sys.executable).resolve().parent
_lib_bin = _env_root / "Library" / "bin"
if _lib_bin.exists():
    os.environ["PATH"] = f"{_env_root};{_lib_bin};{_env_root / 'Scripts'};" + os.environ.get("PATH", "")
    if hasattr(os, "add_dll_directory"):
        os.add_dll_directory(str(_lib_bin))

import numpy as np
import pandas as pd
import prolif as plf
import requests
from Bio.PDB import PDBParser
from meeko import MoleculePreparation, PDBQTMolecule, PDBQTWriterLegacy, RDKitMolCreate
from rdkit import Chem
from rdkit.Chem import AllChem, Crippen, Descriptors, EnumerateStereoisomers, FilterCatalog, QED, rdMolDescriptors

DRUGS_SPEC = [
    ("amlodipine", 2162),
    ("dronedarone", 208898),
    ("gabapentin", 3446),
    ("gabapentin-enacarbil", 9883933),
    ("ibutilide", 60753),
    ("mibefradil", 60663),
    ("nimodipine", 4497),
    ("pregabalin", 5486971),
    ("spironolactone", 5833),
    ("verapamil", 2520),
]


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def fetch_pubchem_ligands(cache_json: Path) -> list[dict]:
    if cache_json.exists():
        data = json.loads(cache_json.read_text(encoding="utf-8"))
        if len(data) == len(DRUGS_SPEC) and all(d.get("isomeric_smiles") for d in data):
            return data
    cids = ",".join(str(c) for _, c in DRUGS_SPEC)
    url = "/".join([
        "https://pubchem.ncbi.nlm.nih.gov/rest/pug/compound/cid",
        cids,
        "property",
        "Title,IsomericSMILES,CanonicalSMILES,SMILES,InChIKey,MolecularFormula",
        "JSON",
    ])
    resp = requests.get(url, timeout=45)
    resp.raise_for_status()
    props = {p["CID"]: p for p in resp.json()["PropertyTable"]["Properties"]}
    rows = []
    for name, cid in DRUGS_SPEC:
        p = props[cid]
        iso = p.get("IsomericSMILES") or p.get("SMILES") or p.get("CanonicalSMILES")
        if not iso:
            raise ValueError(f"Missing SMILES from PubChem for {name} (CID {cid})")
        rows.append(
            {
                "drug_name": name,
                "pubchem_cid": cid,
                "pubchem_title": p.get("Title", ""),
                "isomeric_smiles": iso,
                "inchikey": p.get("InChIKey", ""),
                "formula": p.get("MolecularFormula", ""),
            }
        )
    cache_json.write_text(json.dumps(rows, indent=2, ensure_ascii=False), encoding="utf-8")
    return rows


def compute_admet_pains(ligands: list[dict], out_tsv: Path) -> pd.DataFrame:
    pains_params = FilterCatalog.FilterCatalogParams()
    pains_params.AddCatalog(FilterCatalog.FilterCatalogParams.FilterCatalogs.PAINS)
    pains_cat = FilterCatalog.FilterCatalog(pains_params)

    brenk_params = FilterCatalog.FilterCatalogParams()
    brenk_params.AddCatalog(FilterCatalog.FilterCatalogParams.FilterCatalogs.BRENK)
    brenk_cat = FilterCatalog.FilterCatalog(brenk_params)

    rows = []
    for item in ligands:
        mol = Chem.MolFromSmiles(item["isomeric_smiles"])
        if mol is None:
            raise ValueError(f"RDKit failed to parse SMILES for {item['drug_name']}")
        mw = Descriptors.MolWt(mol)
        clogp = Crippen.MolLogP(mol)
        hbd = rdMolDescriptors.CalcNumHBD(mol)
        hba = rdMolDescriptors.CalcNumHBA(mol)
        tpsa = rdMolDescriptors.CalcTPSA(mol)
        rot_bonds = rdMolDescriptors.CalcNumRotatableBonds(mol)
        lip_viol = int(mw > 500) + int(clogp > 5) + int(hbd > 5) + int(hba > 10)
        qed_val = QED.qed(mol)
        pains_matches = [m.GetDescription() for m in pains_cat.GetMatches(mol)]
        brenk_matches = [m.GetDescription() for m in brenk_cat.GetMatches(mol)]
        all_chiral = Chem.FindMolChiralCenters(mol, includeUnassigned=True)
        unassigned = [c for c in all_chiral if c[1] == "?"]
        if len(all_chiral) == 0:
            chiral_status = "achiral"
        elif len(unassigned) == 0:
            chiral_status = "specified_single_stereoisomer"
        else:
            chiral_status = f"unspecified_racemate_enumerated_{2**len(unassigned)}_enantiomers"
        rows.append(
            {
                "drug_name": item["drug_name"],
                "pubchem_cid": item["pubchem_cid"],
                "formula": item["formula"],
                "inchikey": item["inchikey"],
                "isomeric_smiles": item["isomeric_smiles"],
                "chiral_centers_total": len(all_chiral),
                "chiral_centers_unassigned": len(unassigned),
                "source_chirality_status": chiral_status,
                "MW": round(mw, 2),
                "cLogP": round(clogp, 3),
                "HBD": int(hbd),
                "HBA": int(hba),
                "TPSA": round(tpsa, 2),
                "RotBonds": int(rot_bonds),
                "Lipinski_Violations": int(lip_viol),
                "QED": round(qed_val, 3),
                "PAINS_Alert": len(pains_matches) > 0,
                "PAINS_Matches": "; ".join(pains_matches) if pains_matches else "none",
                "Brenk_Alert": len(brenk_matches) > 0,
                "Brenk_Matches": "; ".join(brenk_matches) if brenk_matches else "none",
                "Retained_In_Replication": True,
            }
        )
    df = pd.DataFrame(rows)
    df.to_csv(out_tsv, sep="\t", index=False)
    return df


def expand_stereoisomers(ligands: list[dict]) -> list[dict]:
    """Enumerate explicit (R)/(S) enantiomers for every drug with unspecified tetrahedral chiral centers."""
    expanded = []
    opts = EnumerateStereoisomers.StereoEnumerationOptions(
        tryEmbedding=False, onlyUnassigned=True, unique=True, maxIsomers=8
    )
    for item in ligands:
        mol = Chem.MolFromSmiles(item["isomeric_smiles"])
        all_chiral = Chem.FindMolChiralCenters(mol, includeUnassigned=True)
        unassigned = [c for c in all_chiral if c[1] == "?"]
        if not unassigned:
            status = "achiral" if len(all_chiral) == 0 else "specified"
            cfg_str = ",".join(f"{idx}:{cfg}" for idx, cfg in all_chiral) if all_chiral else "achiral"
            expanded.append(
                {
                    **item,
                    "iso_id": item["drug_name"],
                    "enantiomer_label": status,
                    "source_chirality_status": status,
                    "stereo_smiles": Chem.MolToSmiles(mol, isomericSmiles=True),
                    "stereo_config": cfg_str,
                }
            )
        else:
            isos = list(EnumerateStereoisomers.EnumerateStereoisomers(mol, options=opts))
            # Sort deterministically by CIP label (R before S)
            labeled = []
            for iso in isos:
                Chem.AssignStereochemistry(iso, cleanIt=True, force=True)
                centers = Chem.FindMolChiralCenters(iso, includeUnassigned=False)
                # Extract CIP labels at the previously unassigned center(s)
                unass_idx = {idx for idx, _ in unassigned}
                cip = "".join(cfg for idx, cfg in centers if idx in unass_idx) or "U"
                labeled.append((cip, iso, centers))
            labeled.sort(key=lambda x: x[0])
            for cip, iso, centers in labeled:
                expanded.append(
                    {
                        **item,
                        "iso_id": f"{item['drug_name']}_{cip}",
                        "enantiomer_label": cip,
                        "source_chirality_status": "unspecified_enumerated_RS",
                        "stereo_smiles": Chem.MolToSmiles(iso, isomericSmiles=True),
                        "stereo_config": ",".join(f"{idx}:{cfg}" for idx, cfg in centers),
                    }
                )
    return expanded


def prepare_3d_ligands(stereoisomers: list[dict], lig_dir: Path, log_tsv: Path, seed: int = 42) -> list[dict]:
    lig_dir.mkdir(parents=True, exist_ok=True)
    log_rows = []
    for item in stereoisomers:
        iso_id = item["iso_id"]
        mol_2d = Chem.MolFromSmiles(item["stereo_smiles"])
        if mol_2d is None:
            raise ValueError(f"Invalid SMILES for {iso_id}")
        Chem.AssignStereochemistry(mol_2d, cleanIt=True, force=True)
        chiral_before = dict(Chem.FindMolChiralCenters(mol_2d, includeUnassigned=False))
        mol_h = Chem.AddHs(mol_2d)

        etkdg = AllChem.ETKDGv3()
        etkdg.randomSeed = seed
        etkdg.useRandomCoords = False
        rc = AllChem.EmbedMolecule(mol_h, etkdg)
        if rc != 0:
            etkdg.useRandomCoords = True
            rc = AllChem.EmbedMolecule(mol_h, etkdg)
            if rc != 0:
                raise RuntimeError(f"ETKDGv3 3D embedding failed for {iso_id}")

        ff_used = "MMFF94"
        if AllChem.MMFFHasAllMoleculeParams(mol_h):
            mp = AllChem.MMFFGetMoleculeProperties(mol_h, mmffVariant="MMFF94")
            ff = AllChem.MMFFGetMoleculeForceField(mol_h, mp)
            e_before = float(ff.CalcEnergy())
            ff.Minimize(maxIts=500)
            e_after = float(ff.CalcEnergy())
        else:
            ff_used = "UFF"
            ff = AllChem.UFFGetMoleculeForceField(mol_h)
            e_before = float(ff.CalcEnergy())
            ff.Minimize(maxIts=500)
            e_after = float(ff.CalcEnergy())

        conf = mol_h.GetConformer()
        heavy_coords = np.array(
            [list(conf.GetAtomPosition(i)) for i in range(mol_h.GetNumAtoms()) if mol_h.GetAtomWithIdx(i).GetAtomicNum() > 1],
            dtype=float,
        )
        centered = heavy_coords - heavy_coords.mean(axis=0)
        svals = np.linalg.svd(centered, compute_uv=False)
        min_svd = float(svals[-1])
        z_span = float(heavy_coords[:, 2].max() - heavy_coords[:, 2].min())
        if z_span < 0.1 or min_svd < 0.1:
            raise AssertionError(f"3D non-planarity assertion failed for {iso_id}: z_span={z_span}, min_svd={min_svd}")

        mol_check = Chem.RemoveHs(mol_h)
        Chem.AssignStereochemistryFrom3D(mol_check)
        chiral_after = dict(Chem.FindMolChiralCenters(mol_check, includeUnassigned=False))
        chiral_preserved = all(chiral_after.get(idx) == cfg for idx, cfg in chiral_before.items())
        if not chiral_preserved:
            raise AssertionError(
                f"Chirality preservation failed for {iso_id}: before={chiral_before}, after={chiral_after}"
            )

        sdf_path = lig_dir / f"{iso_id}_3d.sdf"
        writer = Chem.SDWriter(str(sdf_path))
        mol_h.SetProp("_Name", iso_id)
        writer.write(mol_h)
        writer.close()

        prep = MoleculePreparation()
        setups = prep.prepare(mol_h)
        pdbqt_str, is_ok, err_msg = PDBQTWriterLegacy.write_string(setups[0])
        if not is_ok:
            raise RuntimeError(f"Meeko PDBQT conversion failed for {iso_id}: {err_msg}")
        pdbqt_path = lig_dir / f"{iso_id}.pdbqt"
        pdbqt_path.write_text(pdbqt_str, encoding="utf-8")

        n_tors = sum(1 for ln in pdbqt_str.splitlines() if ln.startswith("BRANCH"))
        log_rows.append(
            {
                "drug_name": item["drug_name"],
                "iso_id": iso_id,
                "enantiomer_label": item["enantiomer_label"],
                "source_chirality_status": item["source_chirality_status"],
                "stereo_config": item["stereo_config"],
                "pubchem_cid": item["pubchem_cid"],
                "etkdg_seed": seed,
                "force_field": ff_used,
                "energy_before_kcal_mol": round(e_before, 3),
                "energy_after_kcal_mol": round(e_after, 3),
                "n_atoms_with_h": mol_h.GetNumAtoms(),
                "z_span_angstrom": round(z_span, 3),
                "min_pca_singular_value": round(min_svd, 3),
                "nonzero_3d_passed": True,
                "assigned_chiral_centers": len(chiral_before),
                "chirality_preserved": chiral_preserved,
                "meeko_rotatable_branches": n_tors,
                "sdf_relpath": f"01_analysis/cadd/ligands/{sdf_path.name}",
                "pdbqt_relpath": f"01_analysis/cadd/ligands/{pdbqt_path.name}",
            }
        )
    pd.DataFrame(log_rows).to_csv(log_tsv, sep="\t", index=False)
    return log_rows


def parse_vina_stdout(stdout_text: str) -> list[dict]:
    modes = []
    for ln in stdout_text.splitlines():
        parts = ln.strip().split()
        if len(parts) == 4 and parts[0].isdigit():
            try:
                modes.append(
                    {
                        "mode": int(parts[0]),
                        "affinity_kcal_mol": float(parts[1]),
                        "rmsd_lb": float(parts[2]),
                        "rmsd_ub": float(parts[3]),
                    }
                )
            except ValueError:
                continue
    return modes


def run_vina_cli(
    vina_exe: Path,
    receptor_pdbqt: Path,
    ligand_pdbqt: Path,
    pocket_box: dict,
    out_pdbqt: Path,
    seed: int = 42,
    exhaustiveness: int = 16,
    num_modes: int = 9,
    energy_range: int = 3,
) -> tuple[list[dict], float]:
    if seed is None or int(seed) < 1:
        raise ValueError(f"Vina seed must be a positive integer >= 1; got {seed!r}")
    cmd = [
        str(vina_exe),
        "--receptor", str(receptor_pdbqt),
        "--ligand", str(ligand_pdbqt),
        "--center_x", str(pocket_box["center_x"]),
        "--center_y", str(pocket_box["center_y"]),
        "--center_z", str(pocket_box["center_z"]),
        "--size_x", str(pocket_box["size_x"]),
        "--size_y", str(pocket_box["size_y"]),
        "--size_z", str(pocket_box["size_z"]),
        "--exhaustiveness", str(exhaustiveness),
        "--num_modes", str(num_modes),
        "--energy_range", str(energy_range),
        "--seed", str(seed),
        "--out", str(out_pdbqt),
    ]
    t0 = time.perf_counter()
    res = subprocess.run(cmd, capture_output=True, text=True, check=True)
    elapsed = time.perf_counter() - t0
    modes = parse_vina_stdout(res.stdout)
    if not modes:
        raise RuntimeError(f"Vina produced no modes for {ligand_pdbqt.name}:\n{res.stdout}\n{res.stderr}")
    return modes, elapsed


def analyze_top1_complex_strict(
    iso_id: str,
    receptor_pdb: Path,
    rd_prot: Chem.Mol,
    prot_mol: plf.Molecule,
    docked_pdbqt: Path,
    complex_pdb: Path,
    lig_top1_sdf: Path,
    lig_top1_pdb: Path,
) -> dict:
    """Build Top-1 complex PDB and extract:
      - true_hbonds: ONLY ProLIF 2.2.3 HBDonor/HBAcceptor (D-A <= 3.5 A, explicit D-H...A angle >= 130 deg)
        with exact unified protein atom name + ligand atom index/name/coords
      - polar_contacts: non-H-bond polar heavy-atom proximities <= 3.5 A (explicitly NOT labeled as H-bonds!)
      - hydrophobic_contacts, salt_bridges, pi_stacking: ProLIF 2.2.3 verified
    """
    pmol = PDBQTMolecule(docked_pdbqt.read_text(encoding="utf-8"), skip_typing=True)
    rdmols = RDKitMolCreate.from_pdbqt_mol(pmol)
    lig_all = rdmols[0]
    lig_top1 = Chem.Mol(lig_all)
    while lig_top1.GetNumConformers() > 1:
        lig_top1.RemoveConformer(lig_top1.GetNumConformers() - 1)
    lig_top1 = Chem.AddHs(lig_top1, addCoords=True)
    lig_top1.SetProp("_Name", iso_id)

    w = Chem.SDWriter(str(lig_top1_sdf))
    w.write(lig_top1)
    w.close()

    # Standardize ligand PDB lines with deterministic 1-based atom serials & unique atom names
    pdb_block = Chem.MolToPDBBlock(lig_top1)
    lig_lines = []
    lig_atom_names: dict[int, str] = {}
    atom_idx_counter = 0
    for ln in pdb_block.splitlines():
        if ln.startswith(("ATOM", "HETATM")):
            aname = ln[12:16].strip()
            lig_atom_names[atom_idx_counter] = aname
            ln_fixed = "HETATM" + ln[6:17] + "LIG L   1" + ln[26:]
            lig_lines.append(ln_fixed)
            atom_idx_counter += 1
    lig_top1_pdb.write_text("\n".join(lig_lines) + "\nEND\n", encoding="utf-8")

    rec_lines = [
        ln for ln in receptor_pdb.read_text(encoding="utf-8").splitlines()
        if not ln.startswith("END")
    ]
    complex_pdb.write_text("\n".join(rec_lines + ["TER"] + lig_lines + ["END"]) + "\n", encoding="utf-8")

    # 1. ProLIF 2.2.3 strictly parameterized true chemical H-bonds & non-covalent interactions
    lig_mol = plf.Molecule.from_rdkit(lig_top1)
    fp = plf.Fingerprint(
        ["HBDonor", "HBAcceptor", "Hydrophobic", "PiStacking", "Cationic", "Anionic", "PiCation", "CationPi"],
        parameters={
            "HBDonor": {"distance": 3.5, "DHA_angle": (130, 180)},
            "HBAcceptor": {"distance": 3.5, "DHA_angle": (130, 180)},
        },
    )
    fp.run_from_iterable([lig_mol], prot_mol, n_jobs=1, progress=False)
    ifp = fp.ifp[0]

    lig_conf = lig_top1.GetConformer()
    prot_conf = rd_prot.GetConformer()

    true_hbonds: list[dict] = []
    hb_atom_pair_set: set[tuple[str, str, int]] = set()
    prolif_hydrophobic: list[dict] = []
    prolif_salt: list[dict] = []
    prolif_pi: list[dict] = []

    for (_, p_res), itypes in ifp.items():
        res_clean = f"{p_res.name}{p_res.number}"
        for itype, meta_list in itypes.items():
            for m in meta_list:
                dist = round(float(m.get("distance", np.nan)), 2) if "distance" in m else None
                if itype in ("HBDonor", "HBAcceptor"):
                    # In ProLIF, indices['protein'] / indices['ligand'] are tuples of heavy/H atom indices
                    # Identify the heavy donor/acceptor atoms (first atom in each tuple is the heavy atom)
                    p_parent_idx = m["parent_indices"]["protein"][0]
                    l_parent_idx = m["parent_indices"]["ligand"][0]
                    p_atom = rd_prot.GetAtomWithIdx(p_parent_idx)
                    p_info = p_atom.GetPDBResidueInfo()
                    p_aname = p_info.GetName().strip() if p_info else p_atom.GetSymbol()
                    l_aname = lig_atom_names.get(l_parent_idx, f"{lig_top1.GetAtomWithIdx(l_parent_idx).GetSymbol()}{l_parent_idx}")
                    p_pos = prot_conf.GetAtomPosition(p_parent_idx)
                    l_pos = lig_conf.GetAtomPosition(l_parent_idx)
                    exact_da_dist = round(
                        float(np.linalg.norm([p_pos.x - l_pos.x, p_pos.y - l_pos.y, p_pos.z - l_pos.z])), 2
                    )
                    dha_angle = round(float(m.get("DHA_angle", np.nan)), 1) if "DHA_angle" in m else None
                    # Strictly enforce D-A <= 3.50 A
                    if exact_da_dist <= 3.50:
                        true_hbonds.append(
                            {
                                "residue": res_clean,
                                "resname": p_res.name,
                                "resnum": int(p_res.number),
                                "chain": str(p_res.chain),
                                "interaction_type": itype,
                                "protein_atom_name": p_aname,
                                "protein_atom_index": int(p_parent_idx),
                                "ligand_atom_name": l_aname,
                                "ligand_atom_index": int(l_parent_idx),
                                "ligand_atom_coord": [round(l_pos.x, 3), round(l_pos.y, 3), round(l_pos.z, 3)],
                                "distance_angstrom": exact_da_dist,
                                "dha_angle_deg": dha_angle,
                            }
                        )
                        hb_atom_pair_set.add((res_clean, p_aname, int(l_parent_idx)))
                elif itype == "Hydrophobic":
                    prolif_hydrophobic.append({"residue": res_clean, "resnum": int(p_res.number), "distance_angstrom": dist})
                elif itype in ("Cationic", "Anionic"):
                    prolif_salt.append({"residue": res_clean, "type": itype, "distance_angstrom": dist})
                elif itype in ("PiStacking", "PiCation", "CationPi"):
                    prolif_pi.append({"residue": res_clean, "type": itype, "distance_angstrom": dist})

    # Deduplicate true H-bonds by (residue, protein_atom_name, ligand_atom_index) keeping shortest
    dedup_hb: dict[tuple, dict] = {}
    for hb in sorted(true_hbonds, key=lambda x: x["distance_angstrom"]):
        k = (hb["residue"], hb["protein_atom_name"], hb["ligand_atom_index"])
        if k not in dedup_hb:
            dedup_hb[k] = hb
    true_hbonds_final = sorted(dedup_hb.values(), key=lambda x: x["distance_angstrom"])

    # Deduplicate hydrophobic per residue keeping shortest
    best_hydro: dict[str, dict] = {}
    for h in sorted(prolif_hydrophobic, key=lambda x: x["distance_angstrom"] if x["distance_angstrom"] is not None else 99.0):
        if h["residue"] not in best_hydro:
            best_hydro[h["residue"]] = h
    hydro_final = list(best_hydro.values())

    # 2. Separate non-H-bond polar contacts (polar heavy atom N/O/S/F D-A <= 3.5 A NOT in true_hbonds)
    bp = PDBParser(QUIET=True)
    rec_struct = bp.get_structure("rec", str(receptor_pdb))
    lig_polar = []
    for atom in lig_top1.GetAtoms():
        if atom.GetAtomicNum() in (7, 8, 9, 16):
            pos = lig_conf.GetAtomPosition(atom.GetIdx())
            lig_polar.append(
                {
                    "idx": atom.GetIdx(),
                    "name": lig_atom_names.get(atom.GetIdx(), atom.GetSymbol()),
                    "coord": np.array([pos.x, pos.y, pos.z], dtype=float),
                }
            )

    polar_contacts: dict[tuple, dict] = {}
    for res in rec_struct[0].get_residues():
        if res.id[0] != " ":
            continue
        res_clean = f"{res.resname}{res.id[1]}"
        for ratom in res.get_atoms():
            el = (ratom.element or "").strip().upper()
            if el not in ("N", "O", "S"):
                continue
            for la in lig_polar:
                d = float(np.linalg.norm(ratom.coord - la["coord"]))
                if d <= 3.50:
                    if (res_clean, ratom.name.strip(), la["idx"]) not in hb_atom_pair_set:
                        k = (res_clean, ratom.name.strip(), la["idx"])
                        polar_contacts[k] = {
                            "residue": res_clean,
                            "protein_atom_name": ratom.name.strip(),
                            "ligand_atom_name": la["name"],
                            "ligand_atom_index": int(la["idx"]),
                            "distance_angstrom": round(d, 2),
                        }
    polar_final = sorted(polar_contacts.values(), key=lambda x: x["distance_angstrom"])

    return {
        "iso_id": iso_id,
        "complex_pdb_relpath": f"01_analysis/cadd/complexes/{complex_pdb.name}",
        "hbond_definition": "ProLIF 2.2.3 HBDonor/HBAcceptor (D-A <= 3.50 A, explicit D-H...A angle >= 130 deg)",
        "n_true_hbonds": len(true_hbonds_final),
        "true_hbonds": true_hbonds_final,
        "true_hbond_residues": sorted({h["residue"] for h in true_hbonds_final}),
        "n_polar_contacts": len(polar_final),
        "polar_contacts": polar_final,
        "polar_contact_residues": sorted({p["residue"] for p in polar_final}),
        "n_hydrophobic_residues": len(hydro_final),
        "hydrophobic_contacts": hydro_final,
        "salt_bridges": prolif_salt,
        "pi_interactions": prolif_pi,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cadd-dir", required=True, type=Path)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--exhaustiveness", type=int, default=16)
    parser.add_argument("--num-modes", type=int, default=9)
    parser.add_argument("--energy-range", type=int, default=3)
    args = parser.parse_args()

    cadd_dir = args.cadd_dir.resolve()
    pocket_data = json.loads((cadd_dir / "pocket_definition.json").read_text(encoding="utf-8"))
    pocket_box = pocket_data["pocket_definition"]

    receptor_pdb = cadd_dir / "receptor_cacnb1_7vfs_chainC.pdb"
    receptor_pdbqt = cadd_dir / "receptor_cacnb1_7vfs_chainC.pdbqt"
    rec_pdb_sha = sha256_file(receptor_pdb)
    rec_pdbqt_sha = sha256_file(receptor_pdbqt)

    # STRICT RDKit sanitize=True receptor gate (zero fallback!)
    rd_prot = Chem.MolFromPDBFile(str(receptor_pdb), removeHs=False, sanitize=True)
    if rd_prot is None:
        raise RuntimeError(f"STRICT RDKit sanitize=True failed on receptor PDB: {receptor_pdb}")
    prot_mol = plf.Molecule.from_rdkit(rd_prot)
    print(f"[0/6] Receptor strict RDKit sanitize=True PASSED ({rd_prot.GetNumAtoms()} atoms, pdbqt_sha256={rec_pdbqt_sha[:16]}).")

    vina_exe = Path(sys.executable).resolve().parent / "Scripts" / "vina.exe"
    if not vina_exe.exists():
        raise FileNotFoundError(f"AutoDock Vina binary not found: {vina_exe}")

    ligands = fetch_pubchem_ligands(cadd_dir / "ligands_pubchem.json")
    admet_df = compute_admet_pains(ligands, cadd_dir / "admet_pains_10drugs.tsv")
    print(f"[1/6] Verified 10 ligands & ADMET/PAINS (PAINS={int(admet_df['PAINS_Alert'].sum())}/10, Brenk={int(admet_df['Brenk_Alert'].sum())}/10).")

    stereoisomers = expand_stereoisomers(ligands)
    print(f"[2/6] Stereoisomer enumeration complete: 10 drugs -> {len(stereoisomers)} stereoisomer states (5 racemates expanded to R & S).")

    lig_dir = cadd_dir / "ligands"
    prepare_3d_ligands(stereoisomers, lig_dir, cadd_dir / "ligand_prep_log.tsv", seed=args.seed)
    print(f"[3/6] 3D conformer + Meeko PDBQT complete for {len(stereoisomers)}/{len(stereoisomers)} stereoisomers.")

    dock_dir = cadd_dir / "docking_out"
    comp_dir = cadd_dir / "complexes"
    dock_dir.mkdir(parents=True, exist_ok=True)
    comp_dir.mkdir(parents=True, exist_ok=True)

    enantiomer_rows = []
    all_interactions_by_iso = {}

    for item in stereoisomers:
        iso_id = item["iso_id"]
        lig_pdbqt = lig_dir / f"{iso_id}.pdbqt"
        out_pdbqt = dock_dir / f"{iso_id}_docked.pdbqt"
        modes, elapsed = run_vina_cli(
            vina_exe,
            receptor_pdbqt,
            lig_pdbqt,
            pocket_box,
            out_pdbqt,
            seed=args.seed,
            exhaustiveness=args.exhaustiveness,
            num_modes=args.num_modes,
            energy_range=args.energy_range,
        )
        best = modes[0]
        inter = analyze_top1_complex_strict(
            iso_id,
            receptor_pdb,
            rd_prot,
            prot_mol,
            out_pdbqt,
            comp_dir / f"{iso_id}_top1_complex.pdb",
            comp_dir / f"{iso_id}_top1_ligand.sdf",
            comp_dir / f"{iso_id}_top1_ligand.pdb",
        )
        all_interactions_by_iso[iso_id] = inter

        hb_pairs_str = "; ".join(
            f"{h['residue']}:{h['protein_atom_name']}-{h['ligand_atom_name']}({h['distance_angstrom']}A,{h['dha_angle_deg']}deg)"
            for h in inter["true_hbonds"]
        ) or "none"
        hb_res_str = "; ".join(inter["true_hbond_residues"]) or "none"
        polar_str = "; ".join(
            f"{p['residue']}:{p['protein_atom_name']}({p['distance_angstrom']}A)"
            for p in inter["polar_contacts"][:8]
        ) or "none"
        hydro_str = "; ".join(
            f"{h['residue']}({h['distance_angstrom']}A)" for h in inter["hydrophobic_contacts"]
        ) or "none"

        enantiomer_rows.append(
            {
                "drug_name": item["drug_name"],
                "iso_id": iso_id,
                "enantiomer_label": item["enantiomer_label"],
                "source_chirality_status": item["source_chirality_status"],
                "stereo_config": item["stereo_config"],
                "pubchem_cid": item["pubchem_cid"],
                "receptor_id": "7VFS_chainC_authD_CACNB1",
                "receptor_pdb_sha256": rec_pdb_sha,
                "receptor_pdbqt_sha256": rec_pdbqt_sha,
                "vina_seed": args.seed,
                "exhaustiveness": args.exhaustiveness,
                "best_affinity_kcal_mol": best["affinity_kcal_mol"],
                "mode_count": len(modes),
                "elapsed_sec": round(elapsed, 2),
                "n_hbonds": inter["n_true_hbonds"],
                "hbond_residues": hb_res_str,
                "hbond_atom_pairs": hb_pairs_str,
                "n_polar_contacts": inter["n_polar_contacts"],
                "polar_contacts": polar_str,
                "n_hydrophobic": inter["n_hydrophobic_residues"],
                "hydrophobic_residues": hydro_str,
                "complex_pdb_relpath": inter["complex_pdb_relpath"],
                "scoring_disclaimer": "In silico AutoDock Vina docking score (kcal/mol); NOT experimental DeltaG/Ki/IC50.",
            }
        )
        print(
            f"  DOCKED {iso_id:24s} score={best['affinity_kcal_mol']:6.2f} kcal/mol "
            f"true_HB={inter['n_true_hbonds']} polar={inter['n_polar_contacts']} "
            f"hydro={inter['n_hydrophobic_residues']} ({elapsed:.1f}s)",
            flush=True,
        )

    enant_df = pd.DataFrame(enantiomer_rows)
    enant_df.to_csv(cadd_dir / "docking_scores_enantiomers.tsv", sep="\t", index=False)

    # Summarize 10 drugs selecting best-scoring enantiomer per drug & recording both R and S scores explicitly
    summary_rows = []
    interactions_10_summary = {}
    interaction_tsv_rows = []
    for drug_name, cid in DRUGS_SPEC:
        sub = enant_df[enant_df["drug_name"] == drug_name].sort_values(
            ["best_affinity_kcal_mol", "n_hbonds", "iso_id"], ascending=[True, False, True]
        )
        best_row = sub.iloc[0]
        r_sub = sub[sub["enantiomer_label"] == "R"]
        s_sub = sub[sub["enantiomer_label"] == "S"]
        r_score = float(r_sub.iloc[0]["best_affinity_kcal_mol"]) if len(r_sub) else np.nan
        s_score = float(s_sub.iloc[0]["best_affinity_kcal_mol"]) if len(s_sub) else np.nan

        best_iso = str(best_row["iso_id"])
        # Copy best-enantiomer complex to canonical <drug>_top1_complex.pdb if different name
        best_cplx = comp_dir / f"{best_iso}_top1_complex.pdb"
        canon_cplx = comp_dir / f"{drug_name}_top1_complex.pdb"
        if best_cplx != canon_cplx:
            canon_cplx.write_bytes(best_cplx.read_bytes())

        best_inter = dict(all_interactions_by_iso[best_iso])
        best_inter["drug_name"] = drug_name
        best_inter["selected_enantiomer"] = str(best_row["enantiomer_label"])
        best_inter["canonical_complex_pdb_relpath"] = f"01_analysis/cadd/complexes/{canon_cplx.name}"
        best_inter["receptor_pdb_sha256"] = rec_pdb_sha
        best_inter["receptor_pdbqt_sha256"] = rec_pdbqt_sha
        interactions_10_summary[drug_name] = best_inter

        summary_rows.append(
            {
                "drug_name": drug_name,
                "pubchem_cid": cid,
                "source_chirality_status": best_row["source_chirality_status"],
                "enantiomer_R_kcal_mol": r_score,
                "enantiomer_S_kcal_mol": s_score,
                "best_enantiomer": best_row["enantiomer_label"],
                "best_iso_id": best_iso,
                "best_affinity_kcal_mol": best_row["best_affinity_kcal_mol"],
                "mode_count": int(best_row["mode_count"]),
                "vina_seed": args.seed,
                "exhaustiveness": args.exhaustiveness,
                "receptor_pdbqt_sha256": rec_pdbqt_sha,
                "n_hbonds": int(best_row["n_hbonds"]),
                "hbond_residues": best_row["hbond_residues"],
                "hbond_atom_pairs": best_row["hbond_atom_pairs"],
                "n_polar_contacts": int(best_row["n_polar_contacts"]),
                "polar_contacts": best_row["polar_contacts"],
                "n_hydrophobic": int(best_row["n_hydrophobic"]),
                "hydrophobic_residues": best_row["hydrophobic_residues"],
                "complex_pdb_relpath": f"01_analysis/cadd/complexes/{canon_cplx.name}",
                "scoring_disclaimer": "In silico AutoDock Vina docking score (kcal/mol); NOT experimental DeltaG/Ki/IC50.",
            }
        )
        interaction_tsv_rows.append(
            {
                "drug_name": drug_name,
                "best_enantiomer": best_row["enantiomer_label"],
                "best_affinity_kcal_mol": best_row["best_affinity_kcal_mol"],
                "n_hbonds": int(best_row["n_hbonds"]),
                "hbond_residues": best_row["hbond_residues"],
                "hbond_atom_pairs": best_row["hbond_atom_pairs"],
                "n_polar_contacts": int(best_row["n_polar_contacts"]),
                "polar_contacts": best_row["polar_contacts"],
                "n_hydrophobic": int(best_row["n_hydrophobic"]),
                "hydrophobic_residues": best_row["hydrophobic_residues"],
                "salt_bridges": "; ".join(f"{x['residue']}({x['distance_angstrom']}A)" for x in best_inter["salt_bridges"]) or "none",
                "pi_interactions": "; ".join(f"{x['residue']}({x['distance_angstrom']}A)" for x in best_inter["pi_interactions"]) or "none",
            }
        )

    scores_df = pd.DataFrame(summary_rows).sort_values("best_affinity_kcal_mol", ascending=True)
    scores_df.to_csv(cadd_dir / "docking_scores_10drugs.tsv", sep="\t", index=False)
    pd.DataFrame(interaction_tsv_rows).to_csv(cadd_dir / "interactions_10drugs.tsv", sep="\t", index=False)
    (cadd_dir / "interactions_10drugs.json").write_text(
        json.dumps(
            {
                "schema_version": 2,
                "receptor_pdb_sha256": rec_pdb_sha,
                "receptor_pdbqt_sha256": rec_pdbqt_sha,
                "hbond_definition": "ProLIF 2.2.3 HBDonor/HBAcceptor (D-A <= 3.50 A, explicit D-H...A angle >= 130 deg)",
                "polar_contact_definition": "Non-H-bond heavy polar atom (N/O/S/F) proximity <= 3.50 A (excluded from H-bond counts)",
                "by_drug_best_enantiomer": interactions_10_summary,
                "by_stereoisomer": all_interactions_by_iso,
            },
            indent=2,
            ensure_ascii=False,
        ),
        encoding="utf-8",
    )

    # 5. Cross-process independent determinism replay on 2 representative drugs (best enantiomer of amlodipine & verapamil)
    replay_dir = dock_dir / "determinism_replay"
    replay_dir.mkdir(parents=True, exist_ok=True)
    replay_results = []
    for rdrug in ("amlodipine", "verapamil"):
        rrow = scores_df[scores_df["drug_name"] == rdrug].iloc[0]
        iso_id = str(rrow["best_iso_id"])
        lig_pdbqt = lig_dir / f"{iso_id}.pdbqt"
        orig_pdbqt = dock_dir / f"{iso_id}_docked.pdbqt"
        rep_pdbqt = replay_dir / f"{iso_id}_replay.pdbqt"
        modes2, elapsed2 = run_vina_cli(
            vina_exe,
            receptor_pdbqt,
            lig_pdbqt,
            pocket_box,
            rep_pdbqt,
            seed=args.seed,
            exhaustiveness=args.exhaustiveness,
            num_modes=args.num_modes,
            energy_range=args.energy_range,
        )
        score1 = float(rrow["best_affinity_kcal_mol"])
        score2 = float(modes2[0]["affinity_kcal_mol"])
        diff = abs(score1 - score2)
        byte_equal = orig_pdbqt.read_bytes() == rep_pdbqt.read_bytes()
        replay_results.append(
            {
                "drug_name": rdrug,
                "iso_id": iso_id,
                "receptor_pdbqt_sha256": rec_pdbqt_sha,
                "vina_seed": args.seed,
                "exhaustiveness": args.exhaustiveness,
                "run1_affinity_kcal_mol": score1,
                "run2_affinity_kcal_mol": score2,
                "affinity_abs_diff": diff,
                "pdbqt_byte_identical": byte_equal,
                "elapsed_sec": round(elapsed2, 2),
                "passed": bool(diff == 0.0 and byte_equal),
            }
        )
        print(
            f"  REPLAY {iso_id:24s} run1={score1:.3f} run2={score2:.3f} diff={diff:.6f} byte_identical={byte_equal}",
            flush=True,
        )

    replay_receipt = {
        "schema_version": 2,
        "verified_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "receptor_pdbqt_sha256": rec_pdbqt_sha,
        "vina_seed": args.seed,
        "exhaustiveness": args.exhaustiveness,
        "all_passed": all(r["passed"] for r in replay_results),
        "replays": replay_results,
    }
    (cadd_dir / "determinism_replay_receipt.json").write_text(
        json.dumps(replay_receipt, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    print(f"[6/6] Cross-process determinism replay all_passed={replay_receipt['all_passed']}")
    return 0 if replay_receipt["all_passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
