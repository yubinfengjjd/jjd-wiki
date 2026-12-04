"""Official CellPhoneDB v5 statistical permutation inference + three raw tables + count matrix.
Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 4I & Fig 6B).
Output contract aligns with celltype-interaction-count-matrix.
Three-layer governance compliant: production default iterations=1000 (tests override explicitly),
explicit file-existence & parameter guards, deterministic seeding and sorted count table,
and sanitized params_used receipt (basenames only; zero local absolute paths).
"""
from __future__ import annotations

import importlib.metadata
import os
import random
from pathlib import Path

import numpy as np
import pandas as pd


def _pkg_version(name: str, mod=None) -> str:
    try:
        return importlib.metadata.version(name)
    except importlib.metadata.PackageNotFoundError:
        if mod is not None:
            v = getattr(mod, "__version__", None)
            if isinstance(v, str) and v and v != "N/A":
                return v
        return "unknown"


def run_cellphonedb_v5_full_perm(
    counts_file: str,
    meta_file: str,
    cpdb_zip_path: str,
    output_dir: str,
    counts_data: str = "ensembl",
    iterations: int = 1000,
    threshold: float = 0.1,
    pvalue_cutoff: float = 0.05,
    threads: int = 1,
    seed: int = 42,
    result_precision: int = 3,
    subsampling: bool = False,
):
    """Run official cellphonedb v5 statistical_analysis_method and build pair count matrix."""
    c_path = Path(counts_file)
    m_path = Path(meta_file)
    z_path = Path(cpdb_zip_path)
    if not c_path.is_file():
        raise FileNotFoundError(f"counts_file does not exist: {c_path.name}")
    if not m_path.is_file():
        raise FileNotFoundError(f"meta_file does not exist: {m_path.name}")
    if not z_path.is_file():
        raise FileNotFoundError(f"cpdb_zip_path does not exist: {z_path.name}")
    if counts_data not in {"ensembl", "gene_name", "hgnc_symbol"}:
        raise ValueError(f"counts_data must be one of 'ensembl', 'gene_name', 'hgnc_symbol'; got {counts_data!r}")
    if isinstance(iterations, bool) or not isinstance(iterations, (int, np.integer)) or int(iterations) < 1:
        raise ValueError("iterations must be a positive integer")
    if isinstance(threshold, bool) or not isinstance(threshold, (int, float, np.number)) or not np.isfinite(threshold) or threshold < 0 or threshold > 1:
        raise ValueError("threshold must be a finite number in [0, 1]")
    if isinstance(pvalue_cutoff, bool) or not isinstance(pvalue_cutoff, (int, float, np.number)) or not np.isfinite(pvalue_cutoff) or pvalue_cutoff <= 0 or pvalue_cutoff > 1:
        raise ValueError("pvalue_cutoff must be a finite number in (0, 1]")
    if isinstance(threads, bool) or not isinstance(threads, (int, np.integer)) or int(threads) < 1:
        raise ValueError("threads must be a positive integer")
    if isinstance(seed, bool) or not isinstance(seed, (int, np.integer)):
        raise ValueError("seed must be an integer")
    if isinstance(result_precision, bool) or not isinstance(result_precision, (int, np.integer)) or int(result_precision) < 1:
        raise ValueError("result_precision must be a positive integer")
    if not isinstance(subsampling, bool):
        raise ValueError("subsampling must be boolean")

    from cellphonedb.src.core.methods import cpdb_statistical_analysis_method

    random.seed(int(seed))
    np.random.seed(int(seed))
    os.makedirs(output_dir, exist_ok=True)
    res = cpdb_statistical_analysis_method.call(
        cpdb_file_path=str(z_path),
        meta_file_path=str(m_path),
        counts_file_path=str(c_path),
        counts_data=counts_data,
        iterations=int(iterations),
        threshold=float(threshold),
        threads=int(threads),
        debug_seed=int(seed),
        result_precision=int(result_precision),
        pvalue=float(pvalue_cutoff),
        subsampling=bool(subsampling),
        output_path=str(output_dir),
        output_suffix="v5",
    )
    def _canonicalize_cpdb_table(df: pd.DataFrame) -> pd.DataFrame:
        out = df.copy()
        meta_cols = [c for c in out.columns if "|" not in str(c)]
        pair_cols_sorted = sorted((c for c in out.columns if "|" in str(c)), key=str)
        out = out[meta_cols + pair_cols_sorted]
        if len(out) > 0:
            sort_keys = [c for c in ("id_cp_interaction", "interacting_pair") if c in out.columns]
            if sort_keys:
                out = out.sort_values(sort_keys, kind="mergesort").reset_index(drop=True)
        return out

    pvals = _canonicalize_cpdb_table(res["pvalues"])
    means = _canonicalize_cpdb_table(res["means"])
    sig_means = _canonicalize_cpdb_table(res["significant_means"])
    # Persist canonicalized standard three raw tables
    pvals.to_csv(os.path.join(output_dir, "pvalues.txt"), sep="\t", index=False)
    means.to_csv(os.path.join(output_dir, "means.txt"), sep="\t", index=False)
    sig_means.to_csv(os.path.join(output_dir, "significant_means.txt"), sep="\t", index=False)

    # Build celltype-interaction-count-matrix (source, target, count) with deterministic sort
    pair_cols = sorted(c for c in pvals.columns if "|" in str(c))
    rows = []
    for col in pair_cols:
        src, tgt = str(col).split("|", 1)
        n_sig = int((pd.to_numeric(pvals[col], errors="coerce") < float(pvalue_cutoff)).sum())
        rows.append({"source": src, "target": tgt, "count": n_sig})
    count_df = pd.DataFrame(rows, columns=["source", "target", "count"])
    if len(count_df) > 0:
        count_df = count_df.sort_values(["source", "target"], kind="mergesort").reset_index(drop=True)
    count_df.to_csv(os.path.join(output_dir, "interaction_counts.tsv"), sep="\t", index=False)

    params_used = {
        "counts_file_basename": c_path.name,
        "meta_file_basename": m_path.name,
        "cpdb_zip_basename": z_path.name,
        "counts_data": counts_data,
        "iterations": int(iterations),
        "threshold": float(threshold),
        "pvalue_cutoff": float(pvalue_cutoff),
        "threads": int(threads),
        "seed": int(seed),
        "result_precision": int(result_precision),
        "subsampling": bool(subsampling),
        "n_raw_rows": int(len(pvals)),
        "n_celltype_pairs": int(len(count_df)),
        "n_sig_pairs": int(count_df["count"].sum()) if len(count_df) else 0,
        "cellphonedb_version": _pkg_version("cellphonedb"),
        "pandas_version": pd.__version__,
        "numpy_version": np.__version__,
        "estimator": "cellphonedb_v5_statistical_analysis_method",
    }
    return {
        "pvalues": pvals,
        "means": means,
        "significant_means": sig_means,
        "interaction_counts": count_df,
        "params_used": params_used,
    }
