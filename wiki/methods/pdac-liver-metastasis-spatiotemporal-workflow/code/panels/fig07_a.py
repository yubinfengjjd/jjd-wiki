"""Atomic panel entrypoint for fig07/A (Fig. 7A).

Delegates rendering to workflow figure module `code/figures/fig07_metabolism_drug_sensitivity.py` using PAPER_ROOT.
Input tables: runs/step06_python_specialized_algos/scfea_flux.csv, runs/step06_python_specialized_algos/scfea_balance.csv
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
