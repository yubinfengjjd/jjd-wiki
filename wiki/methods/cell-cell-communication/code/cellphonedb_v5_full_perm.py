"""Official CellPhoneDB v5 statistical permutation inference + three raw tables + count matrix.
Adapted from Cai et al., npj Precision Oncology 2026 (2026-cai-brca-stromal, Fig 4I & Fig 6B).
Output contract aligns with celltype-interaction-count-matrix.
"""
import os
import pandas as pd


def run_cellphonedb_v5_full_perm(
    counts_file: str,
    meta_file: str,
    cpdb_zip_path: str,
    output_dir: str,
    counts_data: str = "ensembl",
    iterations: int = 200,
    threshold: float = 0.1,
    pvalue_cutoff: float = 0.05,
    threads: int = 1,
    seed: int = 42,
):
    """Run official cellphonedb v5 statistical_analysis_method and build pair count matrix."""
    from cellphonedb.src.core.methods import cpdb_statistical_analysis_method

    os.makedirs(output_dir, exist_ok=True)
    res = cpdb_statistical_analysis_method.call(
        cpdb_file_path=cpdb_zip_path,
        meta_file_path=meta_file,
        counts_file_path=counts_file,
        counts_data=counts_data,
        iterations=int(iterations),
        threshold=float(threshold),
        threads=int(threads),
        debug_seed=int(seed),
        result_precision=3,
        pvalue=float(pvalue_cutoff),
        subsampling=False,
        output_path=output_dir,
        output_suffix="v5",
    )
    pvals = res["pvalues"]
    means = res["means"]
    sig_means = res["significant_means"]
    # Persist standard three raw tables
    pvals.to_csv(os.path.join(output_dir, "pvalues.txt"), sep="\t", index=False)
    means.to_csv(os.path.join(output_dir, "means.txt"), sep="\t", index=False)
    sig_means.to_csv(os.path.join(output_dir, "significant_means.txt"), sep="\t", index=False)

    # Build celltype-interaction-count-matrix (source, target, count)
    pair_cols = [c for c in pvals.columns if "|" in str(c)]
    rows = []
    for col in pair_cols:
        src, tgt = col.split("|", 1)
        n_sig = int((pd.to_numeric(pvals[col], errors="coerce") < pvalue_cutoff).sum())
        rows.append({"source": src, "target": tgt, "count": n_sig})
    count_df = pd.DataFrame(rows, columns=["source", "target", "count"])
    count_df.to_csv(os.path.join(output_dir, "interaction_counts.tsv"), sep="\t", index=False)
    return {
        "pvalues": pvals,
        "means": means,
        "significant_means": sig_means,
        "interaction_counts": count_df,
    }
