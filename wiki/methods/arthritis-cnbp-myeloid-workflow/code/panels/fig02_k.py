"""Atomic panel entrypoint for fig02/K (Fig. 2K).

Delegates rendering to workflow figure composer `code/figures/compose_fig02.R` using Rscript.
Input tables: runs/step05_tf_regulon/pb_myeloid_tf_mean_by_subtype.csv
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
