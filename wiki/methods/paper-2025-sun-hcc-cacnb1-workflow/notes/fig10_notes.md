# Figure 10 Companion Disclosure Notes (Sun et al., *IJBM* 2025 — `2025-sun-hcc-cacnb1`)

> Per Iron Law 7A (Canvas Purity & Layered Disclosure), `runs/fig10.pdf` / `runs/fig10.png` contain only publication-grade elements matching the original figure typography and layout without added canvas disclaimers. All Random Forest hyperparameters, pan-cancer cohort inclusion/exclusion criteria, double-precision p-value underflow handling, and multiple-testing adjustments are documented here and indexed alongside frozen `data_small/` artifacts in `runs/wave4_sha256_manifest.json`.

## 1. 500-Tree Random Forest Hallmark Importance Analysis (Panels 10A–10B)
- **Model Specification & Convergence (`data_small/fig10_rf500_oob_error.tsv`)**: Regression Random Forest (`ntree = 500`, deterministic seed locked in Stage 5/T2) predicting `MBDS` from `10` cancer hallmark ssGSEA pathway scores across the `n = 9,676` pan-cancer solid-tumor cohort. Out-of-bag mean squared error (`oob_mse`) converged smoothly from `0.04067` (tree 1) to **`0.01955`** (tree 500).
- **Hallmark Importance Ranking (`data_small/fig10_rf500_hallmark_importance.tsv`)**: Ranked by permutation `%IncMSE` (`importance_inc_mse`) across all 10 hallmarks:
  1. `OXPHO` (`117.39`, IncNodePurity `51.55`)
  2. `Cell cycle` (`72.73`, IncNodePurity `26.85`)
  3. `DNA repair` (`68.49`, IncNodePurity `28.16`)
  4. `EMT` (`64.41`, IncNodePurity **`60.24`**, #1 by IncNodePurity)
  5. `Glycolysis` (`57.27`, IncNodePurity `22.92`)
  6. `Angiogenesis` (`49.14`, IncNodePurity `40.13`)
  7. `Immune response` (`48.06`, IncNodePurity `22.30`)
  8. `Hypoxia` (`46.05`, IncNodePurity `24.25`)
  9. `Apoptosis` (`36.81`, IncNodePurity `24.24`)
  10. `Inflammation` (`30.00`, IncNodePurity `22.04`)

## 2. Pan-Cancer 32 Solid Tumors `MBDS` vs `EMT` Correlation (Panels 10C–10D)
- **Cohort Construction & Exclusion Boundary (`data_small/fig10_pancancer_32cancers_mbds_emt.tsv`, `data_small/objects/fig10_pancancer_scores.rds`)**: Includes **`n = 9,676` unique primary solid-tumor patients** (`TCGA` barcode sample type `01`, deduplicated to 1 primary tumor per patient) spanning **32 TCGA solid-tumor types** (`ACC` through `UVM`). **`LAML` (Acute Myeloid Leukemia, non-solid hematologic malignancy) is explicitly excluded**.
- **Full-Cohort Rendering (Zero Subsampling)**: Both Panel 10C and Panel 10D render **all `9,676 / 9,676` unique primary tumors directly** in lossless vector PDF without downsampling or point omission.
- **Plan A Zero-Fitting Compliance**:
  - **Panel 10C**: Consumes pre-frozen OLS regression line + 95% pointwise confidence band from `data_small/fig10c_pancancer_ols.tsv` (`200` grid points, `df = 9,674`) and pre-frozen top (`MBDS`) and right (`EMT`) marginal kernel density curves from `data_small/fig10c_pancancer_marginal_density.tsv` (`512` rows) rendered via pure `geom_polygon()` — zero on-the-fly `lm()`, `geom_smooth()`, or `geom_density()`.
  - **Panel 10D**: Consumes frozen per-cancer `pearson_r` and `pearson_p` from `data_small/fig10_pancancer_32cancers_corr.tsv` and directly reads pre-frozen OLS regression trend-line endpoints (`x_start, y_start, x_end, y_end`) from **`data_small/fig10d_32cancers_ols_lines.tsv`** — zero on-the-fly `mean()`, `sd()`, `lm()`, or `geom_smooth()`.
- **Double-Precision `p`-Value Underflow Disclosure (`Panel 10C`)**: Across all `n = 9,676` tumors, `MBDS` and `EMT` correlate strongly (`Pearson r = 0.4184`, `df = 9,674`, `t = 45.30`; `Spearman rho = 0.4007`). The exact two-sided `p`-value (`< 10^{-400}`) underflows IEEE-754 double precision (`0.0` in raw R `cor.test()` output). Panel 10C therefore reports **`p < 1e−300`** honestly rather than `p = 0`.
- **Per-Cancer Summary & Multiple-Testing Control (`data_small/fig10_pancancer_32cancers_corr.tsv`, Benjamini–Hochberg FDR across 32 cancers)**:
  - Strongest positive correlations: **`CHOL`** (`n = 36, r = 0.6746, p = 6.43e−06, BH q = 8.57e−06`), **`PRAD`** (`n = 497, r = 0.6496, p = 6.65e−61, q = 2.13e−59`), **`BLCA`** (`n = 408, r = 0.6475, p = 7.34e−50, q = 1.17e−48`), **`TGCT`** (`n = 134, r = 0.6438, p = 4.82e−17, q = 1.03e−16`), and **`LIHC`** (`n = 371, r = 0.6369, p = 1.32e−43, q = 1.06e−42`).
  - `29 / 32` solid tumors pass `BH FDR < 0.05` (`28` positively correlated; **`LGG`** significantly negatively correlated `n = 515, r = −0.1459, p = 9.00e−04, q = 1.11e−03`). Three cohorts are non-significant (`BH FDR >= 0.05`): **`DLBC`** (`r = 0.2526, p = 0.0833, q = 0.0888`), **`SKCM`** (`r = 0.1110, p = 0.264, q = 0.273`), and **`GBM`** (`r = 0.0396, p = 0.627, q = 0.627`).
