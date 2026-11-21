"""Atomic panel entrypoint for fig07/E (Fig. 7E).

Delegates rendering to workflow figure module `code/figures/fig07_metabolism_drug_sensitivity.py` using PAPER_ROOT.
Input tables: runs/step05_r_specialized_algos/beyondcell_top20_cell_scores.csv
"""
import os, pathlib, subprocess, sys

def main():
    paper_root = os.environ.get("PAPER_ROOT", "")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "fig07_metabolism_drug_sensitivity.py"
    env = dict(os.environ)
    if paper_root:
        env["PAPER_ROOT"] = paper_root
    subprocess.run([sys.executable, str(fig_script)], env=env, check=True)

if __name__ == "__main__":
    main()
