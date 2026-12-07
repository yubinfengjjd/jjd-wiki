# Fig. 3 Companion Methodological & Provenance Disclosure (`2025-sun-hcc-cacnb1`)

> **Iron Law 7A Separation**: The publication artwork (`runs/fig03.pdf`) preserves a clean journal canvas with zero uninvited grey disclaimers. All anti-leakage boundaries, apparent vs nested-CV AUC disclosure, cohort-role distinctions, and `GSE130970` external-independence metadata checks are transparently disclosed here.

## 1. Upstream Frozen Provenance
- **Source paper**: Sun et al., *International Journal of Biological Macromolecules* 308 (2025) 142315
- **Stage 5 receipt**: `runs/fig01_03_receipt.json` (`seed = 42`, T2-Omics PASS `1fe3cc4c`)
- **Native RDS objects**:
  - `data_small/objects/fig03_gmm_mclust.rds` (`Mclust` 1D GMM, `G = 9`, `modelNames = "V"`, `65,535` LR models)
  - `data_small/objects/fig03_best_lr_model.rds` (`SHA-256: 13001710089d1d087d13c2f2fc297c02f18b872c863741b8a19200b1744ddbe2`, 13-gene logistic regression model + `GSE49541` locked scaler)
- **Compute-Plot Decoupling (Plan A)**: Zero statistical hypothesis tests or model refitting in `src/panels/fig03/*.R`.

## 2. Training Apparent AUC vs. True Nested 5-Fold Out-of-Fold (OOF) AUC (Panels A–C)
- **Training cohort (`GSE49541`, `n = 72`: `40` F0–1 vs `32` F3–4)**: All `2^16 - 1 = 65,535` subsets of the 16 MBDS genes were fit inside `GSE49541` using within-sample z-normalization across the 16 genes followed by `GSE49541`-locked column standardization, then partitioned into 9 clusters (`C1`–`C9`, `C9 = 5,590` models).
- **Panel A deterministic vector rendering**: All `65,535` models were used to compute exact cluster centroids and 1.45-SD covariance ellipses; for clean vector legibility, Panel A renders a deterministic stratified subset (`seed = 42`, `800` models per cluster plus all per-cluster `x`/`y` extrema, preserving exact cluster boundaries and relative density). Panel B (`ggridges`) and Panel C (`C9 = 5,590` models) use the full unthinned distribution.
- **Training Apparent AUC (resubstitution optimism)**: Best 13-gene LR model (`GLIS2, FSTL3, ADAMTSL2, RHBDF1, RECQL4, AIG1, BTF3, MRPL40, ACOT13, PECR, C11orf1, HEBP2, ANGPT2` — exact list in `fig03_best_lr_model.rds`) achieves **Training Apparent AUC = `0.8953` (95% CI: `0.8240–0.9666`)**.
- **True Strict Nested 5-Fold OOF CV AUC (`data_small/fig03_nested_cv_oof_predictions.tsv`)**: Performing the full scaler + 65,535-subset selection strictly inside each training fold yields **Nested 5-Fold OOF AUC = `0.6516` (95% CI: `0.5228–0.7803`)**, quantifying substantial in-sample model-selection optimism (`ΔAUC = 0.2437`). Panel C's inset ROC displays ONLY the two true empirical curves (solid black Apparent ROC and dashed crimson Nested OOF ROC, with zero synthetic CI shading) alongside both AUC and 95% CI pairs.

## 3. Cohort Role Distinction: Discovery-Overlap Reproduction vs. External Validation (Panels D–I)
- **Exact empirical ROC curve vs. 95% CI band provenance (Panels D–F)**: The solid black center step ROC curve is read directly from `data_small/fig03_validation_empirical_roc.tsv` (trapezoidal integration strictly equals `0.697232 / 0.618462 / 0.680707`, `|Δ| < 1e-15`), overlaid on the sky-blue 95% pointwise bootstrap sensitivity CI ribbon from `data_small/fig03_validation_roc_curves.tsv`.
- **Panel D & G (`GSE135251`, `n = 153`: `85` F0–1 vs `68` F3–4)**: Explicitly labeled **`Discovery Overlap`** (NOT strictly independent external validation) because `GSE135251` participated in upstream MBC1/MBC2 subtyping and MBDS 16-gene signature discovery (Fig. 1–2).
  - Locked GMM-LR model AUC = **`0.697` (95% CI: `0.614–0.780`)** vs comparators: `ECM assembly` `0.680` (`0.595–0.765`), `Fibroblast activation` `0.792` (`0.719–0.864`), `HSC abundance` `0.736` (`0.655–0.817`).
- **Panel E & H (`GSE162694`, `n = 85`: `65` F0–1 vs `20` F3–4)**: Explicitly labeled **`Discovery Overlap`** (participated in upstream MBC1/MBC2 and MBDS discovery).
  - Locked GMM-LR model AUC = **`0.618` (95% CI: `0.473–0.764`)** vs comparators: `ECM assembly` `0.761` (`0.643–0.879`), `Fibroblast activation` `0.834` (`0.735–0.932`), `HSC abundance` `0.831` (`0.726–0.935`).
- **Panel F & I (`GSE130970`, External Validation)**:
  - **Independence verification boundary (`data_small/fig03_gse130970_independence_audit.tsv`)**: Public GEO metadata confirms distinct GEO accession (`GSE130970`), submitting institution (`HemoShear Therapeutics, USA` vs Duke / Newcastle / Harvard), sequencing platform (`Illumina HiSeq 2500`), and `0` BioSample ID overlap with `GSE49541`, `GSE135251`, or `GSE162694`. However, because GEO metadata is de-identified, individual patient-level cross-registry overlap cannot be 100% exhaustively ruled out from public metadata alone.
  - **Primary NAFLD-only endpoint (`steatosis >= 1`, plotted in Panels F & I)**: Excludes `8` samples with `steatosis = 0` (leaving **`n = 62`**: `46` F0–1 vs `16` F3–4), yielding GMM-LR AUC = **`0.6807` (95% CI: `0.5198–0.8416`)** vs `ECM assembly` `0.804` (`0.671–0.938`), `Fibroblast activation` `0.762` (`0.625–0.899`), `HSC abundance` `0.818` (`0.694–0.942`).
  - **All-sample sensitivity arm (including `steatosis = 0`)**: **`n = 69`** binary F0–1/F3–4 samples, yielding GMM-LR AUC = **`0.6899`**. Note that GEO's `6` histologically "normal" samples and the `8` samples with `steatosis = 0` represent **distinct metadata definitions** (`2` additional non-steatotic subjects with non-zero histological annotation), disclosed verbatim per T2 audit.
