"""Atomic panel entrypoint for sfig02/G (Supp. Fig. 2G).

Delegates rendering to workflow figure composer `code/figures/compose_sfig02.R` using Rscript.
Input tables: runs/step02_clustering_annotation/pb_myeloid_similarity_dist.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig02.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
