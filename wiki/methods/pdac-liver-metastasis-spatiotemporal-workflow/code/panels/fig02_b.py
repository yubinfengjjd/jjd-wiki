"""Atomic panel entrypoint for fig02/B (Fig. 2B).

Delegates rendering to workflow figure module `code/figures/fig02_malignant_evolution.py` using PAPER_ROOT.
Input tables: runs/step02_malignant_trajectory_bulk/malignant_trajectory_meta.csv, runs/step02_malignant_trajectory_bulk/vector_umap_flow_grid.csv
"""
import os, pathlib, subprocess, sys

def main():
    paper_root = os.environ.get("PAPER_ROOT", "")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "fig02_malignant_evolution.py"
    env = dict(os.environ)
    if paper_root:
        env["PAPER_ROOT"] = paper_root
    subprocess.run([sys.executable, str(fig_script)], env=env, check=True)

if __name__ == "__main__":
    main()
