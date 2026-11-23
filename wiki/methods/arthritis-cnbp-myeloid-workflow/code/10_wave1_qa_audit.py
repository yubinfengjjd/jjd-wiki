#!/usr/bin/env python3
"""Paper #4 (pmc13169754) — Wave 1 Automated Data Quality Audit.
Verifies every CSV table exported by src/01..09 under runs/ for non-empty rows,
finite numeric ranges, and strictly non-zero variance on key plotted features.
Writes runs/wave1_data_qa.json.
"""
from __future__ import annotations

import json
from pathlib import Path
import numpy as np
import pandas as pd

BASE = Path("E:/research-wiki-env/sources/papers/pmc13169754")
RUNS = BASE / "runs"

EXPECTED_TABLES = [
    ("step01_qc_harmony/pb_atlas_umap.csv", ["UMAP_1", "UMAP_2", "CNBP"]),
    ("step01_qc_harmony/synovium_atlas_umap.csv", ["UMAP_1", "UMAP_2", "CNBP", "CD68"]),
    ("step01_qc_harmony/pb_lisi.csv", ["lisi_sample"]),
    ("step01_qc_harmony/synovium_lisi.csv", ["lisi_sample"]),
    ("step02_clustering_annotation/pb_myeloid_umap.csv", ["UMAP_1", "UMAP_2"]),
    ("step02_clustering_annotation/synovium_myeloid_umap.csv", ["UMAP_1", "UMAP_2"]),
    ("step02_clustering_annotation/pb_tnk_umap.csv", ["UMAP_1", "UMAP_2"]),
    ("step02_clustering_annotation/synovium_tnk_umap.csv", ["UMAP_1", "UMAP_2"]),
    ("step02_clustering_annotation/synovium_nk_umap.csv", ["UMAP_1", "UMAP_2"]),
    ("step02_clustering_annotation/mouse_ra_umap.csv", ["UMAP_1", "UMAP_2"]),
    ("step02_clustering_annotation/rogue_resolution_sweep.csv", ["resolution", "n_clusters"]),
    ("step02_clustering_annotation/pb_myeloid_similarity_dist.csv", []),
    ("step02_clustering_annotation/synovium_myeloid_similarity_dist.csv", []),
    ("step03_proportion_roe/atlas_major_proportions.csv", ["n_cells", "prop"]),
    ("step03_proportion_roe/pb_myeloid_roe.csv", ["Ro_e", "log2_Ro_e"]),
    ("step03_proportion_roe/pb_cnbp_sample_proportions.csv", ["cnbp_prop"]),
    ("step03_proportion_roe/synovium_cnbp_nk_sample_corr.csv", ["cnbp_prop", "cd56pos_prop"]),
    ("step04_aucell_gsea_roc/pb_myeloid_aucell_scores.csv", ["PB_CNBP_monocyte_sig", "Sphingolipid_metabolism", "Senescence"]),
    ("step04_aucell_gsea_roc/synovium_myeloid_aucell_scores.csv", ["PB_CNBP_monocyte_sig", "T_cell_diff_immune", "Glucose_metabolism", "Pyruvate_metabolism", "Lactate_metabolic_process"]),
    ("step04_aucell_gsea_roc/synovium_myeloid_mhc_dotmatrix.csv", ["mean_expr", "pct_expr", "z_score"]),
    ("step04_aucell_gsea_roc/synovium_tnk_aucell_scores.csv", ["Interferon_stimulated_genes", "Interferon_signaling"]),
    ("step04_aucell_gsea_roc/synovium_nk_receptor_heatmap.csv", ["z_score"]),
    ("step04_aucell_gsea_roc/pb_lodo_auc.csv", ["auc", "auprc"]),
    ("step04_aucell_gsea_roc/synovium_lodo_auc.csv", ["auc", "auprc"]),
    ("step04_aucell_gsea_roc/mouse_ra_aucell_scores.csv", ["CNBP_macrophage_sig", "T_cell_diff_immune"]),
    ("step05_tf_regulon/pb_myeloid_tf_activity_cells.csv", []),
    ("step05_tf_regulon/synovium_tf_pathway_correlations.csv", ["cnbp_diff", "cor_tcell"]),
    ("step05_tf_regulon/synovium_myc_znf513_metabolism_cells.csv", ["MYC_activity", "MYC_nes", "Glucose_metabolism"]),
    ("step05_tf_regulon/myc_metabolism_hypergeom.csv", ["p_value"]),
    ("step06_trajectory/pb_myeloid_cytotrace2.csv", ["CytoTRACE2_Score"]),
    ("step06_trajectory/synovium_myeloid_trajectory.csv", ["CytoTRACE2_Score", "pseudotime", "ENO1", "PKM", "LDHA"]),
    ("step06_trajectory/synovium_slingshot_curves.csv", ["UMAP_1", "UMAP_2"]),
    ("step07_cellchat/cellchat_all_communications.csv", ["prob"]),
    ("step07_cellchat/cellchat_cd86_signaling_roles.csv", ["outgoing_strength", "incoming_strength"]),
    ("step08_spatial_spottedpy/GSM7146857_spatial_enriched.csv", ["CNBP_CD68", "ANXA1_FPR3", "ssGSEA_MHC_class_II", "ssGSEA_Glucose_metabolism"]),
    ("step08_spatial_spottedpy/GSM7146858_spatial_enriched.csv", ["CNBP_CD68", "ANXA1_FPR3", "ssGSEA_MHC_class_II", "ssGSEA_Glucose_metabolism"]),
    ("step08_spatial_spottedpy/all_slides_spottedpy_distances.csv", []),
    ("step08_spatial_spottedpy/anxa1_fpr3_permutation_1000.csv", ["perm_diff"]),
    ("step09_bulk_clinical_glm/bulk_GSE89408_scores.csv", ["CNBP_macrophage", "CD56pos_NK"]),
    ("step09_bulk_clinical_glm/bulk_GSE55235_scores.csv", ["CNBP_macrophage", "CD56pos_NK"]),
    ("step09_bulk_clinical_glm/bulk_GSE225731_clinical.csv", ["CNBP_macrophage", "CD56pos_NK"]),
    ("step09_bulk_clinical_glm/bulk_GSE225731_spearman.csv", ["rho", "p_value"]),
    ("step09_bulk_clinical_glm/bulk_GSE225731_multivariable_lm.csv", ["estimate", "p.value"]),
    ("step09_bulk_clinical_glm/bulk_GSE82107_scores.csv", ["CNBP_macrophage"]),
    ("step09_bulk_clinical_glm/bulk_GSE46750_scores.csv", ["CNBP_macrophage"]),
    ("step09_bulk_clinical_glm/bulk_GSE93272_scores.csv", ["PB_CNBP_monocyte"]),
    ("step09_bulk_clinical_glm/pb_cnbp_risk_genes_upset.csv", []),
]


def main() -> None:
    results = []
    n_pass = 0
    n_fail = 0
    for rel, check_cols in EXPECTED_TABLES:
        p = RUNS / rel
        entry = {"file": rel, "exists": p.is_file(), "status": "FAIL", "rows": 0, "cols": 0, "issues": []}
        if not p.is_file():
            entry["issues"].append("File missing")
            n_fail += 1
            results.append(entry)
            continue
        df = pd.read_csv(p)
        entry["rows"] = int(df.shape[0])
        entry["cols"] = int(df.shape[1])
        if df.empty:
            entry["issues"].append("Empty table (0 rows)")
        for col in check_cols:
            if col not in df.columns:
                entry["issues"].append(f"Missing column: {col}")
                continue
            vals = pd.to_numeric(df[col], errors="coerce").dropna()
            if vals.empty:
                entry["issues"].append(f"Column {col} all NaN")
            elif len(vals) > 1 and float(vals.var()) <= 1e-12:
                entry["issues"].append(f"Zero variance in column {col}")
        # Check heatmap variance if similarity/heatmap table
        if "similarity_dist" in rel and df.shape[0] > 1:
            num_df = df.select_dtypes(include=[np.number])
            zero_rows = int((num_df.var(axis=1) <= 1e-12).sum())
            if zero_rows > 0:
                entry["issues"].append(f"{zero_rows} zero-variance rows in similarity matrix")
        if not entry["issues"]:
            entry["status"] = "PASS"
            n_pass += 1
        else:
            n_fail += 1
        results.append(entry)

    # Also check palette.json exists
    pal_ok = (BASE / "src/figures/palette.json").is_file()
    qa = {
        "paper_id": "pmc13169754",
        "overall_status": "PASS" if (n_fail == 0 and pal_ok) else "WARN_OR_FAIL",
        "tables_checked": len(EXPECTED_TABLES),
        "tables_passed": n_pass,
        "tables_failed": n_fail,
        "palette_json_exists": pal_ok,
        "details": results,
    }
    out = RUNS / "wave1_data_qa.json"
    out.write_text(json.dumps(qa, indent=2), encoding="utf-8")
    print(f"QA Summary: {qa['overall_status']} ({n_pass}/{len(EXPECTED_TABLES)} tables PASS, palette={pal_ok})")
    for r in results:
        if r["status"] != "PASS":
            print(f"  [ISSUE] {r['file']}: {r['issues']}")


if __name__ == "__main__":
    main()
