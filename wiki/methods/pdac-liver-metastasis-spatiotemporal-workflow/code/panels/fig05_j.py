"""Atomic panel entrypoint for fig05/J (Fig. 5J).

Delegates rendering to workflow figure module `code/figures/fig05_sema3a_nrp1_crosstalk.py` using PAPER_ROOT.
Input tables: runs/step03_spatial_rctd_misty_nmf/livermet_GSM8452857/spatial_sema3a_nrp1.csv
"""
import os, pathlib, subprocess, sys

def main():
    paper_root = os.environ.get("PAPER_ROOT", "")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "fig05_sema3a_nrp1_crosstalk.py"
    env = dict(os.environ)
    if paper_root:
        env["PAPER_ROOT"] = paper_root
    subprocess.run([sys.executable, str(fig_script)], env=env, check=True)

if __name__ == "__main__":
    main()
