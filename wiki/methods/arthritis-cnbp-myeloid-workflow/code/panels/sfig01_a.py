"""Atomic panel entrypoint for sfig01/A (Supp. Fig. 1A).

Delegates rendering to workflow figure composer `code/figures/compose_sfig01.R` using Rscript.
Input tables: runs/step01_qc_harmony/pb_lisi.csv, runs/step01_qc_harmony/synovium_lisi.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig01.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
