"""Atomic panel entrypoint for sfig13/C (Supp. Fig. 13C).

Delegates rendering to workflow figure composer `code/figures/compose_sfig13.R` using Rscript.
Input tables: runs/step08_spatial_spottedpy/anxa1_fpr3_permutation_1000.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig13.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
