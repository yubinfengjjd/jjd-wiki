"""Atomic panel entrypoint for sfig05/H (Supp. Fig. 5H)."""
import os, pathlib, subprocess, sys

def main():
    fig_script = pathlib.Path(__file__).resolve().parents[1] / "figures" / "sfig01_to_08.py"
    subprocess.run([sys.executable, str(fig_script)], env=dict(os.environ), check=True)

if __name__ == "__main__":
    main()
