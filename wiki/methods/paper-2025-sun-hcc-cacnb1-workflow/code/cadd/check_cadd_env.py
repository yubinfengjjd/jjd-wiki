#!/usr/bin/env python3
"""Generate Gate 2 CADD isolated environment receipt with zero hardcoded paths."""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
import platform
import subprocess
import sys
from importlib import metadata
from pathlib import Path

PACKAGES = [
    ("rdkit", "rdkit"),
    ("openbabel", "openbabel.openbabel"),
    ("biopython", "Bio"),
    ("pdbfixer", "pdbfixer"),
    ("openmm", "openmm"),
    ("pymol-open-source", "pymol"),
    ("meeko", "meeko"),
    ("prolif", "prolif"),
    ("MDAnalysis", "MDAnalysis"),
    ("matplotlib", "matplotlib"),
    ("pillow", "PIL"),
    ("pandas", "pandas"),
    ("scipy", "scipy"),
    ("numpy", "numpy"),
    ("PyYAML", "yaml"),
    ("requests", "requests"),
    ("PyMuPDF", "fitz"),
]


def sha256_file(path: Path) -> str | None:
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.exists() else None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()

    env_root = Path(sys.executable).resolve().parent
    manifest_path = env_root / "cadd_env_manifest.json"
    scripts_dir = env_root / "Scripts"
    vina_exe = scripts_dir / "vina.exe"
    vsplit_exe = scripts_dir / "vina_split.exe"

    pkg_results: dict[str, dict[str, str | None]] = {}
    for dist_name, mod_name in PACKAGES:
        try:
            mod = __import__(mod_name, fromlist=["*"])
            try:
                ver = metadata.version(dist_name)
            except metadata.PackageNotFoundError:
                if dist_name == "openbabel":
                    ver = mod.OBReleaseVersion()
                elif dist_name == "pymol-open-source":
                    ver = str(mod.cmd.get_version()[0])
                else:
                    ver = getattr(mod, "__version__", "installed")
            pkg_results[dist_name] = {"status": "ok", "version": ver}
        except Exception as exc:
            pkg_results[dist_name] = {"status": "failed", "error": str(exc)}

    v_out = subprocess.run([str(vina_exe), "--version"], capture_output=True, text=True, check=False)
    vs_out = subprocess.run([str(vsplit_exe), "--version"], capture_output=True, text=True, check=False)
    env = os.environ.copy()
    env["QT_QPA_PLATFORM"] = "offscreen"
    pymol_out = subprocess.run(
        [sys.executable, "-m", "pymol", "-cq", "-d", "print('PYMOL_OFFSCREEN_OK')"],
        capture_output=True,
        text=True,
        env=env,
        check=False,
    )

    pymol_ok = pymol_out.returncode == 0 and "PYMOL_OFFSCREEN_OK" in pymol_out.stdout
    all_pkgs_ok = all(v["status"] == "ok" for v in pkg_results.values())
    vina_ok = v_out.returncode == 0 and "AutoDock Vina" in v_out.stdout

    receipt = {
        "schema_version": 1,
        "task": "2025-sun-hcc-cacnb1 / Gate 2 CADD Environment Receipt",
        "verified_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "manifest_present": manifest_path.exists(),
        "manifest_sha256": sha256_file(manifest_path),
        "python_version": platform.python_version(),
        "platform": platform.platform(),
        "env_isolation": "cadd-python isolated from bio-python, wiki-python, and R 4.5.0",
        "packages": pkg_results,
        "native_binaries": {
            "vina": {
                "binary_name": vina_exe.name,
                "version": v_out.stdout.strip(),
                "returncode": v_out.returncode,
                "sha256": sha256_file(vina_exe),
                "invocation_mode": "subprocess CLI with deterministic --seed 42 (no win-64 Python vina binding)",
            },
            "vina_split": {
                "binary_name": vsplit_exe.name,
                "version": vs_out.stdout.strip(),
                "returncode": vs_out.returncode,
                "sha256": sha256_file(vsplit_exe),
            },
        },
        "pymol_offscreen_check": {
            "qt_qpa_platform": "offscreen",
            "returncode": pymol_out.returncode,
            "stdout": pymol_out.stdout.strip(),
            "passed": pymol_ok,
        },
        "tool_substitutions_and_boundaries": {
            "chem3d_pro_replacement": "RDKit ETKDGv3(randomSeed=42) + MMFF94 (UFF fallback) + Meeko mk_prepare_ligand",
            "ligplot_and_plip_replacement": "ProLIF 2.2.3 + exact 3D geometry validator (H-bond D-A <= 3.5 A, hydrophobic <= 4.0 A, salt bridge/pi-stacking)",
            "pymol_renderer": "pymol-open-source 3.1.0 headless via QT_QPA_PLATFORM=offscreen",
            "fpocket_status": "fpocket.exe not installed on Windows host; pocket anchoring uses 7VFS CACNB1 SH3-GK/AID structural groove + geometric cavity check + AF-Q02641-F1 pLDDT",
            "vina_python_binding_status": "Unavailable on win-64; mitigated via official AutoDock Vina v1.2.7 native Windows CLI binary",
        },
        "overall_status": "PASS" if (all_pkgs_ok and vina_ok and pymol_ok) else "FAIL",
    }

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(receipt, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"STATUS={receipt['overall_status']} PKGS_OK={all_pkgs_ok} VINA={v_out.stdout.strip()} PYMOL={pymol_ok}")
    return 0 if receipt["overall_status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
