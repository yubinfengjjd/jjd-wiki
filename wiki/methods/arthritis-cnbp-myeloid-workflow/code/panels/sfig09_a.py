"""Atomic panel entrypoint for sfig09/A (Supp. Fig. 9A).

Delegates rendering to workflow figure composer `code/figures/compose_sfig09.R` using Rscript.
Input tables: runs/step09_bulk_clinical_glm/bulk_GSE225731_multivariable_lm.csv
"""
import os
import pathlib
import subprocess


def main() -> None:
    rscript = os.environ.get("RSCRIPT_EXE", "Rscript")
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "compose_sfig09.R"
    env = dict(os.environ)
    subprocess.run([rscript, str(fig_script)], env=env, check=True)


if __name__ == "__main__":
    main()
