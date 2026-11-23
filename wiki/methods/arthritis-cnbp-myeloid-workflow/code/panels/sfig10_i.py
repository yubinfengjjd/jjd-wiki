"""Atomic panel entrypoint for sfig10/I (Supp. Fig. 10I).

Delegates rendering to workflow figure composer `code/figures/compose_sfig10.R` using Rscript.
Input tables: runs/step02_clustering_annotation/mouse_ra_deg.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig10.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
