"""Atomic panel entrypoint for sfig05/D (Supp. Fig. 5D).

Delegates rendering to workflow figure composer `code/figures/compose_sfig05.R` using Rscript.
Input tables: runs/step04_aucell_gsea_roc/pb_myeloid_aucell_scores.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig05.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
