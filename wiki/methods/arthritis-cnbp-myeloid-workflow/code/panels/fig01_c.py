"""Atomic panel entrypoint for fig01/C (Fig. 1C).

Delegates rendering to workflow figure composer `code/figures/compose_fig01.R` using Rscript.
Input tables: runs/step01_qc_harmony/synovium_atlas_umap.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_fig01.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
