# Fig. 1 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/fig01.{pdf,png}` publication-pure (zero grey subtitles, footnotes, or QA disclaimers on Panels `B–J`), all single-donor caveats, display scaling caps, and exact RRA pathway counts are archived verbatim here from the frozen data tables under `data_small/fig01/` and `data_small/step01_scrna_full_qc.rds`.

---

## 1. Cohort & Donor Structure (Global Disclosure for Panels `B–J`)

- **Discovery scRNA-seq cohort (Zenodo `10.5281/zenodo.22290057`, `data_small/step01_scrna_full_qc.rds`, `28,963` cells across 5 samples / 3 patients)**:
  - `ANT` (adjacent normal thyroid): 2 donors (`Patient 01# ANT`, `Patient 03# ANT`).
  - `Tumor(LN−)` (lymph-node-negative primary PTC): 2 donors (`Patient 01# Tumor(LN−)`, `Patient 03# Tumor(LN−)`).
  - `Tumor(LN+)` (lymph-node-positive primary PTC): **`n = 1` biological donor (`Patient 02# Tumor(LN+)`)**.
- All `Tumor(LN+)` vs. `Tumor(LN−)` or `ANT` comparisons across Panels `G`, `H`, `I`, and `J` are **descriptive / exploratory** (`LN+ n = 1` donor `P02`; no donor-level inferential replication).

---

## 2. Panel-by-Panel Methodological & Exact Numeric Disclosures

- **Panel C (Marker FeaturePlots — 8 Major Lineages)**:
  - Per-gene expression values are **per-gene scaled and upper-capped at the 98th percentile (`q98 cap`)** for visual contrast across the 3×3 Seurat `FeaturePlot` grid (`min`–`max` colorbar in panel).
- **Panel G (Major-Lineage `Ro/e` Enrichment Heatmap + `scDist` Forest Panel)**:
  - `Ro/e` enrichment is computed on the 8 major lineages × 3 tissue groups (`data_small/fig01/fig01_roe.tsv`; overall contingency `chi2 = 2946.53`, `df = 14`).
  - Colorbar is **uncapped and midpoint-anchored at `Ro/e = 1.0`**, spanning up to the **observed uncapped maximum `Ro/e = 2.89`** (`2.8853`, corresponding to **`Throcytes × Tumor(LN+)`**; `LN+ n = 1` donor `P02`).
- **Panel H (Myeloid `scDist` Bidirectional Condition-Difference Barplot)**:
  - Displays top negative (`Higher in Tumor(LN−)`) and positive (`Higher in Tumor(LN+)`) gene contributions from `data_small/fig01/fig01_scdist_myeloid_genes.tsv`; descriptive (`LN+ n = 1` donor `P02`).
- **Panels I & J (`irGSEA::irGSEA.upset` — Activated Hallmark Pathways in `Tumor/LN−` & `Tumor/LN+`)**:
  - `irGSEA::irGSEA.upset()` natively filters only `pvalue < 0.05` regardless of direction; both `src/panels/fig01/fig01_I.R` and `fig01_J.R` explicitly subset `obj$RRA` to **`direction == "up"`** so the UpSet plots strictly reflect **activated** pathways:
    - **`Tumor(LN−)` (`Panel I`, `sfig01_irgsea_ln_neg.rds`)**: `525` total directional RRA tests; `119` nominal `p < 0.05` (`80` `BH-FDR < 0.05`); **`69` `direction == "up"`** (`50` `direction == "down"` excluded).
    - **`Tumor(LN+)` (`Panel J`, `sfig01_irgsea_ln_pos.rds`)**: `363` total directional RRA tests; `93` nominal `p < 0.05` (`70` `BH-FDR < 0.05`); **`45` `direction == "up"`** (`48` `direction == "down"` excluded).
  - Nominal RRA `p < 0.05` threshold follows native `irGSEA.upset` convention (`LN+ n = 1` donor `P02`).
