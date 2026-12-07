"""Standalone CLI entry for Research-Wiki template `docking-3d-2d-panel`."""
from __future__ import annotations

import argparse
import importlib.util
import json
import os
import sys
from pathlib import Path
from uuid import uuid4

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
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd


def _load_panel_module(target: Path):
    name = "docking_panel_" + uuid4().hex
    pkg_spec = importlib.util.spec_from_file_location(
        name, target / "code/__init__.py", submodule_search_locations=[str(target / "code")]
    )
    pkg = importlib.util.module_from_spec(pkg_spec)
    sys.modules[name] = pkg
    pkg_spec.loader.exec_module(pkg)

    panel_spec = importlib.util.spec_from_file_location(name + ".panel", target / "code/panel.py")
    panel = importlib.util.module_from_spec(panel_spec)
    sys.modules[name + ".panel"] = panel
    panel_spec.loader.exec_module(panel)
    return panel


def main() -> int:
    parser = argparse.ArgumentParser(description="Render 3D PyMOL + 2D ProLIF docking composite panel.")
    parser.add_argument("--data", type=Path, required=True, help="Directory containing docking-affinity-poses.csv")
    parser.add_argument("--out", type=Path, required=True, help="Output directory for figure.{png,pdf,svg} and params_used.json")
    parser.add_argument("--style", type=Path, default=None, help="Optional JSON style overrides")
    args = parser.parse_args()

    target = Path(__file__).resolve().parents[1]
    spec = json.loads((target / "spec.json").read_text(encoding="utf-8"))
    style = dict(spec["style"])
    if args.style is not None:
        overrides = json.loads(args.style.read_text(encoding="utf-8"))
        if not isinstance(overrides, dict):
            raise ValueError("--style must be a JSON object")
        unknown = set(overrides.keys()) - set(spec["style"].keys())
        if unknown:
            raise ValueError(f"Unknown style override keys: {', '.join(sorted(unknown))}")
        style.update(overrides)

    panel = _load_panel_module(target)
    clean_style = panel.validate_style(style)

    tables = {}
    for key, tdef in spec["tables"].items():
        fname = f"{tdef['interface']}.csv" if tdef.get("interface") else f"{key}.csv"
        csv_path = args.data / fname
        if not csv_path.is_file():
            raise FileNotFoundError(f"Required input table not found: {fname}")
        tables[key] = pd.read_csv(csv_path)

    records = panel.validate_and_normalize_table(tables["docking_poses"], args.data.resolve(), clean_style)
    _, _, width_in, height_in = panel.compute_canvas_size(len(records), clean_style)

    matplotlib.rcParams.update({
        "pdf.fonttype": 42,
        "svg.fonttype": "none",
        "font.family": clean_style["font_family"],
    })
    fig = plt.figure(figsize=(width_in, height_in), dpi=int(clean_style["dpi"]), facecolor="white")
    args.out.mkdir(parents=True, exist_ok=True)
    params_used = panel.draw(
        fig,
        [0.0, 0.0, 1.0, 1.0],
        tables,
        clean_style,
        data_dir=args.data.resolve(),
        out_dir=args.out.resolve(),
    )

    for ext in ("png", "pdf", "svg"):
        fig.savefig(
            args.out / f"figure.{ext}",
            format=ext,
            dpi=int(clean_style["dpi"]),
            facecolor="white",
        )
    plt.close(fig)

    # Normalize trailing spaces emitted by Matplotlib SVG path serializer so git diff --check stays exit 0
    svg_path = args.out / "figure.svg"
    svg_raw = svg_path.read_text(encoding="utf-8")
    svg_clean = "\n".join(line.rstrip(" \t") for line in svg_raw.splitlines()) + "\n"
    svg_path.write_text(svg_clean, encoding="utf-8", newline="\n")

    (args.out / "params_used.json").write_text(
        json.dumps(params_used, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
