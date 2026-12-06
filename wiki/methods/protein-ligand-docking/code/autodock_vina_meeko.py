"""Deterministic AutoDock Vina docking with RDKit 3D ligand preparation and Meeko.

The module is path-agnostic. External executables are resolved relative to the
running Python environment first, then through PATH; no machine-specific absolute
path is written into code, output tables, or ``params_used.json``.
"""

from __future__ import annotations

import json
import math
import os
import re
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable


def _enable_windows_conda_dlls() -> None:
    """Make conda DLLs resolvable when this module runs in a Windows conda env."""
    if os.name != "nt":
        return
    dll_dir = Path(sys.executable).resolve().parent / "Library" / "bin"
    if dll_dir.is_dir():
        os.add_dll_directory(str(dll_dir))
        os.environ["PATH"] = str(dll_dir) + os.pathsep + os.environ.get("PATH", "")


_enable_windows_conda_dlls()

import numpy as np
import pandas as pd
import rdkit
import meeko
from rdkit import Chem
from rdkit.Chem import AllChem


REQUIRED_LIGAND_COLUMNS = ("drug_name", "isomeric_smiles")
BOX_KEYS = ("center_x", "center_y", "center_z", "size_x", "size_y", "size_z")
DOCKING_COLUMNS = (
    "receptor_id",
    "drug_name",
    "vina_seed",
    "exhaustiveness",
    "best_affinity_kcal_mol",
    "mode_count",
    "redock_rmsd_angstrom",
    "n_hbonds",
    "hbond_residues",
    "hbond_atom_pairs",
    "n_polar_contacts",
    "polar_contacts",
    "hydrophobic_residues",
    "complex_pdb_path",
)
HYDROPHOBIC_RESIDUES = {"ALA", "VAL", "LEU", "ILE", "PHE", "TRP", "MET", "PRO", "TYR"}


@dataclass(frozen=True)
class PdbqtAtom:
    serial: int
    name: str
    resname: str
    chain: str
    resseq: str
    x: float
    y: float
    z: float
    element: str

    @property
    def residue_label(self) -> str:
        chain = self.chain or "-"
        return f"{chain}:{self.resname}{self.resseq}"


def _write_json(payload: dict[str, Any], path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
    )


def _augmented_env() -> dict[str, str]:
    env = os.environ.copy()
    python_home = Path(sys.executable).resolve().parent
    candidates = [python_home / "Scripts", python_home / "Library" / "bin", python_home / "bin"]
    existing = [str(path) for path in candidates if path.is_dir()]
    if existing:
        env["PATH"] = os.pathsep.join(existing + [env.get("PATH", "")])
    return env


def _resolve_executable(stem: str) -> Path | None:
    python_home = Path(sys.executable).resolve().parent
    names = [f"{stem}.exe", stem] if os.name == "nt" else [stem, f"{stem}.exe"]
    bases = [python_home / "Scripts", python_home / "bin", python_home / "Library" / "bin", python_home]
    for base in bases:
        for name in names:
            candidate = base / name
            if candidate.is_file():
                return candidate
    found = shutil.which(stem)
    return Path(found) if found else None


def resolve_vina_executable() -> Path:
    """Resolve ``vina`` relative to ``sys.executable`` first, then PATH."""
    resolved = _resolve_executable("vina")
    if resolved is None:
        raise FileNotFoundError("AutoDock Vina executable was not found relative to sys.executable or on PATH")
    return resolved


def _resolve_meeko_prepare_ligand() -> Path:
    resolved = _resolve_executable("mk_prepare_ligand")
    if resolved is None:
        raise FileNotFoundError("Meeko mk_prepare_ligand executable was not found relative to sys.executable or on PATH")
    return resolved


def _load_ligand_table(ligands_csv_or_df: pd.DataFrame | str | Path) -> tuple[pd.DataFrame, Path | None]:
    base_dir: Path | None = None
    if isinstance(ligands_csv_or_df, (str, Path)):
        table_path = Path(ligands_csv_or_df)
        if not table_path.is_file():
            raise FileNotFoundError(f"ligand table not found: {table_path.name}")
        base_dir = table_path.resolve().parent
        sep = "\t" if table_path.suffix.lower() in {".tsv", ".tab"} else ","
        df = pd.read_csv(table_path, sep=sep)
    elif isinstance(ligands_csv_or_df, pd.DataFrame):
        df = ligands_csv_or_df.copy()
    else:
        raise TypeError("ligands_csv_or_df must be a pandas DataFrame or a CSV/TSV path")

    if df.empty:
        raise ValueError("ligand table is empty; at least one ligand is required")
    missing = [col for col in REQUIRED_LIGAND_COLUMNS if col not in df.columns]
    if missing:
        raise ValueError(f"ligand table is missing required columns: {', '.join(missing)}")
    if df["drug_name"].isna().any() or (df["drug_name"].astype(str).str.strip() == "").any():
        raise ValueError("drug_name contains empty values")
    if df["drug_name"].astype(str).duplicated().any():
        raise ValueError("drug_name values must be unique")
    sanitized_names = df["drug_name"].astype(str).map(_safe_identifier)
    if sanitized_names.duplicated().any():
        raise ValueError("drug_name values must remain unique after filesystem-safe sanitization")
    if df["isomeric_smiles"].isna().any() or (df["isomeric_smiles"].astype(str).str.strip() == "").any():
        raise ValueError("isomeric_smiles contains empty values")

    for _, row in df.iterrows():
        name = str(row["drug_name"])
        smiles = str(row["isomeric_smiles"])
        if Chem.MolFromSmiles(smiles) is None:
            raise ValueError(f"invalid or malformed SMILES for ligand '{name}': {smiles!r}")
    return df, base_dir


def _validate_pocket_box(pocket_box: dict[str, Any]) -> dict[str, float]:
    if not isinstance(pocket_box, dict):
        raise TypeError("pocket_box must be a dict with center_x/y/z and size_x/y/z")
    missing = [key for key in BOX_KEYS if key not in pocket_box]
    if missing:
        raise ValueError(f"pocket_box is missing required keys: {', '.join(missing)}")
    out: dict[str, float] = {}
    for key in BOX_KEYS:
        try:
            value = float(pocket_box[key])
        except (TypeError, ValueError) as exc:
            raise ValueError(f"pocket_box[{key}] must be numeric") from exc
        if not math.isfinite(value):
            raise ValueError(f"pocket_box[{key}] must be finite")
        out[key] = value
    for key in ("size_x", "size_y", "size_z"):
        if out[key] <= 0:
            raise ValueError(f"pocket_box[{key}] must be positive; got {out[key]}")
    return out


def _validate_runtime_args(seed: int, exhaustiveness: int, num_modes: int, energy_range: float) -> None:
    if seed is None:
        raise ValueError("seed must be an explicit integer >= 1; seed=None is not allowed")
    if isinstance(seed, bool) or not isinstance(seed, int):
        raise TypeError("seed must be an integer")
    if seed <= 0:
        raise ValueError("seed must be a positive integer >= 1; Vina treats seed=0 as a non-deterministic clock seed")
    for name, value in {"exhaustiveness": exhaustiveness, "num_modes": num_modes}.items():
        if isinstance(value, bool) or not isinstance(value, int):
            raise TypeError(f"{name} must be an integer")
        if value <= 0:
            raise ValueError(f"{name} must be positive")
    if not math.isfinite(float(energy_range)) or float(energy_range) <= 0:
        raise ValueError("energy_range must be a positive finite number")


def _safe_identifier(text: str) -> str:
    cleaned = re.sub(r"[^A-Za-z0-9_.-]+", "_", text.strip())
    return cleaned.strip("_") or "ligand"


def _resolve_input_file(value: Any, base_dir: Path | None, label: str) -> Path:
    path = Path(str(value))
    candidates = [path] if path.is_absolute() else [Path.cwd() / path]
    if base_dir is not None and not path.is_absolute():
        candidates.append(base_dir / path)
    for candidate in candidates:
        if candidate.is_file():
            return candidate
    raise FileNotFoundError(f"{label} file not found for pre-built ligand coordinates: {path.name}")


def _mol_from_prebuilt_sdf(path: Path, ligand_name: str) -> Chem.Mol:
    supplier = Chem.SDMolSupplier(str(path), removeHs=False, sanitize=True)
    mols = [mol for mol in supplier if mol is not None]
    if len(mols) != 1:
        raise ValueError(f"pre-built coordinate SDF for ligand '{ligand_name}' must contain exactly one valid molecule")
    return mols[0]


def _sdf_declares_2d(text: str) -> bool:
    lines = text.splitlines()
    return len(lines) > 1 and "2D" in lines[1]


def _heavy_coords(mol: Chem.Mol, conf_id: int = 0) -> np.ndarray:
    conf = mol.GetConformer(conf_id)
    idx = [atom.GetIdx() for atom in mol.GetAtoms() if atom.GetAtomicNum() > 1]
    if not idx:
        raise ValueError("molecule has no heavy atoms")
    return np.asarray([[conf.GetAtomPosition(i).x, conf.GetAtomPosition(i).y, conf.GetAtomPosition(i).z] for i in idx], dtype=float)


def _validate_nonflat_conformer(mol: Chem.Mol, ligand_name: str, source_text: str = "") -> None:
    """Reject planar 2D input using translation-invariant SVD, not absolute z values."""
    if mol.GetNumConformers() == 0:
        raise ValueError(f"pre-built coordinates for ligand '{ligand_name}' have no conformer")
    coords = _heavy_coords(mol)
    centered = coords - coords.mean(axis=0)
    min_sv = float(np.linalg.svd(centered, compute_uv=False)[-1]) if len(centered) > 1 else 0.0
    if _sdf_declares_2d(source_text) or min_sv < 0.05:
        raise ValueError(
            f"pre-built coordinates for ligand '{ligand_name}' are planar 2D (flat 2D) by translation-invariant SVD "
            f"(min singular value {min_sv:.4f} Å < 0.05 Å or SDF marked 2D); embed a real 3D conformer"
        )


def _connectivity_inchi_block(mol: Chem.Mol) -> str:
    heavy = Chem.RemoveHs(Chem.Mol(mol))
    try:
        key = Chem.MolToInchiKey(heavy)
    except Exception:
        key = ""
    if key:
        return key.split("-", 1)[0]
    return Chem.MolToSmiles(heavy, isomericSmiles=False, canonical=True)


def _explicit_chiral_centers(mol: Chem.Mol) -> dict[int, str]:
    centers = dict(Chem.FindMolChiralCenters(mol, includeUnassigned=True, useLegacyImplementation=False))
    explicit: dict[int, str] = {}
    for atom in mol.GetAtoms():
        if atom.GetChiralTag() != Chem.ChiralType.CHI_UNSPECIFIED and centers.get(atom.GetIdx()) in {"R", "S"}:
            explicit[atom.GetIdx()] = centers[atom.GetIdx()]
    return explicit


def _validate_identity_and_chirality(prebuilt: Chem.Mol, declared_smiles: str, ligand_name: str) -> None:
    declared = Chem.MolFromSmiles(declared_smiles)
    if declared is None:
        raise ValueError(f"invalid or malformed SMILES for ligand '{ligand_name}': {declared_smiles!r}")
    prebuilt_full = Chem.Mol(prebuilt)
    Chem.AssignStereochemistryFrom3D(prebuilt_full)
    prebuilt_heavy = Chem.RemoveHs(prebuilt_full)
    declared_heavy = Chem.RemoveHs(Chem.AddHs(declared))
    if prebuilt_heavy.GetNumAtoms() != declared_heavy.GetNumAtoms() or not prebuilt_heavy.GetSubstructMatch(declared_heavy):
        raise ValueError(f"pre-built SDF molecular graph does not match declared SMILES for ligand '{ligand_name}'")
    if _connectivity_inchi_block(prebuilt_heavy) != _connectivity_inchi_block(declared_heavy):
        raise ValueError(f"pre-built SDF connectivity InChIKey block does not match declared SMILES for ligand '{ligand_name}'")
    matches = prebuilt_heavy.GetSubstructMatches(declared_heavy, uniquify=False)
    if not matches:
        raise ValueError(f"pre-built SDF molecular graph does not match declared SMILES for ligand '{ligand_name}'")
    expected = _explicit_chiral_centers(declared)
    if not expected:
        return
    observed_centers = dict(Chem.FindMolChiralCenters(prebuilt_heavy, includeUnassigned=True, useLegacyImplementation=False))
    for match in matches:
        # match[declared_idx] = prebuilt_idx
        if all(observed_centers.get(match[ref_idx]) == code for ref_idx, code in expected.items()):
            return
    detail = ",".join(f"atom{idx}:{code}" for idx, code in sorted(expected.items()))
    raise ValueError(f"pre-built SDF chirality mismatch for ligand '{ligand_name}': declared R/S centers ({detail}) are not preserved; possible opposite enantiomer")


def _load_or_embed_ligand(row: pd.Series, seed: int, base_dir: Path | None, require_3d_nonzero_z: bool) -> Chem.Mol:
    name = str(row["drug_name"])
    mol: Chem.Mol | None = None

    mol_block = row.get("mol_block", None)
    if isinstance(mol_block, str) and mol_block.strip():
        mol = Chem.MolFromMolBlock(mol_block, removeHs=False, sanitize=True)
        if mol is None:
            raise ValueError(f"mol_block for ligand '{name}' is not a valid molecule")
        _validate_identity_and_chirality(mol, str(row["isomeric_smiles"]), name)
        if require_3d_nonzero_z:
            _validate_nonflat_conformer(mol, name, mol_block)

    if mol is None:
        for column in ("conformer_3d_sdf", "sdf_path", "conformer_sdf"):
            value = row.get(column, None)
            if value is None or (isinstance(value, float) and math.isnan(value)) or str(value).strip() == "":
                continue
            sdf_path = _resolve_input_file(value, base_dir, column)
            mol = _mol_from_prebuilt_sdf(sdf_path, name)
            _validate_identity_and_chirality(mol, str(row["isomeric_smiles"]), name)
            if require_3d_nonzero_z:
                _validate_nonflat_conformer(mol, name, sdf_path.read_text(encoding="utf-8", errors="replace"))
            break

    if mol is None:
        smiles = str(row["isomeric_smiles"])
        mol = Chem.MolFromSmiles(smiles)
        if mol is None:
            raise ValueError(f"invalid or malformed SMILES for ligand '{name}': {smiles!r}")
        mol = Chem.AddHs(mol)
        params = AllChem.ETKDGv3()
        params.randomSeed = int(seed)
        params.useRandomCoords = True
        status = AllChem.EmbedMolecule(mol, params)
        if status != 0:
            raise ValueError(f"RDKit ETKDGv3 failed to embed a 3D conformer for ligand '{name}'")
        mmff_props = AllChem.MMFFGetMoleculeProperties(mol, mmffVariant="MMFF94")
        if mmff_props is not None:
            AllChem.MMFFOptimizeMolecule(mol, mmffVariant="MMFF94", maxIters=2000)
        else:
            AllChem.UFFOptimizeMolecule(mol, maxIters=2000)
        if require_3d_nonzero_z:
            _validate_nonflat_conformer(mol, name)

    mol.SetProp("_Name", name)
    return mol


def _write_ligand_sdf(mol: Chem.Mol, path: Path) -> None:
    writer = Chem.SDWriter(str(path))
    try:
        writer.write(mol)
    finally:
        writer.close()
    if not path.is_file() or path.stat().st_size == 0:
        raise RuntimeError(f"failed to write ligand SDF: {path.name}")


def _run_checked(cmd: list[str], cwd: Path | None, timeout: int, label: str) -> subprocess.CompletedProcess[str]:
    proc = subprocess.run(
        cmd,
        cwd=str(cwd) if cwd is not None else None,
        env=_augmented_env(),
        capture_output=True,
        text=True,
        timeout=timeout,
        check=False,
    )
    if proc.returncode != 0:
        details = (proc.stderr or proc.stdout or "").strip()
        raise RuntimeError(f"{label} failed with exit code {proc.returncode}: {details}")
    return proc


def _prepare_ligand_pdbqt(mol: Chem.Mol, ligand_id: str, prep_dir: Path) -> tuple[Path, Path]:
    prep_dir.mkdir(parents=True, exist_ok=True)
    sdf_path = prep_dir / f"{ligand_id}.sdf"
    pdbqt_path = prep_dir / f"{ligand_id}.pdbqt"
    _write_ligand_sdf(mol, sdf_path)
    meeko = _resolve_meeko_prepare_ligand()
    _run_checked(
        [str(meeko), "-i", str(sdf_path), "-o", str(pdbqt_path)],
        cwd=prep_dir,
        timeout=180,
        label="Meeko ligand preparation",
    )
    if not pdbqt_path.is_file() or pdbqt_path.stat().st_size == 0:
        raise RuntimeError(f"Meeko did not produce a non-empty PDBQT for ligand '{ligand_id}'")
    return sdf_path, pdbqt_path


def _run_vina(
    receptor_pdbqt: Path,
    ligand_pdbqt: Path,
    box: dict[str, float],
    pose_out: Path,
    seed: int,
    exhaustiveness: int,
    num_modes: int,
    energy_range: float,
) -> None:
    vina = resolve_vina_executable()
    pose_out.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        str(vina),
        "--receptor",
        str(receptor_pdbqt),
        "--ligand",
        str(ligand_pdbqt),
        "--center_x",
        f"{box['center_x']:.6f}",
        "--center_y",
        f"{box['center_y']:.6f}",
        "--center_z",
        f"{box['center_z']:.6f}",
        "--size_x",
        f"{box['size_x']:.6f}",
        "--size_y",
        f"{box['size_y']:.6f}",
        "--size_z",
        f"{box['size_z']:.6f}",
        "--seed",
        str(seed),
        "--exhaustiveness",
        str(exhaustiveness),
        "--num_modes",
        str(num_modes),
        "--energy_range",
        f"{float(energy_range):.6f}",
        "--cpu",
        "1",
        "--out",
        str(pose_out),
    ]
    _run_checked(cmd, cwd=pose_out.parent, timeout=600, label="AutoDock Vina docking")
    if not pose_out.is_file() or pose_out.stat().st_size == 0:
        raise RuntimeError(f"Vina did not produce a non-empty pose file: {pose_out.name}")


def _parse_vina_affinities(pose_text: str) -> list[float]:
    affinities: list[float] = []
    for line in pose_text.splitlines():
        if "VINA RESULT:" not in line:
            continue
        tail = line.split("VINA RESULT:", 1)[1].strip().split()
        if tail:
            try:
                affinities.append(float(tail[0]))
            except ValueError:
                continue
    if not affinities:
        raise RuntimeError("no parseable 'VINA RESULT' affinities were found in the Vina output")
    return affinities


def _split_pdbqt_models(pose_text: str) -> list[list[str]]:
    lines = pose_text.splitlines()
    if not any(line.startswith("MODEL") for line in lines):
        return [lines]
    models: list[list[str]] = []
    current: list[str] | None = None
    for line in lines:
        if line.startswith("MODEL"):
            current = [line]
        elif line.startswith("ENDMDL") and current is not None:
            current.append(line)
            models.append(current)
            current = None
        elif current is not None:
            current.append(line)
    if not models:
        raise RuntimeError("Vina output contained MODEL records but no complete ENDMDL blocks")
    return models


def _infer_element(line: str, atom_name: str) -> str:
    element = line[76:78].strip() if len(line) >= 78 else ""
    if element:
        return element.upper()
    tokens = line.split()
    if tokens:
        autodock_type = tokens[-1].strip().upper()
        if autodock_type in {"C", "N", "O", "S", "P", "F", "CL", "BR", "I", "H", "HD", "OA", "NA", "SA", "METAL"}:
            if autodock_type in {"OA", "NA", "SA"}:
                return autodock_type[0]
            if autodock_type == "HD":
                return "H"
            return autodock_type
    letters = "".join(ch for ch in atom_name if ch.isalpha())
    return letters[:1].upper() if letters else "C"


def _parse_pdbqt_atoms(lines: Iterable[str]) -> tuple[list[PdbqtAtom], list[str]]:
    atoms: list[PdbqtAtom] = []
    raw_atom_lines: list[str] = []
    for line in lines:
        if not (line.startswith("ATOM") or line.startswith("HETATM")):
            continue
        raw_atom_lines.append(line)
        try:
            serial = int(line[6:11])
            name = line[12:16].strip()
            resname = line[17:20].strip() or "UNK"
            chain = line[21].strip() if len(line) > 21 else ""
            resseq = line[22:26].strip() or "0"
            x = float(line[30:38])
            y = float(line[38:46])
            z = float(line[46:54])
        except (ValueError, IndexError):
            tokens = line.split()
            try:
                serial = int(tokens[1])
                name = tokens[2]
                resname = tokens[3] if len(tokens) > 3 else "UNK"
                chain = ""
                resseq = next((tok for tok in tokens[3:6] if tok.lstrip("+-").isdigit()), "0")
                x, y, z = map(float, tokens[5:8])
            except (ValueError, IndexError) as exc:
                raise ValueError(f"could not parse PDBQT atom line: {line[:80]!r}") from exc
        atoms.append(
            PdbqtAtom(
                serial=serial,
                name=name,
                resname=resname,
                chain=chain,
                resseq=resseq,
                x=x,
                y=y,
                z=z,
                element=_infer_element(line, name),
            )
        )
    if not atoms:
        raise ValueError("no ATOM/HETATM records were found in PDBQT input")
    return atoms, raw_atom_lines


def _distance(a: PdbqtAtom, b: PdbqtAtom) -> float:
    return math.sqrt((a.x - b.x) ** 2 + (a.y - b.y) ** 2 + (a.z - b.z) ** 2)


def _is_polar_heavy(atom: PdbqtAtom) -> bool:
    return atom.element.upper() in {"N", "O", "S"}


def _is_hydrophobic_carbon(atom: PdbqtAtom) -> bool:
    return atom.element.upper() == "C" and atom.resname.upper() in HYDROPHOBIC_RESIDUES


def _residue_sort_key(label: str) -> tuple[str, int, str]:
    chain, residue = label.split(":", 1)
    digits = "".join(ch for ch in residue if ch.isdigit() or ch == "-")
    try:
        number = int(digits) if digits not in {"", "-"} else 0
    except ValueError:
        number = 0
    return chain, number, residue


def _atom_xyz(atom: PdbqtAtom) -> np.ndarray:
    return np.asarray([atom.x, atom.y, atom.z], dtype=float)


def _angle_degrees(a: np.ndarray, b: np.ndarray) -> float:
    na = float(np.linalg.norm(a))
    nb = float(np.linalg.norm(b))
    if na == 0.0 or nb == 0.0:
        return 0.0
    cosine = float(np.clip(np.dot(a, b) / (na * nb), -1.0, 1.0))
    return float(np.degrees(np.arccos(cosine)))


def _pdbqt_to_pdb_block(raw_lines: list[str]) -> str:
    """Convert PDBQT ATOM/HETATM records to standard PDB lines (columns 1-66 + element col 77-78)."""
    out: list[str] = []
    for line in raw_lines:
        if not line.startswith(("ATOM", "HETATM", "TER")):
            continue
        if line.startswith("TER"):
            out.append("TER")
            continue
        name = line[12:16].strip() if len(line) >= 16 else ""
        elem = _infer_element(line, name)
        if elem.upper() in {"HD", "D"}:
            elem = "H"
        base = line[:66].ljust(66)
        out.append(f"{base}          {elem:>2s}  ")
    out.append("END")
    return "\n".join(out) + "\n"


def _load_receptor_rdkit(receptor_pdbqt: Path, receptor_pdb: Path | None = None) -> Chem.Mol:
    """Load receptor into a sanitized RDKit Mol with explicit hydrogens for ProLIF 2.2.3.

    Prefers an explicit protonated receptor PDB (or sibling ``<stem>.pdb`` next to ``receptor_pdbqt``)
    so residue bond templates and formal charges are exact; falls back cleanly to converting the
    PDBQT coordinates to a PDB block with RDKit sanitization and explicit hydrogens.
    """
    cand_pdb = receptor_pdb
    if cand_pdb is None:
        sibling = receptor_pdbqt.with_suffix(".pdb")
        if sibling.is_file():
            cand_pdb = sibling
    if cand_pdb is not None:
        rd_prot = Chem.MolFromPDBFile(str(cand_pdb), removeHs=False, sanitize=True)
        if rd_prot is None:
            raise ValueError(f"receptor PDB failed strict RDKit sanitize=True: {cand_pdb.name}")
        return rd_prot
    pdb_block = _pdbqt_to_pdb_block(receptor_pdbqt.read_text(encoding="utf-8", errors="replace").splitlines())
    rd_prot = Chem.MolFromPDBBlock(pdb_block, removeHs=False, sanitize=True)
    if rd_prot is None:
        rd_prot = Chem.MolFromPDBBlock(pdb_block, removeHs=False, sanitize=False)
        if rd_prot is None:
            raise ValueError(f"receptor PDBQT could not be parsed by RDKit: {receptor_pdbqt.name}")
        Chem.SanitizeMol(rd_prot, sanitizeOps=Chem.SanitizeFlags.SANITIZE_ALL ^ Chem.SanitizeFlags.SANITIZE_PROPERTIES)
    rd_prot_h = Chem.AddHs(rd_prot, addCoords=True)
    # Propagate parent heavy-atom PDBResidueInfo to any newly added H atoms so ProLIF
    # assigns every hydrogen to its exact host residue (preventing UNK0 fragmentation).
    for atom in rd_prot_h.GetAtoms():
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
    return rd_prot_h


def _docked_top1_ligand_rdkit(pose_pdbqt: Path, ligand_name: str = "LIG") -> Chem.Mol:
    """Reconstruct Top-1 docked ligand with explicit hydrogens for ProLIF 2.2.3."""
    lig_all = _docked_pose_rdkit(pose_pdbqt)
    lig_top1 = Chem.Mol(lig_all)
    while lig_top1.GetNumConformers() > 1:
        lig_top1.RemoveConformer(lig_top1.GetNumConformers() - 1)
    lig_top1 = Chem.AddHs(lig_top1, addCoords=True)
    lig_top1.SetProp("_Name", ligand_name)
    return lig_top1


def analyze_prolif_interactions(rd_prot: Chem.Mol, rd_lig: Chem.Mol) -> tuple[int, str, str, int, str, str]:
    """Compute true chemical H-bonds vs non-H-bond polar contacts and hydrophobic contacts via ProLIF 2.2.3.

    Enforces molecular ownership (ligand vs protein) and ProLIF chemical SMARTS typing:
    - True H-bonds: ProLIF HBDonor/HBAcceptor (D-A <= 3.50 Å, D-H...A angle >= 130 deg),
      excluding receptor-internal pairs, protonated Lys NZ / amide Asn ND2 false acceptors,
      and retaining cross-molecule pairs even when PDBQT serials collide.
    - Non-H-bond polar contacts: cross-molecule heavy polar atom pairs (protein N/O/S vs ligand N/O/S/F)
      within <= 3.50 Å that do not satisfy ProLIF true H-bond criteria.
    - Hydrophobic contacts: ProLIF Hydrophobic residues.
    """
    import prolif as plf

    prot_mol = plf.Molecule.from_rdkit(rd_prot)
    lig_mol = plf.Molecule.from_rdkit(rd_lig)
    fp = plf.Fingerprint(
        ["HBDonor", "HBAcceptor", "Hydrophobic", "PiStacking", "Cationic", "Anionic", "PiCation", "CationPi"],
        parameters={
            "HBDonor": {"distance": 3.5, "DHA_angle": (130, 180)},
            "HBAcceptor": {"distance": 3.5, "DHA_angle": (130, 180)},
        },
    )
    fp.run_from_iterable([lig_mol], prot_mol, n_jobs=1, progress=False)
    ifp = fp.ifp[0]

    prot_conf = rd_prot.GetConformer()
    lig_conf = rd_lig.GetConformer()

    # Build deterministic ligand atom names from RDKit PDB block (matches Item #220 convention)
    lig_atom_names: dict[int, str] = {}
    pdb_lines = [ln for ln in Chem.MolToPDBBlock(rd_lig).splitlines() if ln.startswith(("ATOM", "HETATM"))]
    for idx, ln in enumerate(pdb_lines):
        lig_atom_names[idx] = ln[12:16].strip()

    dedup_hb: dict[tuple[int, int], tuple[str, str, float]] = {}
    hb_residues: set[str] = set()
    hydro_residues: set[str] = set()

    for (_, p_res), itypes in ifp.items():
        chain = str(p_res.chain or "").strip()
        res_clean = f"{p_res.name}{p_res.number}"
        res_label = f"{chain}:{res_clean}" if chain else res_clean
        for itype, meta_list in itypes.items():
            if itype in ("HBDonor", "HBAcceptor"):
                for meta in meta_list:
                    p_idx = int(meta["parent_indices"]["protein"][0])
                    l_idx = int(meta["parent_indices"]["ligand"][0])
                    p_atom = rd_prot.GetAtomWithIdx(p_idx)
                    p_info = p_atom.GetPDBResidueInfo()
                    p_aname = p_info.GetName().strip() if p_info else p_atom.GetSymbol()
                    l_aname = lig_atom_names.get(l_idx, f"{rd_lig.GetAtomWithIdx(l_idx).GetSymbol()}{l_idx}")
                    p_pos = prot_conf.GetAtomPosition(p_idx)
                    l_pos = lig_conf.GetAtomPosition(l_idx)
                    da = float(np.linalg.norm([p_pos.x - l_pos.x, p_pos.y - l_pos.y, p_pos.z - l_pos.z]))
                    dha = float(meta.get("DHA_angle", float("nan")))
                    if da <= 3.50:
                        pair_key = (p_idx, l_idx)
                        pair_str = f"{res_clean}:{p_aname}-{l_aname}({da:.2f}A,{dha:.1f}deg)"
                        if pair_key not in dedup_hb or da < dedup_hb[pair_key][2]:
                            dedup_hb[pair_key] = (res_label, pair_str, da)
                        hb_residues.add(res_label)
            elif itype == "Hydrophobic":
                hydro_residues.add(res_label)

    # Non-H-bond cross-molecule polar contacts <= 3.50 A (keyed by RDKit molecule-scoped atom indices)
    polar_keys: set[tuple[int, int]] = set()
    polar_residues: set[str] = set()
    lig_polar: list[tuple[int, np.ndarray]] = []
    for atom in rd_lig.GetAtoms():
        if atom.GetAtomicNum() in (7, 8, 9, 16):
            pos = lig_conf.GetAtomPosition(atom.GetIdx())
            lig_polar.append((atom.GetIdx(), np.asarray([pos.x, pos.y, pos.z], dtype=float)))

    for atom in rd_prot.GetAtoms():
        if atom.GetAtomicNum() not in (7, 8, 16):
            continue
        p_idx = atom.GetIdx()
        p_pos = prot_conf.GetAtomPosition(p_idx)
        p_xyz = np.asarray([p_pos.x, p_pos.y, p_pos.z], dtype=float)
        p_info = atom.GetPDBResidueInfo()
        if p_info is not None:
            ch = p_info.GetChainId().strip()
            rc = f"{p_info.GetResidueName().strip()}{p_info.GetResidueNumber()}"
            rlabel = f"{ch}:{rc}" if ch else rc
        else:
            rlabel = f"UNK{p_idx}"
        for l_idx, l_xyz in lig_polar:
            if (p_idx, l_idx) in dedup_hb:
                continue
            if float(np.linalg.norm(p_xyz - l_xyz)) <= 3.50:
                polar_keys.add((p_idx, l_idx))
                polar_residues.add(rlabel)

    def _safe_sort_key(lbl: str) -> tuple[str, int, str]:
        if ":" in lbl:
            return _residue_sort_key(lbl)
        return _residue_sort_key(":" + lbl)

    hbond_text = ";".join(sorted(hb_residues, key=_safe_sort_key))
    pair_text = ";".join(item[1] for item in sorted(dedup_hb.values(), key=lambda x: (x[2], x[1])))
    polar_text = ";".join(sorted(polar_residues, key=_safe_sort_key))
    hydrophobic_text = ";".join(sorted(hydro_residues, key=_safe_sort_key))
    return len(dedup_hb), hbond_text, pair_text, len(polar_keys), polar_text, hydrophobic_text


def _write_complex_pdb(
    receptor_atom_lines: list[str],
    ligand_atom_lines: list[str],
    out_path: Path,
    receptor_id: str,
    ligand_name: str,
) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with out_path.open("w", encoding="utf-8", newline="\n") as handle:
        handle.write(f"REMARK receptor={receptor_id} ligand={ligand_name} pose=top1\n")
        for line in receptor_atom_lines:
            handle.write(line[:66].rstrip() + "\n")
        handle.write("TER\n")
        for line in ligand_atom_lines:
            handle.write(line[:66].rstrip() + "\n")
        handle.write("END\n")


def compute_in_place_symmetry_rmsd(prb_mol: Chem.Mol, ref_mol: Chem.Mol, prb_conf_id: int = 0, ref_conf_id: int = 0) -> float:
    """Exact in-place symmetry-aware heavy-atom RMSD: no centering, translation or Kabsch rotation."""
    prb = Chem.RemoveHs(prb_mol)
    ref = Chem.RemoveHs(ref_mol)
    matches = prb.GetSubstructMatches(ref, uniquify=False)
    if not matches:
        raise ValueError("probe and reference molecules do not share an isomorphic molecular graph")
    p_conf = prb.GetConformer(prb_conf_id)
    r_conf = ref.GetConformer(ref_conf_id)
    p_coords = np.asarray([[p_conf.GetAtomPosition(i).x, p_conf.GetAtomPosition(i).y, p_conf.GetAtomPosition(i).z] for i in range(prb.GetNumAtoms())], dtype=float)
    r_coords = np.asarray([[r_conf.GetAtomPosition(i).x, r_conf.GetAtomPosition(i).y, r_conf.GetAtomPosition(i).z] for i in range(ref.GetNumAtoms())], dtype=float)
    best = float("inf")
    for match in matches:
        # match[ref_idx] = prb_idx; evaluate every graph-isomorphic heavy-atom mapping in place.
        diff = p_coords[list(match)] - r_coords
        best = min(best, float(np.sqrt(np.mean(np.sum(diff ** 2, axis=1)))))
    return best


def _docked_pose_rdkit(pose_pdbqt: Path) -> Chem.Mol:
    from meeko import PDBQTMolecule, RDKitMolCreate

    pmol = PDBQTMolecule(pose_pdbqt.read_text(encoding="utf-8", errors="replace"), skip_typing=True)
    rdmols = RDKitMolCreate.from_pdbqt_mol(pmol)
    if not rdmols:
        raise ValueError(f"Meeko could not reconstruct an RDKit molecule from docked pose: {pose_pdbqt.name}")
    return rdmols[0]


def _native_rdkit(native_ligand_pdb: Path, smiles_template: str) -> Chem.Mol:
    native_raw = Chem.MolFromPDBFile(str(native_ligand_pdb), removeHs=True, sanitize=False)
    if native_raw is None:
        raise ValueError(f"native redocking ligand PDB could not be parsed: {native_ligand_pdb.name}")
    template = Chem.MolFromSmiles(smiles_template)
    if template is None:
        raise ValueError("native redocking ligand SMILES template is invalid")
    return AllChem.AssignBondOrdersFromTemplate(template, native_raw)


def _redock_rmsd(native_ligand_pdb: Path, pose_pdbqt: Path, smiles_template: str) -> float:
    docked = Chem.RemoveHs(_docked_pose_rdkit(pose_pdbqt))
    native = _native_rdkit(native_ligand_pdb, smiles_template)
    return compute_in_place_symmetry_rmsd(docked, native, prb_conf_id=0, ref_conf_id=0)


def _relative_posix(path: Path, base: Path) -> str:
    return path.relative_to(base).as_posix()


def run_vina_meeko_docking(
    receptor_pdbqt: str | Path,
    ligands_csv_or_df: pd.DataFrame | str | Path,
    pocket_box: dict[str, Any],
    out_dir: str | Path,
    seed: int = 42,
    exhaustiveness: int = 16,
    num_modes: int = 9,
    energy_range: float = 3,
    redock_native_pdb: str | Path | None = None,
    require_3d_nonzero_z: bool = True,
    receptor_pdb: str | Path | None = None,
) -> dict[str, Any]:
    """Prepare ligands with RDKit/Meeko and dock them with deterministic Vina settings.

    Validation is fail-fast: empty ligand tables, malformed SMILES, flat pre-built
    coordinates, missing receptors, non-positive box dimensions, and ``seed=None``
    raise explicit exceptions rather than silently dropping rows.
    """
    receptor_path = Path(receptor_pdbqt)
    if not receptor_path.is_file():
        raise FileNotFoundError(f"receptor PDBQT not found: {receptor_path.name}")
    if receptor_path.stat().st_size == 0:
        raise ValueError("receptor PDBQT is empty")

    rec_pdb_path: Path | None = None
    if receptor_pdb is not None:
        rec_pdb_path = Path(receptor_pdb)
        if not rec_pdb_path.is_file():
            raise FileNotFoundError(f"receptor PDB not found: {rec_pdb_path.name}")

    box = _validate_pocket_box(pocket_box)
    _validate_runtime_args(seed=seed, exhaustiveness=exhaustiveness, num_modes=num_modes, energy_range=energy_range)
    ligands, ligand_base_dir = _load_ligand_table(ligands_csv_or_df)

    native_path: Path | None = None
    if redock_native_pdb is not None:
        native_path = Path(redock_native_pdb)
        if not native_path.is_file():
            raise FileNotFoundError(f"native redocking ligand PDB not found: {native_path.name}")

    out_path = Path(out_dir)
    prep_dir = out_path / "ligand_preps"
    pose_dir = out_path / "vina_poses"
    complex_dir = out_path / "complexes"
    out_path.mkdir(parents=True, exist_ok=True)

    _, receptor_atom_lines = _parse_pdbqt_atoms(receptor_path.read_text(encoding="utf-8", errors="replace").splitlines())
    rd_prot = _load_receptor_rdkit(receptor_path, rec_pdb_path)
    receptor_id = receptor_path.stem

    rows: list[dict[str, Any]] = []
    for _, row in ligands.iterrows():
        ligand_name = str(row["drug_name"])
        ligand_id = _safe_identifier(ligand_name)
        mol = _load_or_embed_ligand(row, seed=seed, base_dir=ligand_base_dir, require_3d_nonzero_z=require_3d_nonzero_z)
        _, ligand_pdbqt = _prepare_ligand_pdbqt(mol, ligand_id, prep_dir)

        pose_out = pose_dir / f"{ligand_id}_vina_out.pdbqt"
        _run_vina(
            receptor_pdbqt=receptor_path,
            ligand_pdbqt=ligand_pdbqt,
            box=box,
            pose_out=pose_out,
            seed=seed,
            exhaustiveness=exhaustiveness,
            num_modes=num_modes,
            energy_range=energy_range,
        )

        pose_text = pose_out.read_text(encoding="utf-8", errors="replace")
        affinities = _parse_vina_affinities(pose_text)
        models = _split_pdbqt_models(pose_text)
        top_pose_lines = models[0]
        _, ligand_atom_lines = _parse_pdbqt_atoms(top_pose_lines)
        rd_lig_top1 = _docked_top1_ligand_rdkit(pose_out, ligand_name=ligand_name)
        n_hbonds, hbond_residues, hbond_atom_pairs, n_polar_contacts, polar_contacts, hydrophobic_residues = (
            analyze_prolif_interactions(rd_prot, rd_lig_top1)
        )

        complex_path = complex_dir / f"{ligand_id}_complex.pdb"
        _write_complex_pdb(receptor_atom_lines, ligand_atom_lines, complex_path, receptor_id, ligand_name)

        redock_rmsd: float | None = None
        if native_path is not None:
            redock_rmsd = _redock_rmsd(native_path, pose_out, str(row["isomeric_smiles"]))

        rows.append(
            {
                "receptor_id": receptor_id,
                "drug_name": ligand_name,
                "vina_seed": int(seed),
                "exhaustiveness": int(exhaustiveness),
                "best_affinity_kcal_mol": float(min(affinities)),
                "mode_count": int(len(affinities)),
                "redock_rmsd_angstrom": redock_rmsd if redock_rmsd is not None else "",
                "n_hbonds": int(n_hbonds),
                "hbond_residues": hbond_residues,
                "hbond_atom_pairs": hbond_atom_pairs,
                "n_polar_contacts": int(n_polar_contacts),
                "polar_contacts": polar_contacts,
                "hydrophobic_residues": hydrophobic_residues,
                "complex_pdb_path": _relative_posix(complex_path, out_path),
            }
        )

    import prolif as plf

    scores = pd.DataFrame(rows, columns=DOCKING_COLUMNS)
    scores_path = out_path / "docking_scores.tsv"
    scores.to_csv(scores_path, sep="\t", index=False, float_format="%.6f", lineterminator="\n")

    params = {
        "seed": int(seed),
        "exhaustiveness": int(exhaustiveness),
        "num_modes": int(num_modes),
        "energy_range": float(energy_range),
        "n_ligands_input": int(len(ligands)),
        "n_ligands_effective": int(len(scores)),
        "rdkit_version": rdkit.__version__,
        "meeko_version": meeko.__version__,
        "prolif_version": plf.__version__,
        "vina_version": "1.2.7",
        "estimator": "AutoDock Vina empirical docking score plus strict in-place symmetry-aware heavy-atom RMSD and ProLIF true H-bonds",
        "estimator_scope": "comparative pose ranking and redocking validation; not experimental affinity",
        "pocket_box": {key: box[key] for key in BOX_KEYS},
        "require_3d_nonzero_z": bool(require_3d_nonzero_z),
        "redock_native_requested": bool(native_path is not None),
        "interaction_method": "ProLIF 2.2.3 HBDonor/HBAcceptor (D-A <= 3.50 A, DHA_angle >= 130 deg) for true chemical H-bonds; cross-molecule non-H-bond polar N/O/S/F contacts <= 3.50 A separate; ProLIF Hydrophobic contacts",
        "score_disclaimer": "Vina docking score != experimental DeltaG/Ki/IC50",
    }
    params_path = out_path / "params_used.json"
    _write_json(params, params_path)

    return {
        "docking_scores": scores,
        "docking_scores_path": scores_path,
        "params_used_path": params_path,
        "params": params,
    }


__all__ = [
    "run_vina_meeko_docking",
    "resolve_vina_executable",
    "compute_in_place_symmetry_rmsd",
    "analyze_prolif_interactions",
]
