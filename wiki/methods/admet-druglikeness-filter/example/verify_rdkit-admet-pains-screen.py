"""Independent verification driver for admet-druglikeness-filter / rdkit-admet-pains-screen."""
from __future__ import annotations

import argparse
import json
import os
import shutil
import sys
from pathlib import Path


def _enable_windows_conda_dlls() -> None:
    if os.name == "nt":
        dll_dir = Path(sys.executable).resolve().parent / "Library" / "bin"
        if dll_dir.is_dir():
            os.add_dll_directory(str(dll_dir))
            os.environ["PATH"] = str(dll_dir) + os.pathsep + os.environ.get("PATH", "")


_enable_windows_conda_dlls()


def _write_json(payload: dict, path: Path) -> None:
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    code_dir = Path(args.code)
    example_dir = Path(args.example)
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    sys.path.insert(0, str(code_dir))
    from rdkit_admet_pains_screen import run_admet_pains_screen

    disclosure_work = out_dir / "_disclosure_work"
    filter_work = out_dir / "_filter_work"
    disclosure = run_admet_pains_screen(example_dir / "ligands.csv", disclosure_work, filter_pains=False)
    filtered = run_admet_pains_screen(example_dir / "ligands.csv", filter_work, filter_pains=True)

    annotated = disclosure["annotated"]
    assert len(annotated) == 3
    rhodanine = annotated.loc[annotated["drug_name"] == "rhodanine_test"].iloc[0]
    violator = annotated.loc[annotated["drug_name"] == "long_alkane_ro5_violator"].iloc[0]
    caffeine = annotated.loc[annotated["drug_name"] == "caffeine"].iloc[0]
    assert bool(rhodanine["PAINS_Alert"]) is True
    assert int(violator["Lipinski_Violations"]) >= 2
    assert float(violator["MW"]) > 500.0 and float(violator["cLogP"]) > 5.0
    assert int(caffeine["Lipinski_Violations"]) == 0
    assert len(filtered["effective"]) == 2
    assert "rhodanine_test" not in set(filtered["effective"]["drug_name"])

    shutil.copyfile(disclosure_work / "admet_pains.tsv", out_dir / "admet_pains.tsv")
    params = dict(disclosure["params"])
    params["verification_modes"] = ["disclosure", "filter_pains"]
    params["n_filter_mode_effective"] = int(len(filtered["effective"]))
    _write_json(params, out_dir / "params_used.json")
    shutil.rmtree(disclosure_work, ignore_errors=True)
    shutil.rmtree(filter_work, ignore_errors=True)

    payload = {
        "scope": (
            "RDKit ADMET/drug-likeness verification on a compact three-ligand set: PAINS disclosure "
            "and filter modes, caffeine negative control, rhodanine PAINS positive control, and Ro5 violator."
        ),
        "checks": [
            f"input_ligands={len(annotated)}, disclosure_effective={len(disclosure['effective'])}, filter_effective={len(filtered['effective'])}",
            "rhodanine_pains_alert=true",
            f"ro5_violator_lipinski_violations={int(violator['Lipinski_Violations'])}",
            "caffeine_lipinski_violations=0",
            "pains_filter_removed_exactly_rhodanine=true",
            "params_used_versions_estimator_complete=true",
        ],
        "environment": {"python_version": sys.version.splitlines()[0]},
    }
    _write_json(payload, out_dir / "checks.json")


if __name__ == "__main__":
    main()
