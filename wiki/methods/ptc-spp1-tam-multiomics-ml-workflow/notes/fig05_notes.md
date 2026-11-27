# Fig. 5 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To preserve publication-grade visual purity on the `runs/fig05.{pdf,png}` canvas (zero grey QA banners, subtitles, or disclaimer footers), all methodological disclosures, cohort denominators, sensitivity analyses, and boundary conditions for **Fig. 5 (Panels A–J)** are documented verbatim here from frozen Step 08 tables (`data_small/fig05/*.tsv`) for `Reviewer-QA` (D5) verification and manuscript Figure Legend drafting.

---

## Panels A & B — TCGA-THCA + GTEx Signature Abundance (`SPP1⁺TAM` & `TM4SF1⁺Malig`)
- **Source table**: `data_small/fig05/fig05_tcga_gtex_abundance.tsv` (`N = 1,167`), `fig05_group_stats_fdr.tsv`, `step08_tcga_paired_sensitivity.tsv`.
- **Normal-source split (displayed on canvas)**: Because cross-cohort GTEx normal thyroid (`n = 653`) and TCGA adjacent normal thyroid (`ANT`, `n = 59`) differ significantly in baseline expression, the two normal sources are displayed separately alongside `pN0` (`n = 230`) and `pN1` (`n = 225`) primary PTC tumors.
- **Asymptotic / continuity-corrected Wilcoxon rank-sum and paired signed-rank tests (`exact = FALSE`, two-sided, matching Step 08; BH-FDR reported)**:
  - **Panel A (`SPP1⁺TAM`)**:
    - `GTEx Normal (n=653, med=1.057)` vs `TCGA ANT (n=59, med=0.937)`: `P = 4.97e-09` (`FDR = 8.71e-09`)
    - `pN0 (n=230, med=1.072)` vs `pN1 (n=225, med=1.130)`: `P = 2.99e-06` (`FDR = 4.66e-06`)
    - `Pooled Normal (n=712, med=1.053)` vs `pN0 (n=230)`: `P = 0.676` (`FDR = 0.676`)
    - `Pooled Normal (n=712, med=1.053)` vs `pN1 (n=225)`: `P = 2.15e-13` (`FDR = 6.01e-13`)
    - **Paired TCGA sensitivity** (`Primary Tumor` vs matched `TCGA ANT`, `n = 59` paired patients; med `1.110` vs `0.937`): Wilcoxon signed-rank `P = 8.114e-07` (`FDR = 8.114e-07`).
  - **Panel B (`TM4SF1⁺Malig`)**:
    - `GTEx Normal (n=653, med=1.135)` vs `TCGA ANT (n=59, med=1.023)`: `P = 6.44e-16` (`FDR = 3.01e-15`)
    - `pN0 (n=230, med=1.266)` vs `pN1 (n=225, med=1.440)`: `P = 2.17e-16` (`FDR = 1.52e-15`)
    - `Pooled Normal (n=712, med=1.129)` vs `pN0 (n=230)`: `P = 2.00e-14` (`FDR = 7.00e-14`)
    - `Pooled Normal (n=712, med=1.129)` vs `pN1 (n=225)`: `P = 1.32e-84` (`FDR = 1.84e-83`)
    - **Paired TCGA sensitivity** (`Primary Tumor` vs matched `TCGA ANT`, `n = 59` paired patients; med `1.390` vs `1.023`): Wilcoxon signed-rank `P = 6.188e-10` (`FDR = 1.238e-09`).

---

## Panels C & F — Co-abundance Spearman Correlation (`TM4SF1⁺Malig` vs `SPP1⁺TAM`)
- **Panel C (TCGA-THCA + GTEx, `N = 1,167`)**: Spearman `R = 0.7077` (displayed `0.71`), `P = 5.37e-178` (`P < 2.2e-16`). Uniform dot size is retained honestly because GTEx samples do not carry an external hypoxia score; no synthetic dot-size encoding was fabricated.
- **Panel F (Meta-PTC Cohort)**:
  - All samples (`N = 331`, including `148` `pNX/NA` tumors shown in muted grey): Spearman `R = 0.8493` (displayed `0.85`), `P = 2.69e-93` (`P < 2.2e-16`).
  - Staged subset excluding `pNX/NA` (`N = 183`: `Normal = 150`, `pN0 = 14`, `pN1 = 19`): Spearman `R = 0.8648` (`0.86`), `P = 4.65e-56` (`P < 2.2e-16`).

---

## Panels D & E — Meta-PTC Cohort Signature Abundance (`SPP1⁺TAM` & `TM4SF1⁺Malig`)
- **Source table**: `data_small/fig05/fig05_meta_ptc_abundance.tsv`, `fig05_group_stats_fdr.tsv`.
- **Cohort denominator**: Valid nodal-stage cohort **`n = 183`** (`Normal = 150`, `pN0 = 14`, `pN1 = 19`), excluding **`148`** tumor samples with `pNX/NA` nodal status from group comparisons.
- **Asymptotic / continuity-corrected Wilcoxon rank-sum tests (`exact = FALSE`, two-sided, matching Step 08)**:
  - **Panel D (`SPP1⁺TAM`)**: `Normal` vs `pN0` `P = 1.63e-05` (`FDR = 2.28e-05`); `Normal` vs `pN1` `P = 3.43e-04` (`FDR = 4.36e-04`); `pN0` vs `pN1` `P = 0.353` (`FDR = 0.380`).
  - **Panel E (`TM4SF1⁺Malig`)**: `Normal` vs `pN0` `P = 1.14e-09` (`FDR = 2.67e-09`); `Normal` vs `pN1` `P = 4.10e-09` (`FDR = 8.21e-09`); `pN0` vs `pN1` `P = 0.353` (`FDR = 0.380`).

---

## Panels G & H — Kaplan–Meier Survival Curves (`OS` & `PFI` Stratified by `pN0` / `pN1`)
- **Source table**: `data_small/fig05/fig05_survival_data.tsv`, `fig05_km_stats_sensitivity.tsv`.
- **Cutpoint definition**: Curves displayed on canvas use the **exploratory same-cohort OS `maxstat` cutpoint = `0.9404` (`0.94`)** for `SPP1⁺TAM` abundance (reused for PFI). Because outcome-optimized cutpoints can inflate Type I error, all **12/12** strata × cutpoint-mode combinations (including the **outcome-blind cohort median cutpoint = `1.1022`**) are audited below:

| Endpoint | Stratum | Cutpoint Mode | Cutpoint | `n` (High / Low) | Events (High / Low) | Log-rank `P` | Log-rank FDR | Cox HR (95% CI) / Note |
|---|---|---|---|---:|---:|---:|---:|---|
| OS | `pN0` | Exploratory `maxstat` | `0.9404` | `229` (`170` / `59`) | `5` (`1` / `4`) | `0.00106` | `0.0127` | `0.065 (0.007–0.579)`, `P=0.014` |
| OS | `pN0` | Outcome-blind median | `1.1022` | `229` (`97` / `132`) | `5` (`0` / `5`) | `0.0561` | `0.182` | NE (`0` high events separation) |
| OS | `pN1` | Exploratory `maxstat` | `0.9404` | `225` (`211` / `14`) | `8` (`8` / `0`) | `0.523` | `0.628` | **NE (`0` low events separation)** |
| OS | `pN1` | Outcome-blind median | `1.1022` | `225` (`131` / `94`) | `8` (`7` / `1`) | `0.102` | `0.244` | `4.878 (0.597–39.83)`, `P=0.139` |
| OS | `all` | Exploratory `maxstat` | `0.9404` | `454` (`381` / `73`) | `13` (`9` / `4`) | `0.0270` | `0.162` | `0.283 (0.086–0.932)`, `P=0.038` |
| OS | `all` | Outcome-blind median | `1.1022` | `454` (`228` / `226`) | `13` (`7` / `6`) | `0.913` | `0.913` | `1.063 (0.357–3.167)`, `P=0.913` |
| PFI | `pN0` | Exploratory `maxstat` | `0.9404` | `229` (`170` / `59`) | `19` (`13` / `6`) | `0.373` | `0.628` | `0.645 (0.244–1.703)`, `P=0.376` |
| PFI | `pN0` | Outcome-blind median | `1.1022` | `229` (`97` / `132`) | `19` (`7` / `12`) | `0.517` | `0.628` | `0.735 (0.289–1.869)`, `P=0.518` |
| PFI | `pN1` | Exploratory `maxstat` | `0.9404` | `225` (`211` / `14`) | `29` (`25` / `4`) | `0.0608` | `0.182` | `0.378 (0.131–1.089)`, `P=0.072` |
| PFI | `pN1` | Outcome-blind median | `1.1022` | `225` (`131` / `94`) | `29` (`18` / `11`) | `0.522` | `0.628` | `1.277 (0.603–2.704)`, `P=0.524` |
| PFI | `all` | Exploratory `maxstat` | `0.9404` | `454` (`381` / `73`) | `48` (`38` / `10`) | `0.200` | `0.400` | `0.636 (0.316–1.279)`, `P=0.204` |
| PFI | `all` | Outcome-blind median | `1.1022` | `454` (`228` / `226`) | `48` (`25` / `23`) | `0.815` | `0.889` | `1.070 (0.607–1.885)`, `P=0.815` |

---

## Panels I & J — 60-Month Fixed-Horizon Univariate Logistic GLM Forest Plots & Firth Sensitivity
- **Source table**: `data_small/fig05/fig05_logistic_or_forest.tsv` (`horizon_months = 60`, `censored_before_horizon_excluded = TRUE`).
- **Model specification**: Both panels display **univariate standard logistic GLM** odds ratios, 95% profile-likelihood confidence intervals, and **nominal two-sided `P` values** at a fixed 60-month horizon (right-censored patients with follow-up `< 60` months without an event are excluded):
  - **Panel I (`OS_at_60mo`)**: `n = 95`, `events = 11`.
    - **Truncated right-arrow rows (`CI_high > 25`)**: `pM1` `OR = 4.10 (95% CI 0.18–46.74, P = 0.266)`; `pStage III/IV` `OR = 12.68 (95% CI 2.99–87.56, P = 0.0020)`.
    - **Firth penalized-likelihood sensitivity (exact divergences disclosed)**:
      - For `SPP1⁺TAM (maxstat)`, standard GLM yields `OR = 0.16 (0.04–0.72), nominal P = 0.0131, BH-FDR = 0.0479`, whereas Firth logistic regression yields `OR = 0.16 (0.04–0.68), nominal P = 0.0144, BH-FDR = 0.0526` (crossing the `0.05` BH-FDR threshold: `0.053` vs `0.048`).
      - For `pStage II`, the point estimate crosses `OR = 1` between standard GLM (`OR = 0.8333, 95% CI 0.0429–5.1818, P = 0.869`) and Firth penalized regression (`OR = 1.1353, 95% CI 0.1137–5.7843, P = 0.894`); both remain strongly non-significant.
      - All other covariates remain directionally concordant (`Diagnosis age`: GLM `P = 1.90e-4` / FDR `0.0021`, Firth `P = 1.15e-6` / FDR `1.26e-5`; `pStage III/IV`: GLM `P = 0.0020` / FDR `0.0107`, Firth `P = 4.10e-4` / FDR `0.0023`).
  - **Panel J (`PFI_at_60mo`)**: `n = 120`, `events = 48`.
    - No row exceeds `CI_high = 25` (`pM1` upper bound = `23.65`).
    - **Firth sensitivity**: All `11/11` covariates are concordant in **effect direction**, **nominal `P` significance tier** (`P < 0.05` / `< 0.01` / `< 0.001`), and **`BH-FDR < 0.05` decision** between standard GLM and Firth penalized regression (`SPP1⁺TAM (maxstat)`: GLM `OR = 0.35 (0.11–1.00), P = 0.0555, FDR = 0.153` vs Firth `OR = 0.36 (0.12–1.01), P = 0.0526, FDR = 0.145`; `pT3/4`: GLM `P = 0.0383` vs Firth `P = 0.0379`; `pStage III/IV`: GLM `P = 3.92e-4` / FDR `0.00432` vs Firth `P = 3.06e-4` / FDR `0.00337`). Note that under a stricter **`BH-FDR < 0.01`** cutoff, `Diagnosis age` crosses `0.01` (`GLM BH-FDR = 0.01357` vs `Firth BH-FDR = 0.00990`; nominal `P = 0.00247` vs `0.00180`).
