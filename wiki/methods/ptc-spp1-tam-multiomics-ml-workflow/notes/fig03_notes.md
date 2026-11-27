# Fig. 3 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/fig03.{pdf,png}` publication-pure (zero grey subtitles, footnotes, or QA disclaimers on Panels `A–O`), all single-donor boundaries, exploratory correlation thresholds, uncapped `Ro/e` maxima, Libra DEG winsorization bounds, and cell-level descriptive sample sizes are archived verbatim here from `data_small/fig03/` and `data_small/step05_myeloid_annotated.rds`.

---

## 1. Cohort & Donor Structure (Global Disclosure for Panels `A–O`)

- **Myeloid compartment (`step05_myeloid_annotated.rds`, 11 myeloid subtypes across 5 samples / 3 patients)** and **Macrophage sub-compartment (`n = 1,142` cells across 4 subtypes: `APOC1+ TAM`, `C1Q+ TAM`, `Cycling Mye`, `SPP1+ TAM`)**:
  - `ANT`: 2 donors (`P01`, `P03`; `n = 192` macrophages).
  - `Tumor(LN−)`: 2 donors (`P01`, `P03`; `n = 705` macrophages).
  - `Tumor(LN+)`: **`n = 1` biological donor (`P02`; `n = 245` macrophages)**.
- All `Tumor(LN+)` vs. `Tumor(LN−)` / `ANT` comparisons across Panels `D`, `E`, `F`, `I`, `J`, `K`, `L`, and `N` are **descriptive / exploratory** (`LN+ n = 1` donor `P02`).

---

## 2. Panel-by-Panel Methodological & Exact Numeric Disclosures

- **Panel C (Myeloid 11-Subtype Spearman Correlation Heatmap)**:
  - Computed from `data_small/fig03/fig03_subtype_corr.tsv` (11 myeloid subtypes; `55` unique off-diagonal pairs; hierarchical clustering `ward.D2` with 3 diagonal cluster highlight frames).
  - **Asterisk (`*`) definition**: marks the **top 22% (`q78`) exploratory pairs** with **`Spearman r ≥ 0.81`** (`r_thr = 0.8063`; **`12/55`** unique off-diagonal pairs) — this is an exploratory high-correlation visual threshold, **not** a statistical significance `p`-value.
- **Panel D (Myeloid 11-Subtype `Ro/e` Enrichment Heatmap)**:
  - Computed from `data_small/fig03/fig03_myeloid_roe.tsv`; midpoint-anchored diverging scale centered at `Ro/e = 1.0`, extending uncapped to the **observed maximum `Ro/e = 3.21`** (`3.205789`, corresponding to **`Neut × Tumor(LN+)`**; `LN+ n = 1` donor `P02`).
- **Panel E (`scDist` Forest Plot — `Tumor LN+ vs. LN−` Across 11 Myeloid Subtypes)**:
  - Exploratory perturbation-distance estimates (`LN+ n = 1` donor `P02`; frozen table `data_small/fig03/fig03_myeloid_scdist.tsv`).
- **Panel F (`Libra` Myeloid Differential Expression Volcano — `LN+ vs. LN−`)**:
  - Method: `Libra` Wilcoxon rank-sum test on `data_small/fig03/fig03_libra_ln_deg.tsv` (`14,351` genes; `LN+ n = 1` donor `P02`).
  - **Display winsorization**: **`129` genes** with `|avg_logFC| > 3.6` are winsorized to **`±3.6`** and marked with distinct triangle glyphs (`winsorized (±3.6)` in legend) to preserve readability; **full uncapped `avg_logFC` range is `−7.44` to `+7.31`** (`−7.4381` to `+7.3072`).
- **Panel I (Macrophage M1 vs. M2 Polarization UCell Scatter + LOESS)**:
  - Cell-level exploratory correlation across `n = 1,142` macrophages (`3` donors, `LN+ n = 1` donor `P02`; `data_small/fig03/fig03_macro_m1_m2_hypoxia.tsv`):
    - `ANT` (`n = 192`): `Spearman R = 0.37` (`0.3692`).
    - `Tumor(LN−)` (`n = 705`): `Spearman R = 0.38` (`0.3763`).
    - `Tumor(LN+)` (`n = 245`): `Spearman R = 0.58` (`0.5753`).
- **Panels J & K (`M2 Sig.` & `CancerSEA (hypoxia)` Violin Plots Across 4 Macrophage Subtypes)**:
  - Cell-level descriptive distributions (`n = 1,142` cells; `3` donors, `LN+ n = 1` donor `P02`).
- **Panel L (Split Half-Violin Comparison — `hypoxia`, `M1 Sig.`, `M2 Sig.`)**:
  - Native `gghalves::geom_half_violin()` descriptive comparison between `Tumor(LN−)` (`2` donors) and `Tumor(LN+)` (`1` donor `P02`).
- **Panel N (Immune Function UCell Score Boxplots Across 4 Macrophage Subtypes)**:
  - Cell-level descriptive distributions across 4 macrophage subtypes (`n = 1,142` cells; `3` donors, `LN+ n = 1` donor `P02`); clean whisker boxplots (`outlier.shape = NA` matching original Fig. 3N).
