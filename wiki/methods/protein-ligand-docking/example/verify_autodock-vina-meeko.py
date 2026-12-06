"""Independent verification driver for protein-ligand-docking / autodock-vina-meeko."""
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

import pandas as pd
from rdkit import Chem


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
    import autodock_vina_meeko as docking

    box = json.loads((example_dir / "pocket_box.json").read_text(encoding="utf-8"))
    result = docking.run_vina_meeko_docking(
        example_dir / "receptor_4asd_pocket_slice.pdbqt",
        example_dir / "ligands.csv",
        box,
        out_dir,
        seed=42,
        exhaustiveness=1,
        num_modes=1,
    )
    scores = result["docking_scores"]
    assert len(scores) == 1
    assert pd.notna(scores.loc[0, "best_affinity_kcal_mol"])
    assert int(scores.loc[0, "mode_count"]) >= 1
    assert "n_polar_contacts" in scores.columns and "hbond_atom_pairs" in scores.columns

    # Independent redocking geometry + ProLIF true chemical H-bond atom-pair regression on 4ASD
    docked = Chem.RemoveHs(docking._docked_pose_rdkit(example_dir / "sorafenib_redocked_reference.pdbqt"))
    smiles = "CNC(=O)c1cc(Oc2ccc(NC(=O)Nc3ccc(Cl)c(C(F)(F)F)c3)cc2)ccn1"
    native = docking._native_rdkit(example_dir / "4asd_bax_native.pdb", smiles)
    rmsd = docking.compute_in_place_symmetry_rmsd(docked, native)
    assert abs(rmsd - 0.538) <= 0.001, f"4ASD in-place RMSD drifted: {rmsd}"

    rd_prot_4asd = docking._load_receptor_rdkit(example_dir / "receptor_4asd_pocket_slice.pdbqt")
    rd_lig_4asd = docking._docked_top1_ligand_rdkit(example_dir / "sorafenib_redocked_reference.pdbqt", "sorafenib")
    n_hb_4asd, hb_res_4asd, hb_pairs_4asd, n_pol_4asd, pol_res_4asd, _ = docking.analyze_prolif_interactions(
        rd_prot_4asd, rd_lig_4asd
    )
    assert n_hb_4asd == 3, f"expected 3 canonical VEGFR2-Sorafenib true H-bonds, got {n_hb_4asd}: {hb_pairs_4asd}"
    for expected_pair in ("ASP1046:N-O3", "CYS919:N-N4", "GLU885:OE2-N2"):
        assert expected_pair in hb_pairs_4asd, f"missing canonical 4ASD H-bond pair {expected_pair} in {hb_pairs_4asd}"
    assert "LYS868" not in hb_res_4asd and "LYS868" in pol_res_4asd and n_pol_4asd >= 1

    shifted = Chem.Mol(native)
    conf = shifted.GetConformer()
    for idx in range(shifted.GetNumAtoms()):
        pos = conf.GetAtomPosition(idx)
        conf.SetAtomPosition(idx, (pos.x + 9.0, pos.y, pos.z))
    shifted_rmsd = docking.compute_in_place_symmetry_rmsd(shifted, native)
    assert abs(shifted_rmsd - 9.0) <= 0.01 and shifted_rmsd > 2.0

    # Keep the verified public outputs deterministic and compact; implementation
    # intermediates are reproducible by rerunning the driver and are not receipts.
    for child in ("ligand_preps", "vina_poses", "complexes"):
        shutil.rmtree(out_dir / child, ignore_errors=True)

    params = json.loads((out_dir / "params_used.json").read_text(encoding="utf-8"))
    for key in (
        "rdkit_version",
        "meeko_version",
        "prolif_version",
        "vina_version",
        "estimator",
        "estimator_scope",
        "n_ligands_input",
        "n_ligands_effective",
    ):
        assert key in params and params[key] not in (None, ""), key

    payload = {
        "scope": (
            "Real deterministic AutoDock Vina docking on a compact 4ASD pocket slice, ProLIF 2.2.3 "
            "true chemical H-bond atom-pair parity (ASP1046:N-O3, CYS919:N-N4, GLU885:OE2-N2), "
            "plus strict in-place symmetry-aware heavy-atom RMSD parity (0.538 A) and +9 A negative control."
        ),
        "checks": [
            f"vina_rows={len(scores)}, modes={int(scores.loc[0, 'mode_count'])}, affinity={float(scores.loc[0, 'best_affinity_kcal_mol']):.3f}",
            "docking_scores_nonempty=true",
            f"in_place_symmetry_rmsd_4asd={rmsd:.3f}",
            f"shift_plus_9A_rmsd={shifted_rmsd:.3f}",
            f"prolif_4asd_true_hbonds={n_hb_4asd} ({hb_pairs_4asd})",
            "true_hbond_and_polar_contact_columns_present=true",
            "params_used_versions_estimator_complete=true",
        ],
        "environment": {"python_version": sys.version.splitlines()[0]},
    }
    _write_json(payload, out_dir / "checks.json")


if __name__ == "__main__":
    main()
