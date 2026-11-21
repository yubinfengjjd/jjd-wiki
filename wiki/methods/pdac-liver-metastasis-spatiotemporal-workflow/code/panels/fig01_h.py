"""Atomic panel entrypoint for fig01/H (Fig. 1H).

Delegates rendering to workflow figure module `code/figures/fig01_scrna_atlas.py` using PAPER_ROOT.
Input tables: runs/step02_malignant_trajectory_bulk/epithelial_malignancy_umap.csv
"""
import os, pathlib, subprocess, sys

def main():
    paper_root = os.environ.get("PAPER_ROOT", "")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "fig01_scrna_atlas.py"
    env = dict(os.environ)
    if paper_root:
        env["PAPER_ROOT"] = paper_root
    subprocess.run([sys.executable, str(fig_script)], env=env, check=True)

if __name__ == "__main__":
    main()
