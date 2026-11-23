"""Atomic panel entrypoint for fig05/A (Fig. 5A).

Delegates rendering to workflow figure composer `code/figures/compose_fig05.R` using Rscript.
Input tables: runs/step02_clustering_annotation/synovium_myeloid_umap.csv, runs/step04_aucell_gsea_roc/synovium_myeloid_aucell_scores.csv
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
