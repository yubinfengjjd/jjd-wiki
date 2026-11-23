"""Atomic panel entrypoint for fig05/D (Fig. 5D).

Delegates rendering to workflow figure composer `code/figures/compose_fig05.R` using Rscript.
Input tables: runs/step05_tf_regulon/synovium_myc_znf513_metabolism_cells.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_fig05.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
