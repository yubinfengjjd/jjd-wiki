"""Atomic panel entrypoint for fig06/Q (Fig. 6Q).

Delegates rendering to workflow figure composer `code/figures/compose_fig06.R` using Rscript.
Input tables: runs/step09_bulk_clinical_glm/bulk_GSE225731_clinical.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_fig06.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
