"""Atomic panel entrypoint for sfig08/C (Supp. Fig. 8C).

Delegates rendering to workflow figure composer `code/figures/compose_sfig08.R` using Rscript.
Input tables: runs/step05_tf_regulon/synovium_myc_znf513_metabolism_cells.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig08.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
