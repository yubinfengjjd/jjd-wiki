#!/usr/bin/env python
"""Serial runner for Paper #4 Wave 4 (Supplementary Figures S1-S7) + side-by-side comparisons."""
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

figs = sys.argv[1:] if len(sys.argv) > 1 else ["1", "2", "3", "4", "5", "6", "7"]
failed = []

for f in figs:
    fnum = f"{int(f):02d}"
    r_script = os.path.join(BASE, "src", "figures", f"compose_sfig{fnum}.R")
    print(f"\n================ Rendering Supp Figure S{int(f)} (Wave 4) ================", flush=True)
    res = subprocess.run([RSCRIPT, r_script], env=env, text=True)
    if res.returncode != 0:
        print(f"[FAIL] Supp Figure S{int(f)} R rendering exited {res.returncode}", flush=True)
        failed.append(f)
        continue
    sbs_script = os.path.join(BASE, "src", "figures", "make_side_by_side.py")
    off_png = os.path.join(BASE, "intake", "figures_official", f"SFig{int(f)}.png")
    rep_png = os.path.join(BASE, "review", f"sfig{fnum}_replica.png")
    out_sbs = os.path.join(BASE, "review", "compare", f"sfig{fnum}_side_by_side.png")
    res2 = subprocess.run([PY, sbs_script, "--official", off_png, "--replica", rep_png, "--out", out_sbs], env=env, text=True)
    if res2.returncode != 0:
        print(f"[FAIL] Supp Figure S{int(f)} side-by-side exited {res2.returncode}", flush=True)
        failed.append(f)

if failed:
    print(f"\nFAILED SUPP FIGURES: {failed}", flush=True)
    sys.exit(1)
print("\nALL REQUESTED WAVE 4 SUPPLEMENTARY FIGURES RENDERED & COMPARED SUCCESSFULLY.", flush=True)
