import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qa_utils import compose_figure
if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    compose_figure(root, "fig01", dpi_full=600)
