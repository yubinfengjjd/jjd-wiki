import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qa_utils import compose_figure, rebuild_unified_source
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if __name__ == "__main__":
    compose_figure(ROOT, "sfig06")
    rebuild_unified_source(ROOT)
