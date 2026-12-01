# Supplementary Fig. 4 Methodological Disclosure & Provenance Notes (`2026-cai-brca-stromal` · Wave 2)

- **Canvas Purity (Iron Law 7A)**: Zero uninvited grey subtitles or QA disclaimers stamped on the figure canvas.
- **Panel-by-Panel Disclosures (`4/4` computational panels)**:
  - **`SFig 4A`**: EC `fastMNNUMAP2D` (`seurat_ec_display.rds`, `n = 2,400` cells) colored by `GSE_number` (`9` datasets present in Zenodo release), paired with tissue composition stacked bar (`ANT / T / LM`) and patient-level `% EC in sample` horizontal boxplot + jitter (`endo_patient_proportions.tsv`, anonymized patient keys `IH_PT_01..14` + public IDs, zero PII). Right-hand significance stars come 100% same-source from `endo_patient_prop_stats.tsv` (`comparison == "Normal_vs_Tumor_vs_Lymphnode"`, patient-clustered permutation Kruskal–Wallis `p_adj_BH`; paired Wilcoxon sensitivity archived in the same table).
  - **`SFig 4B`**: Native `Seurat::DotPlot(scale = TRUE)` of `12` EC subclusters × canonical EC marker panel (`seurat_ec_display.rds`).
  - **`SFig 4C`**: EC `fastMNNUMAP2D` colored by `Angiogenic_Score` (`[q02, q98]` clipped visual range, reversed Spectral palette).
  - **`SFig 4D`**: `12` EC subcluster faceted horizontal KEGG ORA barplots (`endo_kegg_ora.tsv`, computed via `clusterProfiler::enrichKEGG` on `MOESM3` DEGs; top `5` pathways per subcluster ranked by `p.adjust`, bars show `−log10(p.adjust)` with gene `Count` labels on right).
- **Wiki Template Reference**: `beeswarm-median-iqr-brackets` (`dogfood_tested`), `seurat-faceted-multibox-dotplot` (`dogfood_tested`), `coexpr-module-enrich-bars` (`dogfood_tested`).
