# Supplementary Figure 4 Methodological Disclosure & Companion Notes (`sfig04`)

- **Paper Mapping**: `SFig 4` (`sfig04-12967-2026-8075-moesm1-e`), Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `13.80 × 5.60 in` single-page vector PDF (`figures/sfig04.pdf`), 1.000000 pure-translation PyMuPDF imposition of `sfig04_A.pdf` and `sfig04_B.pdf`, embedded `Times New Roman`, zero canvas disclaimers (Iron Law 7A).

## Evaluation Scope: In-Atlas Signature Replay (Zero-Leakage LODO)
- **Evaluation Mode (`data_small/s6_lodo_metrics.tsv`)**: Strictly **图谱内签名回放（`in_atlas_signature_replay_infold_FindMarkers_AUCell`）** across the 7 frozen PB myeloid cohorts (`E-MTAB-10948`, `E-MTAB-8207`, `GSE159117`, `GSE205095`, `GSE207633`, `GSE211783`, `GSE216883`; `SRP330356`, `GSE194315`, and `GSE216884` excluded per Gate 1 Option B / Owner `e1286`).
- **Leakage Audit (`runs/s6_lodo_fold_audit.json`)**: `donor_overlap_mye = 0` and `donor_overlap_full = 0` across all 21 PB folds (`7 datasets × 3 log2FC thresholds 0.1/0.2/0.3`); marker discovery (`FindMarkers`) and non-myeloid gene exclusion are performed strictly within training folds before AUCell scoring on the held-out dataset.
- **S4A (`sfig04_A.R`, `replicated_full_frozen_scope`)**: Native `ComplexHeatmap::Heatmap` displaying exact held-out `AUROC` (`0.1, 0.2, 0.3`) with centered bottom `Area under curve` colorbar.
- **S4B (`sfig04_B.R`, `replicated_full_frozen_scope`)**: 7 held-out PB Precision–Recall curves (`Log2FC >= 0.2`) directly from `data_small/lodo_roc_pr.rds` with tie-safe `AUPRC` (`s6_lodo_metrics.tsv$auprc_tiesafe`) and exact horizontal dashed positive-class prevalence baseline (`pos_prevalence_baseline`: `0.0015`–`0.0217`).
