"""Verification driver for cell2location-nb-spatial-deconv (CPU-bounded tiny synthetic fixture)."""

import argparse
import json
from pathlib import Path
import sys
import warnings

import anndata as ad
import numpy as np
import pandas as pd

warnings.filterwarnings("ignore")

parser = argparse.ArgumentParser()
parser.add_argument("--code", required=True)
parser.add_argument("--example", required=True)
parser.add_argument("--out", required=True)
args = parser.parse_args()

out_dir = Path(args.out)
out_dir.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, args.code)

from cell2location_nb_spatial_deconv import run_cell2location_nb_spatial_deconv

rng = np.random.default_rng(2026)

# Tiny bounded CPU fixture: 45 reference cells (3 types x 15) x 40 genes, 20 spatial spots
n_genes = 40
genes = [f"GENE_{i:02d}" for i in range(n_genes)]
cell_types = ["Myeloid"] * 15 + ["NK_Cell"] * 15 + ["Fibroblast"] * 15

ref_counts = rng.poisson(lam=2.0, size=(45, n_genes)).astype(np.int32)
ref_counts[0:15, 0:12] += rng.poisson(lam=18.0, size=(15, 12))
ref_counts[15:30, 12:24] += rng.poisson(lam=18.0, size=(15, 12))
ref_counts[30:45, 24:36] += rng.poisson(lam=18.0, size=(15, 12))

ref_adata = ad.AnnData(
    X=ref_counts,
    obs=pd.DataFrame({"cell_type": cell_types}, index=[f"REF_{i:02d}" for i in range(45)]),
    var=pd.DataFrame(index=genes),
)

# 20 spatial spots with mixed counts
st_counts = rng.poisson(lam=4.0, size=(20, n_genes)).astype(np.int32)
st_counts[0:10, 0:12] += rng.poisson(lam=25.0, size=(10, 12))
st_counts[10:20, 12:24] += rng.poisson(lam=25.0, size=(10, 12))
st_adata = ad.AnnData(
    X=st_counts,
    obs=pd.DataFrame({"slice_id": ["SLICE1"] * 20}, index=[f"SPOT_{i:02d}" for i in range(20)]),
    var=pd.DataFrame(index=genes),
)

# 1) Guardrail check: log-normalized float counts must raise ValueError
ref_float = ref_adata.copy()
ref_float.X = np.log1p(ref_float.X.astype(np.float32))
float_rejected = False
try:
    run_cell2location_nb_spatial_deconv(
        ref_float, st_adata, ref_max_epochs=2, spatial_max_epochs=2, accelerator="cpu", num_threads=2
    )
except ValueError as exc:
    float_rejected = "non-integer" in str(exc)
assert float_rejected, "Expected ValueError when passing non-integer log-normalized counts"

# 2) Explicit CPU-bounded small-fixture run (production defaults stay 250 / 3000 / 1000)
res = run_cell2location_nb_spatial_deconv(
    ref_adata=ref_adata,
    st_adata=st_adata,
    labels_key="cell_type",
    ref_max_epochs=3,
    spatial_max_epochs=5,
    n_cells_per_location=10.0,
    detection_alpha=20.0,
    ref_batch_size=45,
    num_samples=10,
    posterior_batch_size=20,
    accelerator="cpu",
    num_threads=2,
    seed=42,
)

q05 = res["q05_abundance"]
p = res["params_used"]

assert q05.shape == (20, 3)
assert np.all(np.isfinite(q05.to_numpy()))
assert np.all(q05.to_numpy() >= 0.0)
assert set(q05.columns) == {"Myeloid", "NK_Cell", "Fibroblast"}
assert p["accelerator"] == "cpu"
assert p["num_threads"] == 2
assert p["num_samples"] == 10
assert p["elapsed_sec"] > 0

q05.to_csv(out_dir / "q05_abundance.csv")
(out_dir / "params_used.json").write_text(json.dumps(p, indent=2), encoding="utf-8")

checks = {
    "scope": "CPU-bounded synthetic fixture (45 ref cells x 40 genes x 20 spots, explicit ref_max_epochs=3, spatial_max_epochs=5, num_samples=10, num_threads=2, accelerator=cpu); verified native cell2location RegressionModel + Cell2location NB deconvolution and non-integer count rejection.",
    "checks": [
        f"q05_shape={list(q05.shape)}, non_negative_finite=true",
        f"non_integer_log_counts_rejected=true",
        f"cpu_elapsed_sec={p['elapsed_sec']} (ref={p['ref_train_sec']}s, spatial={p['spatial_train_sec']}s)",
        f"versions=cell2location:{p['cell2location_version']}, scvi:{p['scvi_version']}, torch:{p['torch_version']}",
    ],
}
(out_dir / "checks.json").write_text(json.dumps(checks, indent=2), encoding="utf-8")
print(f"VERIFY_PASS cell2location_nb_spatial_deconv elapsed_sec={p['elapsed_sec']} shape={q05.shape}")
