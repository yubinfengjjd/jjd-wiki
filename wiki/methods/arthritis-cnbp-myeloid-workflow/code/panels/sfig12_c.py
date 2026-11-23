"""Atomic panel entrypoint for sfig12/C (Supp. Fig. 12C).

Delegates rendering to workflow figure composer `code/figures/compose_sfig12.R` using Rscript.
Input tables: runs/step02_clustering_annotation/synovium_tnk_deg.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig12.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
