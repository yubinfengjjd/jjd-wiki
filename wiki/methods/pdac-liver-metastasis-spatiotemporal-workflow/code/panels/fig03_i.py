"""Atomic panel entrypoint for fig03/I (Fig. 3I).

Delegates rendering to workflow figure module `code/figures/fig03_spatial_niches.py` using PAPER_ROOT.
Input tables: runs/step03_spatial_rctd_misty_nmf/livermet_GSM8452857/nmf_celltype_factors.csv
"""
import os, pathlib, subprocess, sys

def main():
    paper_root = os.environ.get("PAPER_ROOT", "")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "fig03_spatial_niches.py"
    env = dict(os.environ)
    if paper_root:
        env["PAPER_ROOT"] = paper_root
    subprocess.run([sys.executable, str(fig_script)], env=env, check=True)

if __name__ == "__main__":
    main()
