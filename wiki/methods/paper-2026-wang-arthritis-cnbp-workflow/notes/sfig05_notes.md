# Supplementary Figure 5 Methodological Disclosure & Companion Notes (`sfig05`)

- **Paper Mapping**: `SFig 5` (`sfig05-12967-2026-8075-moesm1-e`), Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `13.60 × 8.80 in` single-page vector PDF (`figures/sfig05.pdf`), 1.000000 pure-translation PyMuPDF imposition of 6 atomic panel PDFs (`sfig05_A..F.pdf`), embedded `Times New Roman`, zero canvas disclaimers (Iron Law 7A).

## Panel-by-Panel Data Contract & Methodological Boundaries
1. **S5A (`sfig05_A.R`, `replicated_full`)**: Unique Top-5 GO-BP enrichment (`-Log10(P.adjust)`) across PB myeloid subclusters from `data_small/s7_gobp_unique_top5.tsv` (`45` rows).
2. **S5B (`sfig05_B.R`, `replicated_full`)**: `TNFSF14` feature UMAP in PB myeloid (`61,621` cells, `data_small/s_wave2to4_pb_mye_contract.tsv.gz`).
3. **S5C & S5D (`sfig05_C.R`, `sfig05_D.R`, `replicated_full`)**: `REACTOME_SPHINGOLIPID_METABOLISM` and `REACTOME_CELLULAR_SENESCENCE` AUCell scores across 12 PB myeloid subclusters (`data_small/aucell_scores_thin.rds$PB_Myeloid`), sorted descending by subcluster median, native `gghalves::geom_half_violin()` + boxplot + Kruskal–Wallis *P*.
4. **S5E (`sfig05_E.R`, `replicated_full`)**: `GSE93272` whole-blood bulk `CNBP⁺ monocyte` (`PB_CNBP_mono`, `n = 275`: `Healthy n = 43` vs `RA n = 232`) ssGSEA from `data_small/s12_bulk_scores.tsv` with exact two-sided Wilcoxon *P* (`5.36×10⁻⁶`, exact frozen value `5.3637e-6`) from `data_small/s12_group_wilcox.tsv`.
5. **S5F (`sfig05_F.R`, `replicated_full_epv_audited`)**: Native `ComplexHeatmap::UpSet` (`mode = "distinct"`) of binomial `glm` risk genes (`is_risk_p05 == TRUE`, `data_small/s12_glm_risk_genes.tsv`, `1,649` fitted gene-cohort models) across all 5 PB bulk cohorts:
   - **Post-Fit Events-Per-Variable (EPV) & Numerical Stability Audit**:
     - `GSE117769_AS` (`AS_PB_RNAseq`): `epv_fitted = 8`, `n_p05 = 86`, `n_fdr05 = 0`, `separation_flag = 0`.
     - `GSE117769_PsA` (`PsA_PB_RNAseq`): `epv_fitted = 11`, `n_p05 = 11`, `n_fdr05 = 0`, `separation_flag = 0`.
     - `GSE15573_RA` (`RA_PB_Array`): `epv_fitted = 15`, `n_p05 = 35`, `n_fdr05 = 0`, `separation_flag = 0`.
     - `GSE25101_AS` (`AS_PB_Array`): `epv_fitted = 16`, `n_p05 = 36`, `n_fdr05 = 0`, **`separation_flag = 1` (1 gene row exhibited quasi-complete separation / numerical instability, transparently audited in `s12_glm_risk_genes.tsv`)**.
     - `GSE93272_RA` (`RA_WB`): `epv_fitted = 43`, `n_p05 = 170`, `n_fdr05 = 164`, `separation_flag = 0`.
