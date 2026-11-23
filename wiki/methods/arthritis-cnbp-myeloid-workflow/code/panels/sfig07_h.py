"""Atomic panel entrypoint for sfig07/H (Supp. Fig. 7H).

Delegates rendering to workflow figure composer `code/figures/compose_sfig07.R` using Rscript.
Input tables: runs/step08_spatial_spottedpy/all_slides_spottedpy_distances.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig07.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
