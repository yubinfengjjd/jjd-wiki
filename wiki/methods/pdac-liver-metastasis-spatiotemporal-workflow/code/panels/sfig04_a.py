"""Atomic panel entrypoint for sfig04/A (Supp. Fig. 4A).

Delegates rendering to workflow figure module `code/figures/sfig01_to_08.py` using PAPER_ROOT.
Input tables: runs/step03_spatial_rctd_misty_nmf/livermet_GSM8452857/misty_importances.csv, runs/step03_spatial_rctd_misty_nmf/primary_GSM7498817/misty_importances.csv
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
