# ============================================================
# Stage 5 Wave 2A - Script 4: Official CellPhoneDB v5 + Wiki interface test + step07 receipt
# Inputs: data_small/objects/cellphonedb_{ec_stromal,tme_all}/{counts.txt,meta.txt}
#         data_raw/cellphonedb_db/cellphonedb.zip (official v5 database)
#         data_small/tables/tme_metacell_symbol_counts.tsv (wiki perm-lr test input)
# Seed: 42 | iterations=200 | threads=2
# Spec: runs/devin_spec_wave2a_caf_crosstalk.md
# NOTE: CPDB uses multiprocessing.Pool -> on Windows workers re-import this
#       script via spawn, so ALL execution lives under `if __name__ == "__main__"`.
# ============================================================
import os
import sys
import json
import time
import glob
import datetime
import importlib.util

os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
os.environ.setdefault("OMP_NUM_THREADS", "1")
os.environ.setdefault("MKL_NUM_THREADS", "1")
os.environ.setdefault("NUMEXPR_NUM_THREADS", "1")

import numpy as np
import pandas as pd

PAPER_ROOT = os.environ.get("PAPER_ROOT") or str(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
_env_dir = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(PAPER_ROOT))))
_wiki_cand = os.path.join(os.path.dirname(_env_dir), "research-wiki")
RWIKI_ROOT = os.environ.get("RWIKI_ROOT") or _wiki_cand
TAB_DIR = os.path.join(PAPER_ROOT, "data_small", "tables")
OBJ_DIR = os.path.join(PAPER_ROOT, "data_small", "objects")
RUN_DIR = os.path.join(PAPER_ROOT, "runs")
WIKI_LOG = os.path.join(RUN_DIR, "wiki_stage5_calls.jsonl")
CPDB_ZIP = os.path.join(PAPER_ROOT, "data_raw", "cellphonedb_db", "cellphonedb.zip")
MOESM8 = os.path.join(PAPER_ROOT, "intake", "supp", "41698_2026_1718_MOESM8_ESM.xlsx")

ITERATIONS = 200
THREADS = 2
SEED = 42
STEP = "07b_cellphonedb"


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


def _load_wiki_module(mod_name, rel_path):
    full_path = os.path.join(RWIKI_ROOT, rel_path)
    spec = importlib.util.spec_from_file_location(mod_name, full_path)
    if spec is None or spec.loader is None:
        raise FileNotFoundError(f"Cannot load wiki module: {full_path}")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def run_cpdb(tag):
    import cellphonedb.src.core.methods.cpdb_statistical_analysis_method as cpdb_stat

    run_dir = os.path.join(OBJ_DIR, tag)
    meta_fp = os.path.join(run_dir, "meta.txt")
    counts_fp = os.path.join(run_dir, "counts.txt")
    meta_df = pd.read_csv(meta_fp, sep="\t")
    n_ct = int(meta_df["cell_type"].nunique())
    print(f"[{tag}] cells={len(meta_df)} cell_types={n_ct} -> cpdb.call", flush=True)
    t0 = time.time()
    try:
        cpdb_stat.call(
            cpdb_file_path=CPDB_ZIP,
            meta_file_path=meta_fp,
            counts_file_path=counts_fp,
            counts_data="ensembl",
            output_path=run_dir,
            microenvs_file_path=None,
            iterations=ITERATIONS,
            threshold=0.1,
            threads=THREADS,
            debug_seed=SEED,
            result_precision=3,
            pvalue=0.05,
            separator="|",
            output_suffix="",
        )
        log_wiki_call(
            STEP, "cellphonedb v5.0.1 cpdb_statistical_analysis_method.call (official engine)",
            "native_new_branch", "ok", time.time() - t0,
            f"{tag}: iterations={ITERATIONS} threads={THREADS} debug_seed={SEED} "
            f"counts_data=ensembl threshold=0.1 pvalue=0.05 db={os.path.basename(CPDB_ZIP)}")
    except Exception as exc:  # noqa: BLE001
        log_wiki_call(
            STEP, "cellphonedb v5.0.1 cpdb_statistical_analysis_method.call (official engine)",
            "native_new_branch", f"error: {exc}", time.time() - t0,
            f"{tag}: iterations={ITERATIONS} threads={THREADS} debug_seed={SEED}")
        raise

    outs = {os.path.basename(p): p for p in glob.glob(os.path.join(run_dir, "*.txt"))}
    # CPDB writes statistical_analysis_{kind}_{suffix}.txt; with output_suffix=""
    # the names carry a trailing underscore. Match by substring, excluding
    # the input counts.txt / meta.txt.
    def _find(kind):
        hits = [p for b, p in outs.items()
                if kind in b and b.startswith("statistical_analysis_")]
        return hits[0] if hits else None
    need = ["pvalues", "means", "significant_means"]
    found = {f: _find(f) for f in need}
    missing = [f for f, p in found.items() if p is None]
    if missing:
        raise RuntimeError(f"{tag}: missing CPDB outputs {missing}; dir={sorted(outs)}")

    # directed interaction count matrix from significant_means
    sm = pd.read_csv(found["significant_means"], sep="\t")
    pair_cols = [c for c in sm.columns if "|" in c]
    counts_long = pd.DataFrame(
        [(pc.split("|")[0], pc.split("|")[1], int(sm[pc].notna().sum())) for pc in pair_cols],
        columns=["SOURCE", "TARGET", "count"])
    counts_long = counts_long[counts_long["count"] > 0].sort_values(["SOURCE", "TARGET"])
    out_name = "fig4i_cpdb_ec_stromal_counts.tsv" if tag == "cellphonedb_ec_stromal" else \
               "fig6b_cpdb_tme_stromal_counts.tsv"
    counts_long.to_csv(os.path.join(TAB_DIR, out_name), sep="\t", index=False)

    return {
        "tag": tag, "dir": run_dir, "n_cells": int(len(meta_df)), "n_cell_types": n_ct,
        "n_pair_cols": len(pair_cols), "n_sig_pairs": int(counts_long["count"].sum()),
        "counts_tsv": os.path.join(TAB_DIR, out_name),
        "raw_outputs": found,
    }


if __name__ == "__main__":
    if not os.path.isdir(os.path.join(RWIKI_ROOT, "wiki", "methods")):
        sys.exit("Cannot resolve RWIKI_ROOT; set RWIKI_ROOT env var.")

    results = [run_cpdb(tag) for tag in ["cellphonedb_ec_stromal", "cellphonedb_tme_all"]]

    # ---- reconciliation vs MOESM8[cellphone-count] ----
    m8 = pd.read_excel(MOESM8, sheet_name="cellphone-count")
    recon_rows = []
    for r in results:
        ours = pd.read_csv(r["counts_tsv"], sep="\t")
        joined = ours.merge(m8, on=["SOURCE", "TARGET"], how="left", suffixes=("", "_upstream"))
        n_shared = int(joined["count_upstream"].notna().sum())
        if n_shared >= 3:
            sp = joined[["count", "count_upstream"]].dropna().corr(method="spearman").iloc[0, 1]
            pe = joined[["count", "count_upstream"]].dropna().corr(method="pearson").iloc[0, 1]
        else:
            sp = pe = float("nan")
        recon_path = r["counts_tsv"].replace("_counts.tsv", "_reconciliation.tsv")
        joined.to_csv(recon_path, sep="\t", index=False)
        recon_rows.append({"tag": r["tag"], "n_pairs_ours": len(ours), "n_pairs_shared": n_shared,
                           "spearman": float(sp), "pearson": float(pe), "recon_tsv": recon_path})
        print(f"[{r['tag']}] MOESM8 reconciliation: {n_shared} shared pairs, spearman={sp:.3f}", flush=True)

    # ---- lightweight Wiki cellphonedb_perm_lr.py interface test (importlib, not static import) ----
    _mod_cpdb = _load_wiki_module("cellphonedb_perm_lr",
                                  "wiki/methods/cell-cell-communication/code/cellphonedb_perm_lr.py")
    t0 = time.time()
    wiki_test_status = "ok"
    wiki_test_rows = 0
    try:
        wcounts = pd.read_csv(os.path.join(TAB_DIR, "tme_metacell_symbol_counts.tsv"), sep="\t", index_col=0)
        wmeta = pd.read_csv(os.path.join(OBJ_DIR, "cellphonedb_tme_all", "meta.txt"), sep="\t")
        keep = [c for c in wcounts.columns if c in set(wmeta["cell"])]
        wcounts = wcounts[keep]
        wmeta = wmeta[wmeta["cell"].isin(keep)]
        wdf = _mod_cpdb.run_cellphonedb_perm_lr(
            wcounts, wmeta, group_col="cell_type",
            lr_pairs=[("VEGFA", "KDR"), ("VEGFA", "NRP1"), ("TGFB1", "TGFBR1"), ("COL1A1", "ITGB1")],
            min_pct=0.05, n_perm=50, seed=42)
        wiki_test_rows = len(wdf)
        wdf.to_csv(os.path.join(TAB_DIR, "wiki_cpdb_perm_lr_interface_test.tsv"), sep="\t", index=False)
    except Exception as exc:  # noqa: BLE001
        wiki_test_status = f"error: {exc}"
    log_wiki_call(
        STEP, "wiki/methods/cell-cell-communication/code/cellphonedb_perm_lr.py",
        "interface_test", wiki_test_status, time.time() - t0,
        f"lightweight test on metacell symbol counts; 4 LR pairs; n_perm=50 seed=42; rows={wiki_test_rows}")

    # ---- step07 receipt (covers script 07 R outputs + this script) ----
    r_receipt_path = os.path.join(RUN_DIR, "step07_cellchat_receipt.json")
    r_receipt = json.load(open(r_receipt_path)) if os.path.isfile(r_receipt_path) else {}
    outputs = [
        os.path.join(TAB_DIR, f) for f in [
            "full_tme_stromal_crosstab.tsv", "fig3d_checkpoint_lr_expr_pct.tsv",
            "fig2k_cellchat_fib_malig.tsv", "fig5j_cellchat_mural_ec.tsv",
            "fig6_cellchat_tme_edges.tsv", "sfig5d_vegfa_network_audit.tsv",
            "cellchat_gse176078_internal_ctrl.tsv",
            "fig4i_cpdb_ec_stromal_counts.tsv", "fig6b_cpdb_tme_stromal_counts.tsv",
            "fig4i_cpdb_ec_stromal_reconciliation.tsv", "fig6b_cpdb_tme_stromal_reconciliation.tsv",
            "wiki_cpdb_perm_lr_interface_test.tsv", "tme_metacell_symbol_counts.tsv",
        ]] + [
        os.path.join(OBJ_DIR, f) for f in [
            "seurat_tme_stromal_merged.rds", "cellchat_fib_malig.rds", "cellchat_mural_ec.rds",
            "cellchat_tme_all.rds", "cellchat_internal_ctrl.rds",
        ]] + [os.path.join(OBJ_DIR, d, f) for d in ["cellphonedb_ec_stromal", "cellphonedb_tme_all"]
              for f in ["counts.txt", "meta.txt"]] + [
        p for r in results for p in r["raw_outputs"].values() if p]
    receipt = {
        "step": "07_wave2_crosstalk_complete",
        "scripts": ["src/07_wave2_crosstalk_cellchat.R", "src/07b_wave2_cellphonedb.py"],
        "finished_at": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
        "seed": SEED,
        "cellchat_metrics": r_receipt.get("metrics", {}),
        "cpdb_runs": results,
        "moesm8_reconciliation": recon_rows,
        "wiki_perm_lr_interface_test": {"status": wiki_test_status, "n_rows": wiki_test_rows},
        "outputs": outputs,
        "outputs_exist": [os.path.isfile(o) for o in outputs],
        "outputs_nonempty_bytes": {os.path.basename(o): os.path.getsize(o) for o in outputs if os.path.isfile(o)},
        "wiki_log": WIKI_LOG,
        "python_version": sys.version,
    }
    with open(os.path.join(RUN_DIR, "step07_crosstalk_receipt.json"), "w", encoding="utf-8") as fh:
        json.dump(receipt, fh, indent=2, default=str)
    print("[done] CellPhoneDB + crosstalk receipt complete.")
