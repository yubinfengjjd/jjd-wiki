# PDAC Liver Metastasis Spatiotemporal Workflow (Li et al., JTM 2026)

Reproducible small-scale real-data pipeline (`seed=42`) for Li et al., *Journal of Translational Medicine* 24(1):1096 (2026), DOI `10.1186/s12967-026-08451-0` (`PMC13508459`).

## Environment Variables
- `PAPER_ROOT`: workspace directory containing `data_raw/`, `data_small/`, `runs/`, and `review/`
- `R_LIBS_USER`: R package library containing all 19 native R bioinformatics packages
- `BIO_PYTHON_ENV`: Python 3.12 virtualenv containing `scanpy`, `infercnvpy`, `sctour`, `scMalignantFinder`, `torch`, `matplotlib`

## Execution Order
1. `00_sample_data.py` — Fixed-seed (`seed=42`) stratification of real `GSE197177` scRNA-seq, `GSE274557/GSM8452857` & `GSE235315/GSM7498817` Visium ST, and `TCGA-PAAD` bulk clinical cohort
2. `01_scrna_qc_harmony_annotate.R` — Native `scDblFinder`, `Seurat` + `Harmony`, `Ro/e`, `AUCell`, `DoRothEA` + `VIPER`
3. `02_malignant_subclusters_de_gsea.R` — Malignant subclusters (`TSPAN1_MC2` / LMIC), `PROGENy`, `destiny`, `slingshot`, `VECTOR`, `fgsea`, `limma`, `GSVA`, `survival`, `meta`
4. `03_spatial_rctd_misty_nmf.R` — Dual Visium slides `spacexr::RCTD`, `mistyR`, `RcppML::nmf`, 6-NN `CellDegree`, `SEMA3A–NRP1` spatial co-localization
5. `04_cellchat_crosstalk.R` — Native `CellChat 2.2` L-R crosstalk inference
6. `05_r_specialized_algos.R` — Native `ROGUE`, `CytoTRACE2`, `BayesPrism`, `scMetabolism` + `VISION`, `beyondcell`
7. `06_python_specialized_algos.py` — Native `scMalignantFinder`, `infercnvpy`, `scTour`, `scFEA` Human M168 GNN, and `CellPhoneDB`-style permutation test
8. `figures/fig01_scrna_atlas.py` .. `figures/sfig01_to_08.py` — 16 publication figures (16/16 visual QC PASS)
