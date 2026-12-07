# Figure 6 Companion Methodological Notes & Disclosures (`2025-sun-hcc-cacnb1`)

> **Iron Law 7A Canvas Purity**: All WGCNA parameterization, module-color mapping notes, sample/gene denominators, and GO BP exact denominators, gene universe, and q-value ranges are disclosed here rather than overlaid onto the figure canvas.

## 1. TCGA-LIHC WGCNA Cohort & Parameter Provenance
- **Cohort & expression matrix**: `TCGA-LIHC` bulk RNA-seq primary tumors (`n = 371` samples in frozen `data_small/objects/tcga_lihc_expr_mbds.rds`, SHA-256 `7482ea29bdfd3beedcf3f4d8c3cb2d091c2f105c22cc89532e3784436ce058ae`; `20,530` input genes filtered to top **`5,000` MAD genes** for WGCNA network construction at soft-thresholding power `β = 10`, seed `42`, `runs/fig06_07_receipt.json`).
- **Co-expression modules (`6` modules, `data_small/fig06_wgcna_module_trait.tsv`)**:
  - `grey` (unassigned): `n = 2,687`, `r = 0.7226`, `p = 3.79e-61`, `BH FDR = 2.27e-60`
  - **`turquoise` (`positive_MBDS_module`)**: `n = 847`, `r = 0.6890`, `p = 1.55e-53`, `BH FDR = 4.65e-53`
  - `brown`: `n = 386`, `r = 0.3910`, `p = 5.28e-15`, `BH FDR = 7.37e-15`
  - `blue`: `n = 593`, `r = 0.3902`, `p = 6.14e-15`, `BH FDR = 7.37e-15`
  - `green`: `n = 214`, `r = 0.0969`, `p = 6.23e-02`, `BH FDR = 6.23e-02`
  - **`yellow` (`negative_MBDS_module`)**: `n = 273`, `r = −0.5180`, `p = 7.44e-27`, `BH FDR = 1.49e-26`
- **Module color naming note**: Because WGCNA assigns arbitrary color labels by descending module size, the strongest positive MBDS-correlated ECM module (`n = 847`, `r = 0.6890`) is labeled **`turquoise`** (biologically corresponding to `Brown`, `n = 848`, `r = 0.58`, in Sun et al.), and the strongest negative MBDS-correlated hepatic metabolism module (`n = 273`, `r = −0.5180`) is labeled **`yellow`** (biologically corresponding to `Blue`, `n = 465`, `r = −0.61`, in Sun et al.). Panel titles honestly report the replicated module names (`Turquoise module`, `Yellow module`).

## 2. Panel-by-Panel Provenance & Exact Denominators
- **Panel 6A (Precomputed ME dendrogram + native `ComplexHeatmap` 1×6 MBDS trait strip)**:
  - Dendrogram branches and leaf order (`grey, turquoise, blue, brown, green, yellow`) read strictly from Stage 5 frozen **`data_small/fig06a_me_dendrogram_segments.tsv`** and **`data_small/fig06a_me_dendrogram_leaves.tsv`** (zero on-the-fly `hclust()`).
  - Trait heatmap rendered via true native **`ComplexHeatmap::Heatmap()`** with locked cell geometry **`11.2 mm × 25.0 mm`** (aspect **`0.448`** matching the independently measured 400-DPI original cell aspect anchor **`0.440`**, `Δ = 1.8%`), displaying exact frozen `r(p)` text with Unicode true minus (`−`) and uncrossed downward arrows to `6B` (`turquoise`) and `6C` (`yellow`).
- **Panels 6B–6C (`MM` vs `GS` continuous filled 2D KDE contours + precomputed OLS)**:
  - Rendered strictly from Stage 5 frozen **`data_small/fig06bc_mm_gs_kde_grid.tsv`** (`100 × 100` precomputed 2D density grid per module, plotted as continuous multi-ring `geom_contour_filled()` + `geom_contour()`) and **`data_small/fig06bc_mm_gs_ols_line.tsv`** (precomputed OLS trend lines across 100% of module genes: `turquoise` `n = 847`, `r = 0.6260, p = 2.44e-93`; `yellow` `n = 273`, `r = −0.7976, p = 1.96e-61`). Zero on-the-fly KDE or OLS calls in panel scripts.
  - Panel boxes are `gtable`-locked to identical physical dimensions (`114.0 pt × 104.0 pt`, `0.000%` drift).
- **Panels 6D–6E (Top 10 GO Biological Process bar charts — Full Denominators & Gene Universe)**:
  - Rendered from frozen `data_small/fig06_go_brown_blue.tsv` (upstream native `clusterProfiler::enrichGO()` object `data_small/objects/fig06_go_enrich.rds`, SHA-256 `62d1a383acac4285613d492a419db03c1cbfcde4e51f8834402d7759f53abcdd`; `org.Hs.eg.db` GO Biological Process gene universe background **`N = 18,805` annotated genes**):
    - **`Turquoise module` (`6D`)**: **`727`** GO-BP-annotated module genes (`GeneRatio` denominator `727` out of `847` module genes; background `18,805`); **`903`** GO BP terms passed native significance filtering (`q = 7.42e-44` to `3.67e-02`, `−log10(q) = 43.13` to `1.43`), from which the **top 10** terms are displayed (`extracellular matrix organization` `87/727` through `response to fibroblast growth factor` `33/727`, `q = 7.42e-44` to `7.32e-12`).
    - **`Yellow module` (`6E`)**: **`242`** GO-BP-annotated module genes (`GeneRatio` denominator `242` out of `273` module genes; background `18,805`); **`434`** GO BP terms passed native significance filtering (`q = 3.51e-31` to `3.85e-02`, `−log10(q) = 30.45` to `1.41`), from which the **top 10** terms are displayed (`small molecule catabolic process` `48/242` through `cellular catabolic process` `40/242`, `q = 3.51e-31` to `1.79e-25`).
  - Both panels lock identical y-label corridor width (`214.0 pt`) and bar-panel width (`132.0 pt`) via `gtable` (`0.000%` horizontal alignment drift).

## 3. Plan A Decoupling & Cross-Wave Isolation
- All 5 atomic scripts (`src/panels/fig06/fig06_A.R` .. `fig06_E.R`) execute **zero statistical hypothesis tests**, **zero on-the-fly hclust/KDE/OLS**, and source isolated `src/theme_tokens_wave2.R`. Composed losslessly at 1:1 scale via `PyMuPDF` (`runs/fig06.pdf`, `10.5 × 5.8 in`).
