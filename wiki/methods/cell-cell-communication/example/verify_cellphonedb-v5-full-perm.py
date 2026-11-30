import argparse
import json
import os
from pathlib import Path
import sys
import tempfile

import pandas as pd

parser = argparse.ArgumentParser()
parser.add_argument("--code", required=True)
parser.add_argument("--example", required=True)
parser.add_argument("--out", required=True)
args = parser.parse_args()
sys.path.insert(0, args.code)
from cellphonedb_v5_full_perm import run_cellphonedb_v5_full_perm

cpdb_zip = os.environ.get("RWIKI_CELLPHONEDB_DB")
if not cpdb_zip or not Path(cpdb_zip).is_file():
    raise FileNotFoundError("Set RWIKI_CELLPHONEDB_DB to the official CellPhoneDB v5 ZIP")

# Minimal synthetic 20-cell x 12-gene Ensembl fixture (known human L-R pairs: VEGFA/KDR, TGFB1/TGFBR1, MIF/CD74, FN1/ITGB1)
genes = [
    "ENSG00000112715", "ENSG00000128052", "ENSG00000105329", "ENSG00000106799",
    "ENSG00000240972", "ENSG00000019582", "ENSG00000115414", "ENSG00000150093",
    "ENSG00000108821", "ENSG00000026508", "ENSG00000168961", "ENSG00000135077",
]
cells = [f"SYN_C{i:02d}" for i in range(1, 21)]
mat = {c: [5.0 if (i < 10 and g_idx % 2 == 0) else (5.0 if (i >= 10 and g_idx % 2 == 1) else 0.1)
           for g_idx in range(len(genes))] for i, c in enumerate(cells)}
counts_df = pd.DataFrame(mat, index=genes)
counts_df.index.name = "Gene"
meta_df = pd.DataFrame({"Cell": cells, "cell_type": ["Fib"]*10 + ["EC"]*10})

with tempfile.TemporaryDirectory() as td:
    cf = os.path.join(td, "counts.txt")
    mf = os.path.join(td, "meta.txt")
    od = os.path.join(td, "out")
    counts_df.to_csv(cf, sep="\t")
    meta_df.to_csv(mf, sep="\t", index=False)
    res = run_cellphonedb_v5_full_perm(cf, mf, cpdb_zip, od, counts_data="ensembl", iterations=100, threshold=0.1, threads=1, seed=42)
    for fn in ("pvalues.txt", "means.txt", "significant_means.txt", "interaction_counts.tsv"):
        assert os.path.exists(os.path.join(od, fn)), f"Missing {fn}"
    assert list(res["interaction_counts"].columns) == ["source", "target", "count"]
    print(f"VERIFY_PASS cellphonedb_v5_full_perm pairs={len(res['interaction_counts'])} raw_rows={len(res['pvalues'])}")

Path(args.out, "checks.json").write_text('{"scope": "合成夹具与本地官方数据库", "checks": ["官方数据库与合成表达数据，检查三张原表及成对互作计数"]}', encoding="utf-8")
