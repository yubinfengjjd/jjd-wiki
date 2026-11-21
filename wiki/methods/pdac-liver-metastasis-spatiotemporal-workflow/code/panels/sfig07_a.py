"""Atomic panel entrypoint for sfig07/A (Supp. Fig. 7A).

Delegates rendering to workflow figure module `code/figures/sfig01_to_08.py` using PAPER_ROOT.
Input tables: runs/step01_scrna_core/dorothea_viper_tf.csv, runs/step02_malignant_trajectory_bulk/tcga_paad_gsva_clinical.csv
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
