# Supplementary Figure 11 Methodological Disclosure & Companion Notes (`sfig11`)

- **Paper**: Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `13.80 × 14.64 in` single-page vector PDF (`figures/sfig11.pdf`), 1.000000 pure-translation PyMuPDF imposition of 14 atomic panel PDFs (`sfig11_A..J, L..O`), embedded `Times New Roman`, panel letters strictly in outer white margin, zero canvas disclaimers (Iron Law 7A).

## Panel-by-Panel Data Contract & Strict Non-Fabrication Disclosures
1. **S11A–S11F (`data_small/pb_tnk_thin.rds`, `233,323` peripheral blood T/NK cells, `10` frozen subclusters `PBNK_0..9`, `8` diseases + `data_small/roe_tables.rds$PB_TNK`)**:
   - `11A` & `11B`: PB T/NK UMAPs colored by subcluster (`PBNK_0..9` named factually from frozen `expr_key` markers) and by the 8 frozen discovery diseases (`Healthy, AS, GA, JIA, JIA+TNF, PsA, RA, Healthy+TNF`; `IA` absent per Owner `e1286`).
   - `11C`: 10 subclusters × 16 frozen T/NK markers (`CD3D, CD4, IL7R, CD28, CD27, RGS10, CXCR4, CD8A, CCL5, KLRD1, NKG7, GNLY, PRF1, GZMB, NCAM1, FCGR3A`) blue bubble dotplot.
   - `11D`: `1×3` feature UMAP strip displaying frozen `CD8A`, `CD4`, `NCAM1` (`CD8B` absent from 51-gene `expr_key`; honestly labeled `CD8A`).
   - `11E` & `11F`: Disease 100% stacked composition barplot and `R(o/e)` dotplot directly from `roe_tables.rds$PB_TNK$roe` (`AS/PBNK_9` true `R(o/e) = 9.99456` capped visually at `4.5` with explicit red-outlined triangle marker, directional arrow, and on-plot `9.99` readout so truncation is never silent).
2. **S11G–S11J & S11L (`pb_tnk_thin.rds` PB NK subset `PBNK_3 + PBNK_9`, `n = 37,042` cells; BOTH `NCAM1` & `FCGR3A` present in PB `expr_key`!)**:
   - `11G` & `11H`: PB NK sub-UMAPs colored by 8 diseases (`11G`) and stratified directly by real frozen `NCAM1` & `FCGR3A` expression (`11H`: `CD56⁺CD16⁻ NK`, `CD56⁻CD16⁺ NK`, `CD56⁺CD16⁺ NK`, `CD56⁻CD16⁻ NK`), locked with identical `coord_fixed(ratio = 1)`, identical `xlim/ylim` (`[-4.8, 5.0] × [-14.8, 4.4]`), and external right legends so both point-cloud frames match 1:1 in physical geometry.
   - `11I`: Real `FCGR3A` and `NCAM1` horizontal stacked violins across all 4 PB NK subsets.
   - `11J`: Cytotoxic marker density profiles across all 5 frozen cytotoxic genes present in PB `expr_key` (`GNLY, GZMB, PRF1, NKG7, KLRD1`; `CTSW, GZMA, GZMH, GZMK, GZMM` absent from the 51-gene thin matrix and not fabricated).
   - **S11K Omission Disclosure (aligned with `01_analysis/panel_data_contract.yaml` `thin_object_omitted`)**: Frozen `pb_tnk_thin.rds$expr_key` is `51 × 233,323` with `0` rows for the 35-gene KIR/KLRC/NCR NK receptor family (`S11K`); honestly omitted without grey placeholder boxes or fabricated genes.
   - `11L`: PB NK/cytotoxic subcluster `R(o/e)` multi-line plot across 3 displayed subclusters (`PBNK_3`, `PBNK_2`, `PBNK_7`), explicitly annotated as **`Global 8×10 χ² P < 2.2e−16`** reading frozen `roe_tables.rds$PB_TNK$chisq_p` (full PB T/NK 8 diseases × 10 subclusters contingency test; zero inline stat calls).
3. **S11M & S11N (`data_small/pb_mye_thin.rds` `CD86` & `data_small/pb_tnk_thin.rds` `CD28`)**:
   - Side-by-side feature UMAPs (`11M`) and 1-gene bubble dotplots (`11N`) binding real frozen `CD86` in PB Myeloid (`PBMye_0..11`) and real frozen `CD28` in PB T/NK (`PBNK_0..9`).
4. **S11O (`data_small/s14_spottedpy_native_distances_raw.tsv` + `data_small/s14_spottedpy_distances.tsv`)**:
   - Native `SpottedPy 0.1.3` narrow-portrait minimum distance boxplots contrasting `CNBP⁺ macrophage hotspots` vs `coldspots` toward `RGS10⁺ T hotspots` on public `GSE228972` PsA slides using `coord_cartesian` over 100% unfiltered observations (`GSM7146857`: `n = 383/439`, frozen `wilcox_p = 7.17e-129` -> `P < 2.2e-16`; `GSM7146858`: `n = 234/294`, frozen `wilcox_p = 1.20e-91` -> `P < 2.2e-16`; zero inline stat calls; `SDY2213` 4 RA slides excluded per Gate 1 Option B).
