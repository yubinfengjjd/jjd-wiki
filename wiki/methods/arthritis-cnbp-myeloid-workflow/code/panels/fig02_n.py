"""Atomic panel entrypoint for fig02/N (Fig. 2N).

Delegates rendering to workflow figure composer `code/figures/compose_fig02.R` using Rscript.
Input tables: runs/step09_bulk_clinical_glm/pb_cnbp_risk_genes_upset.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_fig02.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
