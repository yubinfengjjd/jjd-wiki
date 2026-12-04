# Supplementary Figure 12 Methodological Disclosure & Companion Notes (`sfig12`)

- **Paper**: Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `13.60 × 13.60 in` single-page vector PDF (`figures/sfig12.pdf`), 1.000000 pure-translation PyMuPDF imposition of all 11 atomic panel PDFs (`sfig12_A..K`), embedded `Times New Roman`, panel letters strictly in outer white margin, zero canvas disclaimers (Iron Law 7A).

## Panel-by-Panel Data Contract & Strict Non-Fabrication Disclosures
1. **S12A–S12E (`data_small/s_wave2to4_syn_tnk_contract.tsv.gz`, `49,259` synovial T/NK cells; `s_wave2to4_subcluster_markers_summary.tsv`; `roe_tables.rds$Synovium_TNK`)**:
   - `12A`: Synovium T/NK UMAP colored by the 4 frozen discovery diseases (`AS, PsA, RA, OA`; `IA` absent per Owner `e1286`).
   - `12B`: `1×3` feature UMAP strip (`CD3E, NCAM1, CD4` — `CD8A` is absent from the 11,530-gene 8-cohort synovial intersection, so pan-T lineage marker `CD3E` is honestly displayed and labeled).
   - `12C`: 7 synovial T/NK subclusters (`SynTNK_0..6`) × 9 frozen markers (`IL7R, CD3E, CD4, CD28, RGS10, ANXA1, NCAM1, KLRD1, XCL1`) in JTM rose-pink bubble ramp.
   - `12D`: Disease `R(o/e)` horizontal dotplot directly from `roe_tables.rds$Synovium_TNK$roe` with dashed crimson `R(o/e) = 1` line.
   - `12E`: `SynTNK_4` (`n = 1,373` synovial NK cells) sub-UMAP colored by `AS, PsA, RA, OA`.
2. **S12F (`SynTNK_4` Honest Expression Proxy Strata — Zero `CD16+` Phenotype Overclaim)**:
   - Because `FCGR3A`, `CTSW`, `GNLY`, `GZMK`, `GZMM`, and `PRF1` are absent from the 11,530-gene 8-cohort synovial intersection (`01_analysis/panel_data_contract.yaml`), `SynTNK_4` (`n = 1,373`) is stratified honestly by real detected markers (`NCAM1⁺ NK`, `XCL1⁺KLRD1⁺ NK`, `Other NK`, matching `Fig 7H`) and displays real `NCAM1`, `KLRD1` violins (top) plus `XCL1`, `IL7R` densities (bottom) with zero `CD16+` inference.
3. **S12G–S12K (External Bulk `NK_CD56_prov` ssGSEA Validation — 100% Frozen Stats, Zero Inline Tests)**:
   - `12G` (`GSE82107`, Healthy `n = 7` vs OA `n = 10`): boxplot + jitter reading exact frozen Wilcoxon `P = 0.315` from `data_small/s12_group_wilcox.tsv`.
   - `12H` (`GSE55235`, Healthy `n = 10`, OA `n = 10`, RA `n = 10`): boxplot + jitter reading exact frozen Wilcoxon `P` (`Healthy vs OA P = 0.0089`, `OA vs RA P = 0.00049`, `Healthy vs RA P = 2.17e-05`) from `s12_group_wilcox.tsv`.
   - `12I` (`GSE225731`, `n = 74`, `TJC28`) & `12J` (`GSE225731`, `n = 67`, `VASM`): Spearman correlation scatter + lm 95% CI rendered via read-only `src/figures/jtm_primitives.R::plot_jtm_corr_scatter()` (unified `7.539 pt` circles matching `Fig 6C`, `Fig 7L`, `Fig 7N`) reading exact frozen `s12_spearman.tsv` (`TJC28`: `R = 0.27, P = 0.019`; `VASM`: `R = 0.06, P = 0.613`).
   - `12K` (`GSE46750 OA`, Normal/reactive `n = 12` vs Inflammatory `n = 12`): split half-violin + inner boxplots reading exact frozen Wilcoxon `P = 0.0045` from `s12_group_wilcox.tsv` in JTM lavender/plum palette.
