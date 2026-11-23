"""Atomic panel entrypoint for sfig12/D (Supp. Fig. 12D).

Delegates rendering to workflow figure composer `code/figures/compose_sfig12.R` using Rscript.
Input tables: runs/step03_proportion_roe/synovium_tnk_roe.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig12.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
