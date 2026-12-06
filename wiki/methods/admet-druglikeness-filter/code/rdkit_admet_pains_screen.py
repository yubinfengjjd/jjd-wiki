"""RDKit ADMET, drug-likeness, PAINS and Brenk screening.

The module is path-agnostic: all outputs are written beneath the caller-provided
``out_dir`` and no machine-specific absolute path is embedded in code or receipts.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path
from typing import Any


def _enable_windows_conda_dlls() -> None:
    """Make conda DLLs resolvable when this module runs in a Windows conda env."""
    if os.name != "nt":
        return
    dll_dir = Path(sys.executable).resolve().parent / "Library" / "bin"
    if dll_dir.is_dir():
        os.add_dll_directory(str(dll_dir))
        os.environ["PATH"] = str(dll_dir) + os.pathsep + os.environ.get("PATH", "")


_enable_windows_conda_dlls()

import pandas as pd
import rdkit
from rdkit import Chem
from rdkit.Chem import Crippen, Descriptors, FilterCatalog, QED, rdMolDescriptors

REQUIRED_COLUMNS = ("drug_name", "isomeric_smiles")
OUTPUT_COLUMNS = (
    "drug_name",
    "pubchem_cid",
    "isomeric_smiles",
    "MW",
    "cLogP",
    "HBD",
    "HBA",
    "TPSA",
    "RotBonds",
    "Lipinski_Violations",
    "QED",
    "PAINS_Alert",
    "Brenk_Alert",
)


def _write_json(payload: dict[str, Any], path: Path) -> None:
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
    )


def _filter_catalog(catalog_enum: Any) -> FilterCatalog.FilterCatalog:
    params = FilterCatalog.FilterCatalogParams()
    params.AddCatalog(catalog_enum)
    return FilterCatalog.FilterCatalog(params)


def _validate_ligand_frame(ligands_df: pd.DataFrame | str | Path) -> pd.DataFrame:
    if isinstance(ligands_df, (str, Path)):
        input_path = Path(ligands_df)
        if not input_path.is_file():
            raise FileNotFoundError(f"ligand table not found: {input_path.name}")
        sep = "\t" if input_path.suffix.lower() in {".tsv", ".tab"} else ","
        df = pd.read_csv(input_path, sep=sep)
    elif isinstance(ligands_df, pd.DataFrame):
        df = ligands_df.copy()
    else:
        raise TypeError("ligands_df must be a pandas DataFrame or a CSV/TSV path")

    if df.empty:
        raise ValueError("ligands_df is empty; at least one ligand is required")

    missing = [col for col in REQUIRED_COLUMNS if col not in df.columns]
    if missing:
        raise ValueError(f"ligands_df is missing required columns: {', '.join(missing)}")

    if df["drug_name"].isna().any() or (df["drug_name"].astype(str).str.strip() == "").any():
        raise ValueError("drug_name contains empty values")
    if df["drug_name"].astype(str).duplicated().any():
        raise ValueError("drug_name values must be unique")
    if df["isomeric_smiles"].isna().any() or (df["isomeric_smiles"].astype(str).str.strip() == "").any():
        raise ValueError("isomeric_smiles contains empty values")

    for _, row in df.iterrows():
        name = str(row["drug_name"])
        smiles = str(row["isomeric_smiles"])
        if Chem.MolFromSmiles(smiles) is None:
            raise ValueError(f"invalid or malformed SMILES for ligand '{name}': {smiles!r}")

    return df


def _bool_catalog_hit(catalog: FilterCatalog.FilterCatalog, mol: Chem.Mol) -> bool:
    return bool(catalog.GetMatches(mol))


def _compute_row(row: pd.Series, pains_catalog: FilterCatalog.FilterCatalog, brenk_catalog: FilterCatalog.FilterCatalog) -> dict[str, Any]:
    name = str(row["drug_name"])
    smiles = str(row["isomeric_smiles"])
    mol = Chem.MolFromSmiles(smiles)
    if mol is None:
        raise ValueError(f"invalid or malformed SMILES for ligand '{name}': {smiles!r}")

    mw = float(Descriptors.MolWt(mol))
    clogp = float(Crippen.MolLogP(mol))
    hbd = int(rdMolDescriptors.CalcNumHBD(mol))
    hba = int(rdMolDescriptors.CalcNumHBA(mol))
    tpsa = float(rdMolDescriptors.CalcTPSA(mol))
    rot_bonds = int(rdMolDescriptors.CalcNumRotatableBonds(mol))
    lipinski_violations = int(mw > 500.0) + int(clogp > 5.0) + int(hbd > 5) + int(hba > 10)

    return {
        "drug_name": name,
        "pubchem_cid": row.get("pubchem_cid", ""),
        "isomeric_smiles": smiles,
        "MW": mw,
        "cLogP": clogp,
        "HBD": hbd,
        "HBA": hba,
        "TPSA": tpsa,
        "RotBonds": rot_bonds,
        "Lipinski_Violations": lipinski_violations,
        "QED": float(QED.qed(mol)),
        "PAINS_Alert": _bool_catalog_hit(pains_catalog, mol),
        "Brenk_Alert": _bool_catalog_hit(brenk_catalog, mol),
    }


def run_admet_pains_screen(
    ligands_df: pd.DataFrame | str | Path,
    out_dir: str | Path,
    filter_pains: bool = False,
    max_lipinski_violations: int | None = None,
) -> dict[str, Any]:
    """Compute ADMET/drug-likeness descriptors and optional transparent filters.

    ``filter_pains=False`` is paper-replication disclosure mode: every valid input
    drug is retained, including PAINS/Brenk hits. ``filter_pains=True`` is de novo
    virtual-screening mode and removes PAINS hits. ``max_lipinski_violations`` can
    independently enforce a Ro5 funnel threshold.
    """
    df = _validate_ligand_frame(ligands_df)

    if max_lipinski_violations is not None:
        if isinstance(max_lipinski_violations, bool) or not isinstance(max_lipinski_violations, int):
            raise TypeError("max_lipinski_violations must be an integer or None")
        if max_lipinski_violations < 0:
            raise ValueError("max_lipinski_violations must be non-negative")

    out_path = Path(out_dir)
    out_path.mkdir(parents=True, exist_ok=True)

    catalog_enums = FilterCatalog.FilterCatalogParams.FilterCatalogs
    pains_catalog = _filter_catalog(catalog_enums.PAINS)
    brenk_catalog = _filter_catalog(catalog_enums.BRENK)

    rows = [_compute_row(row, pains_catalog, brenk_catalog) for _, row in df.iterrows()]
    annotated = pd.DataFrame(rows, columns=OUTPUT_COLUMNS)

    keep = pd.Series(True, index=annotated.index)
    n_pains_excluded = 0
    n_lipinski_excluded = 0
    if filter_pains:
        pains_mask = annotated["PAINS_Alert"].astype(bool)
        n_pains_excluded = int((keep & pains_mask).sum())
        keep &= ~pains_mask
    if max_lipinski_violations is not None:
        lipinski_mask = annotated["Lipinski_Violations"].astype(int) > max_lipinski_violations
        n_lipinski_excluded = int((keep & lipinski_mask).sum())
        keep &= ~lipinski_mask

    effective = annotated.loc[keep].copy()

    admet_path = out_path / "admet_pains.tsv"
    effective.to_csv(admet_path, sep="\t", index=False, float_format="%.6f", lineterminator="\n")

    params = {
        "filter_pains": bool(filter_pains),
        "max_lipinski_violations": max_lipinski_violations,
        "n_ligands_input": int(len(annotated)),
        "n_ligands_effective": int(len(effective)),
        "rdkit_version": rdkit.__version__,
        "pandas_version": pd.__version__,
        "estimator": "RDKit descriptors, QED, Lipinski rule-of-five, PAINS/Brenk structural alerts",
        "estimator_scope": "small-molecule triage and transparent alert disclosure; not a clinical safety oracle",
        "n_pains_flagged": int(annotated["PAINS_Alert"].astype(bool).sum()),
        "n_brenk_flagged": int(annotated["Brenk_Alert"].astype(bool).sum()),
        "funnel": {
            "input": int(len(annotated)),
            "excluded_pains": n_pains_excluded,
            "excluded_lipinski": n_lipinski_excluded,
            "effective": int(len(effective)),
        },
        "disclosure": (
            "filter_pains=False retains every valid input drug and reports alerts transparently; "
            "filter_pains=True is a de novo virtual-screening filter and must be reported as a funnel."
        ),
    }
    _write_json(params, out_path / "params_used.json")

    return {
        "annotated": annotated,
        "effective": effective,
        "admet_pains_path": admet_path,
        "params_used_path": out_path / "params_used.json",
        "params": params,
    }


__all__ = ["run_admet_pains_screen"]
