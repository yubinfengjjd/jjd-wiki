# Fig. 2 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/fig02.{pdf,png}` publication-pure (zero grey subtitles, footnotes, or QA disclaimers on Panels `A–O`), all single-donor caveats, de novo MP8 vs. paper MP8 signature attribution, `infercnvpy` Windows substitution & quantile saturation limits, independent scoring-algorithm cap bounds, Monocle2 branch-node topology note, and CancerSEA RRA tested/untested accounting are archived verbatim here from `data_small/fig02/` and `data_small/step04_epi_annotated.rds`.

---

## 1. Cohort & Donor Structure (Global Disclosure for Panels `A–O`)

- **Epithelial / malignant compartment (`step04_epi_annotated.rds`, `n = 2,528` cells across 5 samples / 3 patients)**:
  - `ANT`: 2 donors (`P01`, `P03`); `Tumor(LN−)`: 2 donors (`P01`, `P03`); **`Tumor(LN+)`: `n = 1` biological donor (`P02`)**.
- All `Tumor(LN+)` vs. `Tumor(LN−)` / `ANT` and epithelial-subtype score distributions in Panels `D`, `I`, `J`, `K`, and `N` are **cell-level descriptive comparisons** (`n = 2,528` cells; `3` donors, `LN+ n = 1` donor `P02`).

---

## 2. Panel-by-Panel Methodological & Exact Numeric Disclosures

- **Panel A (GeneNMF Consensus Metaprograms `MP1–MP8` Similarity Heatmap + Gene Table)**:
  - **De novo MP8 vs. Paper MP8 signature**: De novo `MP8` comprises **`35` genes** (`data_small/fig02/fig02_mp_genes.tsv`) and shares **`17/37` genes** with the published **`37`-gene paper MP8 signature**. Specifically, the **published `37`-gene MP8 signature is used for the UCell scoring analyses in Panels `2B–2D`**, whereas **Panel `2E` Hallmark ORA is derived from the de novo `35`-gene MP8 gene set**.
- **Panel D (`MP8` UCell Score Violin by Tissue Group)**:
  - Cell-level descriptive distribution across `ANT`, `Tumor(LN−)`, and `Tumor(LN+)` (`3` donors; `LN+ n = 1` donor `P02`).
- **Panel G (Full-Chromosome Inferred CNV Heatmap — `infercnvpy`)**:
  - Executed via **`infercnvpy`** (`data_small/fig02/fig02_infercnv_matrix.tsv`, `2,000` sampled cells × `1,292` genomic bins; R `infercnv`/JAGS is unavailable on native Windows).
  - Reference baseline is centered at **`0`**; diverging blue–white–red color scale is **symmetrically saturated at `q98.5(|CNV|) = ±0.146`** (`0.1458`); **full uncapped CNV range is `−0.25` to `+0.51`** (`−0.2468` to `+0.5066`).
- **Panel H (`nTFCs` & `MP8` t-SNE Feature Maps — Independent Scoring Algorithms)**:
  - Top (`nTFCs`): scored via Seurat **`AddModuleScore`**, clipped at **`q2–q98 = −1.98` to `+2.84`** (`−1.9819` to `2.8367`); full uncapped range = **`−2.18` to `+3.67`** (`−2.1792` to `3.6650`).
  - Bottom (`MP8`): scored via **`UCell`**, clipped at **`q2–q98 = 0.10` to `0.70`** (`0.0971` to `0.6961`); full uncapped range = **`0.00` to `0.78`** (`0.0000` to `0.7833`).
- **Panel I (Epithelial Subtype `Ro/e` Tissue Enrichment Heatmap)**:
  - Computed on the 6 epithelial subtypes (`group_level == "epi_subtype"`, `data_small/fig02/fig02_epi_roe.tsv`); **observed uncapped maximum `Ro/e = 2.78`** (`2.776165`) corresponds to **`FN1+ Malig × Tumor(LN−)`**.
  - **Donor boundary**: `Tumor(LN+)` column reflects **`n = 1` biological donor (`P02`)** and is descriptive only.
- **Panels J & K (`CytoTRACE2` & `CancerSEA_Stemness` UCell Score Violins)**:
  - Cell-level descriptive distributions across 6 epithelial subtypes (`n = 2,528` cells; `3` donors, `LN+ n = 1` donor `P02`).
- **Panels L & M (Monocle2 `DDRTree` Pseudotime Trajectory, Ridges & Marker Trajectories)**:
  - Computed from `data_small/fig02/fig02_monocle2_epi_cds.rds` (`2,528` epithelial cells).
  - **Topology note**: The frozen small-data Monocle2 recompute yields **`1` branch node (`Y_12`)**, whereas the original publication's full-cohort trajectory reported **`2` branch nodes**; pseudotime ordering from `nTFCs` toward `TM4SF1+ Malig` and `CD44` / `CAV1` / `EPCAM` dynamics remain concordant.
- **Panel N (`irGSEA::irGSEA.bubble` — CancerSEA Pathway Enrichment Across 5 Malignant Subtypes)**:
  - Encodes **nominal RRA `p`-values** (`data_small/fig02/fig02_irgsea_cancersea.rds`, 14 CancerSEA pathways × 5 malignant subtypes × 2 directions = `140` directional cells):
    - **`84` tested directional cells**: **`10` nominal `p < 0.05`**, **`6` `BH-FDR < 0.05`**, and **`74` tested non-significant (`p ≥ 0.05`, teal dots)**.
    - **`56` untested / no-RRA-record directional cells**: explicitly rendered as grey `×` marks (with matching pure-black legend key `untested / no RRA record`) to distinguish absent RRA tests from tested `p ≥ 0.05` cells.
