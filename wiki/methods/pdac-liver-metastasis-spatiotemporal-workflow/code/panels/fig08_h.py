"""Atomic panel entrypoint for fig08/H (Fig. 8H).

Delegates rendering to workflow figure module `code/figures/fig08_clinical_validation.py` using PAPER_ROOT.
Input tables: runs/step02_malignant_trajectory_bulk/tcga_paad_gsva_clinical.csv
"""
import os, pathlib, subprocess, sys

def main():
    paper_root = os.environ.get("PAPER_ROOT", "")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "fig08_clinical_validation.py"
    env = dict(os.environ)
    if paper_root:
        env["PAPER_ROOT"] = paper_root
    subprocess.run([sys.executable, str(fig_script)], env=env, check=True)

if __name__ == "__main__":
    main()
