"""Atomic panel entrypoint for fig07/J (Fig. 7J).

Delegates rendering to workflow figure composer `code/figures/compose_fig07.R` using Rscript.
Input tables: runs/step07_cellchat/cellchat_net_count.csv, runs/step07_cellchat/cellchat_net_weight.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_fig07.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
