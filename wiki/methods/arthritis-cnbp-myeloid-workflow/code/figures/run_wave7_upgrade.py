#!/usr/bin/env python
"""Serial runner for Paper #4 Wave 7 v5.9 Micro-Fidelity Upgrades (Fig 1, 2, 3, 5, 7, SFig 6, SFig 12)."""
import os
import subprocess
import sys

BASE = r"E:\research-wiki-env\sources\papers\pmc13169754"
RSCRIPT = r"D:\R-4.5.0\bin\Rscript.exe"
PY = r"E:\research-wiki-env\bio-python\Scripts\python.exe"

env = os.environ.copy()
env["PYTHONNOUSERSITE"] = "1"
env["TMP"] = r"E:\research-wiki-env\tmp"
env["TEMP"] = r"E:\research-wiki-env\tmp"
env["MPLCONFIGDIR"] = r"E:\research-wiki-env\tmp\mpl"
env["R_LIBS_USER"] = "E:/research-wiki-env/R-lib/figureya"

TARGETS = [
    ("fig01", "Fig1.png", "compose_fig01.R"),
    ("fig02", "Fig2.png", "compose_fig02.R"),
    ("fig03", "Fig3.png", "compose_fig03.R"),
    ("fig05", "Fig5.png", "compose_fig05.R"),
    ("fig07", "Fig7.png", "compose_fig07.R"),
    ("sfig06", "SFig6.png", "compose_sfig06.R"),
    ("sfig12", "SFig12.png", "compose_sfig12.R"),
]

sel = set(sys.argv[1:])
failed = []

for slug, off_name, r_name in TARGETS:
    if sel and slug not in sel:
        continue
    r_script = os.path.join(BASE, "src", "figures", r_name)
    print(f"\n================ Rendering {slug} ================", flush=True)
    res = subprocess.run([RSCRIPT, r_script], env=env, text=True)
    if res.returncode != 0:
        print(f"[FAIL] {slug} R rendering exited {res.returncode}", flush=True)
        failed.append(slug)
        continue
    sbs_script = os.path.join(BASE, "src", "figures", "make_side_by_side.py")
    off_png = os.path.join(BASE, "intake", "figures_official", off_name)
    rep_png = os.path.join(BASE, "review", f"{slug}_replica.png")
    out_sbs = os.path.join(BASE, "review", "compare", f"{slug}_side_by_side.png")
    res2 = subprocess.run([PY, sbs_script, "--official", off_png, "--replica", rep_png, "--out", out_sbs], env=env, text=True)
    if res2.returncode != 0:
        print(f"[FAIL] {slug} side-by-side exited {res2.returncode}", flush=True)
        failed.append(slug)

if failed:
    print(f"\nFAILED TARGETS: {failed}", flush=True)
    sys.exit(1)
print("\nALL WAVE 7 FIGURES RENDERED & COMPARED SUCCESSFULLY.", flush=True)
