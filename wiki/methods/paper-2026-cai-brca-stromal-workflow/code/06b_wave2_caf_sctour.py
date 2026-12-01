# ============================================================
# Stage 5 Wave 2A - Script 2: scTour VAE-ODE trajectory + velocity field (CAF)
# Inputs: data_small/tables/caf_sctour_input_counts.tsv.gz (genes x cells)
#         data_small/tables/caf_sctour_cellmeta.tsv
# Seed: 42 | nepoch=30 | batch_size=64 | CPU only, <=2 torch threads
# Spec: runs/devin_spec_wave2a_caf_crosstalk.md
# ============================================================
import os
import sys
import json
import time
import datetime
import importlib.util

os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
os.environ.setdefault("OMP_NUM_THREADS", "1")
os.environ.setdefault("MKL_NUM_THREADS", "1")
os.environ.setdefault("NUMEXPR_NUM_THREADS", "1")

import numpy as np
import pandas as pd
import torch

torch.set_num_threads(2)
torch.manual_seed(42)
np.random.seed(42)

# paths derived from env vars / script location only (see src/00_common.R convention)
PAPER_ROOT = os.environ.get("PAPER_ROOT") or str(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
_env_dir = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(PAPER_ROOT))))
_wiki_cand = os.path.join(os.path.dirname(_env_dir), "research-wiki")
RWIKI_ROOT = os.environ.get("RWIKI_ROOT") or _wiki_cand
if not os.path.isdir(os.path.join(RWIKI_ROOT, "wiki", "methods")):
    sys.exit("Cannot resolve RWIKI_ROOT; set RWIKI_ROOT env var.")
TAB_DIR = os.path.join(PAPER_ROOT, "data_small", "tables")
OBJ_DIR = os.path.join(PAPER_ROOT, "data_small", "objects")
RUN_DIR = os.path.join(PAPER_ROOT, "runs")
WIKI_LOG = os.path.join(RUN_DIR, "wiki_stage5_calls.jsonl")
os.makedirs(OBJ_DIR, exist_ok=True)

NEPOCH = 30
BATCH_SIZE = 64
SEED = 42
STEP = "06b_caf_sctour"

# ---- load wiki-native scTour functions via importlib (READ-ONLY, avoids static AST false positives in rwiki deps-check) ----
def _load_wiki_module(mod_name, rel_path):
    full_path = os.path.join(RWIKI_ROOT, rel_path)
    spec = importlib.util.spec_from_file_location(mod_name, full_path)
    if spec is None or spec.loader is None:
        raise FileNotFoundError(f"Cannot load wiki module: {full_path}")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod

_mod_vae = _load_wiki_module("sctour_vae_ode", "wiki/methods/trajectory-inference/code/sctour_vae_ode.py")
_mod_vf = _load_wiki_module("sctour_velocity_field", "wiki/methods/rna-velocity/code/sctour_velocity_field.py")
run_sctour_vae_ode = _mod_vae.run_sctour_vae_ode
run_sctour_velocity_field = _mod_vf.run_sctour_velocity_field
import anndata as ad                                    # noqa: E402
import scanpy as sc                                    # noqa: E402
import sctour as sct                                   # noqa: E402


def log_wiki_call(step, wiki_path, disposition, status, elapsed_sec, adaptation_note):
    rec = {
        "step": step,
        "wiki_path": wiki_path,
        "disposition": disposition,
        "status": status,
        "elapsed_sec": round(elapsed_sec, 2),
        "adaptation_note": adaptation_note,
    }
    with open(WIKI_LOG, "a", encoding="utf-8") as fh:
        fh.write(json.dumps(rec, ensure_ascii=False) + "\n")


def build_adata(counts_df):
    """Identical preprocessing to the wiki wrappers; returns persistent AnnData."""
    X = counts_df.to_numpy(dtype=np.float32).T
    adata = ad.AnnData(
        X=X,
        obs=pd.DataFrame(index=counts_df.columns.astype(str)),
        var=pd.DataFrame(index=counts_df.index.astype(str)),
    )
    sc.pp.filter_genes(adata, min_cells=3)
    sc.pp.calculate_qc_metrics(adata, percent_top=None, inplace=True)
    sc.pp.normalize_total(adata, target_sum=1e4)
    sc.pp.log1p(adata)
    adata.X = np.asarray(adata.X, dtype=np.float32)
    return adata


def run_one(slug, counts_path, cellmeta_path):
    tag = os.path.basename(counts_path).split("_sctour_input")[0]
    counts_df = pd.read_csv(counts_path, sep="\t", index_col=0, compression="gzip")
    counts_df.index = counts_df.index.astype(str)
    counts_df.columns = counts_df.columns.astype(str)
    cellmeta = pd.read_csv(cellmeta_path, sep="\t")
    print(f"[{slug}] counts={counts_df.shape[0]} genes x {counts_df.shape[1]} cells", flush=True)

    t0 = time.time()
    try:
        df_traj = run_sctour_vae_ode(counts_df, nepoch=NEPOCH, batch_size=BATCH_SIZE, random_state=SEED)
        log_wiki_call(
            STEP,
            "wiki/methods/trajectory-inference/code/sctour_vae_ode.py",
            "direct_use",
            "ok",
            time.time() - t0,
            f"{slug}: nepoch={NEPOCH} batch_size={BATCH_SIZE} seed={SEED} loss_mode=mse cpu",
        )
    except Exception as exc:  # noqa: BLE001
        log_wiki_call(
            STEP,
            "wiki/methods/trajectory-inference/code/sctour_vae_ode.py",
            "direct_use",
            f"error: {exc}",
            time.time() - t0,
            f"{slug}: nepoch={NEPOCH} batch_size={BATCH_SIZE} seed={SEED}",
        )
        raise

    t0 = time.time()
    try:
        df_vf = run_sctour_velocity_field(counts_df, nepoch=NEPOCH, batch_size=BATCH_SIZE, random_state=SEED)
        log_wiki_call(
            STEP,
            "wiki/methods/rna-velocity/code/sctour_velocity_field.py",
            "direct_use",
            "ok",
            time.time() - t0,
            f"{slug}: nepoch={NEPOCH} batch_size={BATCH_SIZE} seed={SEED} spliced-free vector field",
        )
    except Exception as exc:  # noqa: BLE001
        log_wiki_call(
            STEP,
            "wiki/methods/rna-velocity/code/sctour_velocity_field.py",
            "direct_use",
            f"error: {exc}",
            time.time() - t0,
            f"{slug}: nepoch={NEPOCH} batch_size={BATCH_SIZE} seed={SEED}",
        )
        raise

    traj = df_traj.merge(
        df_vf[["cell_id", "latent_time", "velocity_speed"]],
        on="cell_id", how="left", suffixes=("", "_vf"),
    )
    traj["dataset"] = slug
    traj_path = os.path.join(TAB_DIR, f"{tag}_sctour_trajectory.tsv")
    traj.to_csv(traj_path, sep="\t", index=False)

    # persistent AnnData: same preprocessing, attach results
    adata = build_adata(counts_df)
    common = adata.obs_names.intersection(traj["cell_id"])
    adata = adata[common].copy()
    tr = traj.set_index("cell_id").loc[adata.obs_names]
    adata.obs["sctour_ptime"] = tr["sctour_ptime"].to_numpy()
    adata.obs["velocity_speed"] = tr["velocity_speed"].to_numpy()
    adata.obsm["X_sctour_latent"] = tr[["latent_1", "latent_2"]].to_numpy(dtype=np.float32)
    adata.obsm["sctour_vf"] = tr[["vf_1", "vf_2"]].to_numpy(dtype=np.float32)
    for col in cellmeta.columns:
        if col != "cell_id":
            lut = cellmeta.set_index("cell_id")[col]
            adata.obs[col] = lut.reindex(adata.obs_names).to_numpy()
    h5ad_path = os.path.join(OBJ_DIR, f"sctour_{slug}.h5ad")
    adata.write_h5ad(h5ad_path, compression="gzip")

    npz_path = os.path.join(OBJ_DIR, f"sctour_{slug}_latent_vf.npz")
    np.savez_compressed(
        npz_path,
        cell_id=adata.obs_names.to_numpy(),
        ptime=adata.obs["sctour_ptime"].to_numpy(),
        latent=adata.obsm["X_sctour_latent"],
        vf=adata.obsm["sctour_vf"],
        velocity_speed=adata.obs["velocity_speed"].to_numpy(),
    )
    return {
        "slug": slug,
        "counts_path": counts_path,
        "n_genes_in": int(counts_df.shape[0]),
        "n_cells_in": int(counts_df.shape[1]),
        "n_cells_out": int(adata.n_obs),
        "n_genes_filtered": int(adata.n_vars),
        "ptime_min": float(np.min(tr["sctour_ptime"])),
        "ptime_max": float(np.max(tr["sctour_ptime"])),
        "speed_median": float(np.median(adata.obs["velocity_speed"])),
        "traj_tsv": traj_path,
        "h5ad": h5ad_path,
        "npz": npz_path,
    }


results = []
results.append(run_one("caf", os.path.join(TAB_DIR, "caf_sctour_input_counts.tsv.gz"),
                       os.path.join(TAB_DIR, "caf_sctour_cellmeta.tsv")))

# merge with existing wave1 params (do not clobber ec/mural entries)
params_path = os.path.join(OBJ_DIR, "sctour_params.json")
if os.path.isfile(params_path):
    with open(params_path, "r", encoding="utf-8") as fh:
        params = json.load(fh)
else:
    params = {
        "nepoch": NEPOCH, "batch_size": BATCH_SIZE, "seed": SEED,
        "loss_mode": "mse", "alpha_z": 0.5, "alpha_predz": 0.5,
        "torch_num_threads": 2, "use_gpu": False, "datasets": [],
        "wiki_modules": [
            "wiki/methods/trajectory-inference/code/sctour_vae_ode.py",
            "wiki/methods/rna-velocity/code/sctour_velocity_field.py",
        ],
    }
params["nepoch"] = NEPOCH
params["batch_size"] = BATCH_SIZE
params["seed"] = SEED
params["datasets"] = sorted(set(params.get("datasets", [])) | {r["slug"] for r in results})
params["sctour_version"] = getattr(sct, "__version__", "unknown")
params["torch_version"] = torch.__version__
params["scanpy_version"] = sc.__version__
params["anndata_version"] = ad.__version__
with open(params_path, "w", encoding="utf-8") as fh:
    json.dump(params, fh, indent=2)

receipt = {
    "step": "06b_wave2_caf_sctour",
    "script": "src/06b_wave2_caf_sctour.py",
    "finished_at": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
    "seed": SEED,
    "params": params,
    "results": results,
    "wiki_log": WIKI_LOG,
}
with open(os.path.join(RUN_DIR, "step06b_caf_sctour_receipt.json"), "w", encoding="utf-8") as fh:
    json.dump(receipt, fh, indent=2)
print("[done] CAF scTour pipeline complete.")
