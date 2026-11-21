"""Atomic panel entrypoint for sfig08/A (Supp. Fig. 8A).

Delegates rendering to workflow figure module `code/figures/sfig01_to_08.py` using PAPER_ROOT.
Input tables: runs/step05_r_specialized_algos/beyondcell_lmic_diff_drugs.csv, runs/step02_malignant_trajectory_bulk/malignant_trajectory_meta.csv
"""
import os, pathlib, subprocess, sys

def main():
    paper_root = os.environ.get("PAPER_ROOT", "")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "sfig01_to_08.py"
    env = dict(os.environ)
    if paper_root:
        env["PAPER_ROOT"] = paper_root
    subprocess.run([sys.executable, str(fig_script)], env=env, check=True)

if __name__ == "__main__":
    main()
