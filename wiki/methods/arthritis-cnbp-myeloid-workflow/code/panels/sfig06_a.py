"""Atomic panel entrypoint for sfig06/A (Supp. Fig. 6A).

Delegates rendering to workflow figure composer `code/figures/compose_sfig06.R` using Rscript.
Input tables: runs/step02_clustering_annotation/synovium_myeloid_umap.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig06.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
