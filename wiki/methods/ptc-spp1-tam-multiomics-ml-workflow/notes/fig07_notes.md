# Fig. 7 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/fig07.{pdf,png}` publication-pure (zero grey subtitles, zero red/grey QA disclaimer banners across all 16 panels `A–P`), all feature-funnel rules, anti-leakage cross-validation boundaries, pROC fixed-direction assertions, Top-5 test metrics, and cross-platform calibration notes are documented verbatim here from frozen Step 09 tables (`data_small/fig07/*.tsv` and `runs/step09_split_receipt.json`, SHA-256 `c49f391d3022bdfb58ba6d7c487bf76de68d35e889abdb5f452e4091c9ef2457`).

---

## Panel A — Feature Selection Funnel & 12-Algorithm UpSet (`fig07_feature_selection_upset.tsv`)
- **3-stage funnel**: `422` union `SPP1⁺ TAMs` markers (`300` scRNA-seq top markers $\cup$ `152` spatial transcriptomics markers) $\rightarrow$ `382` genes present in common bulk RNA-seq/microarray expression matrices $\rightarrow$ **`175` stable genes** passing bootstrap stability selection (`P < 0.05` in `> 800 / 1,000` `80%` subsampling iterations).
- **12-algorithm UpSet**: Collapsing the 22 base learners (`Stepglm` forward/backward/both and `Enet` $\alpha = 0.1\dots 0.9$) into 12 algorithm families yields **`31` unique intersection combinations** across the `175` stable genes; Panel A displays the **Top 14 intersections** (bar counts `30, 26, 16, 13, 11, 10, 8, 8, 7, 5, 5, 4, 4, 3`), including the **5 consensus genes selected by all 12 algorithms** (`ATP6V1B2, IFNGR1, LGMN, SOD3, SULF1`).

---

## Panel B — 111 ML Algorithm Combinations Across 4 Evaluation Columns (`fig07_111_models_auc.tsv`)
- **Fixed ROC direction (zero flipping)**: All 111 models are evaluated with `pROC::roc(..., levels = c(0, 1), direction = "<")`. Models with `AUROC < 0.50` on external cohorts are preserved honestly without sign flipping:
  - `Train` (`TCGA_train`, `n = 318`): range `0.7069–1.0000` (`0` models `< 0.50`)
  - `Test` (`TCGA_test`, `n = 137`): range `0.6724–0.8014` (`0` models `< 0.50`)
  - `Meta(B)` (`MetaPTC_batch`, batch-dependent unlabeled ComBat/within-cohort z-score exploratory track, `n = 33`): range `0.3985–0.7481` (`15` models `< 0.50`)
  - `Meta(F)` (`MetaPTC_frozen`, strict single-sample train-frozen generalization track, `n = 33`): range `0.2650–0.7932` (`8` models `< 0.50`)
  - `Nested OOF` (Track B leak-free inner-fold out-of-fold validation on `TCGA_train`): range `0.4926–0.7075` (`1` model `< 0.50`; **`Ridge`** ranks #1 at `OOF = 0.7075`).
- **Ranking & color anchor**: Rows are ordered descending by the exploratory 3-cohort mean `auc_mean_train_test_meta_batch` (`0.6196–0.8093`, shown in the right `Mean AUC` barplot) to mirror the original paper's ranking structure, while the heatmap explicitly juxtaposes `Meta(B)` against strict single-sample `Meta(F)` on an untruncated `[0.25, 1.00]` ramp anchored at `0.50` (random chance).

---

## Panels C–G — Top-5 Exploratory Models on Independent `TCGA_test` (`n = 137`, `68` pN1 / `69` pN0)
- **Source table**: `data_small/fig07/fig07_top5_roc_pr_dca_cal_thresh.tsv` (precomputed curves across 4 cohorts × 5 models = `20/20` valid DCA curve sets).
- **Exact `TCGA_test` performance metrics**:

| Model (Exploratory Top-5) | `TCGA_train` AUROC | `TCGA_test` AUROC | `TCGA_test` AUPRC (Panel D) | `Meta(B)` AUROC | `Meta(F)` AUROC | Track B OOF | `TCGA_test` DCA Raw NB Range |
|---|---:|---:|---:|---:|---:|---:|---|
| `Stepglm[backward]+XGBoost` | `0.978` | `0.755` | `0.731` | `0.695` | `0.500` | `0.667` | `-0.046 .. 0.496` |
| `Stepglm[both]+XGBoost` | `0.978` | `0.755` | `0.731` | `0.695` | `0.500` | `0.667` | `-0.046 .. 0.496` |
| `Stepglm[both]+GBM` | `0.893` | `0.782` | `0.761` | `0.733` | `0.545` | `0.664` | `-0.023 .. 0.496` |
| `Stepglm[backward]+GBM` | `0.897` | `0.777` | `0.762` | `0.726` | `0.607` | `0.674` | `-0.008 .. 0.496` |
| `glmBoost+RF` | `1.000` | `0.779` | `0.690` | `0.549` | `0.444` | `0.677` | `-0.052 .. 0.496` |

- **Panel D (PR / AUPRC definition)**: `TCGA_test` AUPRC values printed on Panel D (`0.731, 0.731, 0.761, 0.762, 0.690`) are computed directly in `src/panels/fig07/fig07_D.R` from the frozen PR curve points in `fig07_top5_roc_pr_dca_cal_thresh.tsv` sorted ascending by Recall (`arrange(model, x)`) using exact trapezoidal integration $\sum \Delta x_i \cdot (y_i + y_{i+1})/2$ (`sum(diff(x) * (head(y, -1) + tail(y, -1)) / 2)`).
- **Panel E (DCA)**: Drawn natively via `rmda::plot_decision_curve(..., cost.benefit.axis = FALSE, standardize = TRUE, confidence.intervals = FALSE)` paired with native `rmda:::Add_CostBenefit_Axis(line = 2.60)` directly from the frozen `TCGA_test` Net Benefit curves normalized by test prevalence $\rho = 68/137 = 0.49635$ (`sNB = NB / \rho`), reclaiming `rmda`'s hardcoded `par(mar = c(7.5, 4, 3, 2) + 0.1)` margin so the plot fills Panel E vertically while restoring all 6 dual bottom X-axis ticks (`1:100, 1:4, 2:3, 3:2, 4:1, 100:1`) for `High Risk Threshold` and `Cost:Benefit Ratio`. The Y-axis display range `[-0.13, 1.02]` fully encloses all 5 models' standardized net benefit curves on `TCGA_test` without clipping (including the lowest negative tail at `−0.1046`), whereas the `Treat All` reference line below `−0.13` at extreme high thresholds is clipped at the lower axis boundary.
- **Panels F & G (Schema transparency)**: `data_small/fig07/fig07_best_model_preds_cm.tsv` stores sample-level probabilities for 3 nominated models (`Ridge`, `glmBoost+RF`, `Stepglm[backward]+XGBoost`), whereas the 5 exploratory Top-5 models are stored as precomputed curve summaries in `fig07_top5_roc_pr_dca_cal_thresh.tsv`. Accordingly, Panel F honestly renders the 4 threshold-performance facets without fabricating a left marginal density strip, and Panel G faithfully renders the frozen decile-binned calibration curves without synthetic LOESS confidence ribbons.

---

## Panels H–P — Track B Primary Frozen Model (`Ridge`, Locked Threshold `0.539`)
- **Model & split lock (`runs/step09_split_receipt.json`)**: Stratified patient-level `70/30` split (`seed = 42`, `0` patient overlap between `TCGA_train`, `TCGA_test`, and `Meta-PTC`). **`Ridge`** was selected strictly by Track B leak-free nested out-of-fold AUROC (`OOF = 0.7075`), with Youden threshold **`0.539351` (`0.539`)** frozen on `TCGA_train` OOF predictions and never re-tuned on test or external cohorts.
- **Exact cohort metrics (`fig07_best_model_preds_cm.tsv` & `step09_frozen_generalization_summary.tsv`, `B = 1,000` bootstrap CIs)**:

| Cohort (Panels) | `n` (`pN1` / `pN0`) | Wilcoxon `P` (Prob) | AUROC (95% CI) | CM (`TN / FN / FP / TP`) | Sens | Spec | Prec | Rec | F1 | Acc | Kappa |
|---|---:|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `TCGA (Training)` (`H–J`) | `318` (`157` / `161`) | `< 2.2e-16` | `0.786 (0.737–0.836)` (DeLong) | `115 / 48 / 46 / 109` | `0.694` | `0.714` | `0.703` | `0.694` | `0.699` | `0.704` | `0.409` |
| `TCGA (Testing)` (`K–M`) | `137` (`68` / `69`) | `9.67e-09` | `0.784 (0.704–0.860)` (Boot) | `50 / 23 / 19 / 45` | `0.662` | `0.725` | `0.703` | `0.662` | `0.682` | `0.693` | `0.387` |
| `Meta-PTC (Frozen)` (`N–P`) | `33` (`19` / `14`) | `0.212` | `0.632 (0.444–0.826)` (Boot) | `0 / 1 / 14 / 18` | `0.947` | `0.000` | `0.562` | `0.947` | `0.706` | `0.545` | `-0.060` |

- **Panel P cross-platform calibration disclosure**: Under strict single-sample preprocessing (`within-sample across-gene z-score` on microarray vs `TCGA within-gene across-sample z-score` on RNA-seq), predicted probabilities on `Meta-PTC (Frozen)` shift upward (`range 0.506–0.699`), causing all 14 `pN0` cases to exceed the uncalibrated TCGA-frozen threshold `0.539` (**`Spec = 0.000`**, `Sens = 0.947`, `Kappa = -0.060`) despite retained positive ranking discrimination (`AUROC = 0.632 [0.444–0.826]`). Exploratory batch-normalized `MetaPTC_batch` comparison (`AUROC = 0.609 [0.412–0.818]`, `Sens = 0.526`, `Spec = 0.786`, `Acc = 0.636`, `Kappa = 0.295`) is archived separately in `step09_exploratory_batch_cohort_comparison.tsv`.
