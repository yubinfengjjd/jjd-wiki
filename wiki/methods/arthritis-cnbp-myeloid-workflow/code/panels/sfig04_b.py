"""Atomic panel entrypoint for sfig04/B (Supp. Fig. 4B).

Delegates rendering to workflow figure composer `code/figures/compose_sfig04.R` using Rscript.
Input tables: runs/step04_aucell_gsea_roc/pb_lodo_pr_curves.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig04.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
