"""Atomic panel entrypoint for fig06/D (Fig. 6D).

Delegates rendering to workflow figure module `code/figures/fig06_yy1_regulatory_circuitry.py` using PAPER_ROOT.
Input tables: runs/step02_malignant_trajectory_bulk/progeny_malignant_cells.csv
"""
import os, pathlib, subprocess, sys

def main():
    paper_root = os.environ.get("PAPER_ROOT", "")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "fig06_yy1_regulatory_circuitry.py"
    env = dict(os.environ)
    if paper_root:
        env["PAPER_ROOT"] = paper_root
    subprocess.run([sys.executable, str(fig_script)], env=env, check=True)

if __name__ == "__main__":
    main()
