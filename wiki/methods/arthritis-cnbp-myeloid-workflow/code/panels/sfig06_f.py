"""Atomic panel entrypoint for sfig06/F (Supp. Fig. 6F).

Delegates rendering to workflow figure composer `code/figures/compose_sfig06.R` using Rscript.
Input tables: runs/step04_aucell_gsea_roc/synovium_myeloid_aucell_scores.csv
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
