"""Atomic panel entrypoint for sfig13/A (Supp. Fig. 13A).

Delegates rendering to workflow figure composer `code/figures/compose_sfig13.R` using Rscript.
Input tables: runs/step08_spatial_spottedpy/GSM7146857_spatial_enriched.csv, runs/step08_spatial_spottedpy/GSM7146858_spatial_enriched.csv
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
