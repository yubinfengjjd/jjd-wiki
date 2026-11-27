# Supplementary Fig. 1 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/sfig01.{pdf,png}` publication-pure (zero grey subtitles, footnotes, or QA disclaimers on Panels `A–D`), all cohort/donor boundaries, `direction == "up"` UpSet filtering alignment, and exact nominal vs. BH-FDR RRA pathway test counts are archived verbatim here from `data_small/step01_scrna_full_qc.rds` and the frozen RDS objects under `data_small/fig01/`.

---

## 1. Cohort & Donor Structure (Global Disclosure)

- **Panel A (Full-Cohort Clustering UMAP)**: Full discovery scRNA-seq cohort (`data_small/step01_scrna_full_qc.rds`, **`28,963` cells across `25` clusters (`0–24`)** spanning all 5 samples / 3 patients: `ANT` 2 donors, `Tumor(LN−)` 2 donors, `Tumor(LN+)` 1 donor `P02`).
- **Panel B (`ANT` Activated Hallmark UpSet)**: `ANT` tissue subset — **2 biological donors** (`Patient 01# ANT`, `Patient 03# ANT`).
- **Panel C (`Tumor(LN−)` Bidirectional Hallmark Bubble)**: `Tumor(LN−)` tissue subset — **2 biological donors** (`Patient 01# Tumor(LN−)`, `Patient 03# Tumor(LN−)`).
- **Panel D (`Tumor(LN+)` Bidirectional Hallmark Bubble)**: `Tumor(LN+)` tissue subset — **`n = 1` biological donor (`Patient 02# Tumor(LN+)`)**; all `LN+` pathway enrichments are descriptive/exploratory.

---

## 2. Panel-by-Panel Methodological & Exact Numeric Disclosures

- **Panel A (Full-Cohort 25-Cluster UMAP — `step01_scrna_full_qc.rds`)**:
  - Unsupervised Seurat clustering UMAP across all **`28,963` QC-passed cells** grouped into **`25` clusters (`0–24`)** prior to major-lineage consolidation in `Fig. 1 B`.
- **Panel B (ANT Activated Hallmark UpSet Plot — `sfig01_irgsea_ant.rds`)**:
  - Underlying ANT RRA test family (`sfig01_irgsea_ant.rds`): **`459` total directional RRA tests**, **`111` nominal `p < 0.05` cell-type × pathway records**, **`82` `BH-FDR < 0.05` records** across 8 major lineages (`ANT`, 2 donors: `P01`, `P03`).
  - **Scientific Alignment Fix (`direction == "up"`)**: Native `irGSEA::irGSEA.upset()` filters only `pvalue < 0.05` and ignores enrichment direction. Matching `Fig. 1 I` and `Fig. 1 J`, `src/panels/sfig01/sfig01_B.R` explicitly subsets `ant_obj$RRA` to **`direction == "up"`**, retaining strictly **`68` nominal `p < 0.05` `direction == "up"` cell-type × pathway records (covering `36` unique Hallmark pathways)** and excluding **`43` `direction == "down"` cell-type × pathway records (covering `29` unique Hallmark pathways)**.
  - Left set-size bars are unified to the shared 8-lineage palette `TOKEN_PAL_FIG1_CT8` from `src/figures/theme_tokens.R` (matching `Fig. 1 B`, `Fig. 1 I`, and `Fig. 1 J`).
- **Panel C (`Tumor(LN−)` Bidirectional Hallmark RRA Bubble Plot — `sfig01_irgsea_ln_neg.rds`)**:
  - Native `irGSEA::irGSEA.bubble(method = "RRA")` encoding nominal RRA `p`-values: **`525` total directional RRA tests**, **`119` nominal `p < 0.05`** (`69` `up` + `50` `down`), **`80` `BH-FDR < 0.05`**.
- **Panel D (`Tumor(LN+)` Bidirectional Hallmark RRA Bubble Plot — `sfig01_irgsea_ln_pos.rds`)**:
  - Native `irGSEA::irGSEA.bubble(method = "RRA")` encoding nominal RRA `p`-values (`LN+ n = 1` donor `P02`): **`363` total directional RRA tests**, **`93` nominal `p < 0.05`** (`45` `up` + `48` `down`), **`70` `BH-FDR < 0.05`**.
