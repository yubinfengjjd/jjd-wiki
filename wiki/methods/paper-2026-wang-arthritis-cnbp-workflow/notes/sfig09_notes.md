# Supplementary Figure 9 Methodological Disclosure & Companion Notes (`sfig09`)

- **Paper**: Wang et al., *Journal of Translational Medicine* (2026) 24:673 (`PMC13169754`)
- **Canvas & Imposition**: `7.40 × 4.10 in` compact single-page vector PDF (`figures/sfig09.pdf`), 1.000000 pure-translation PyMuPDF imposition of atomic panel PDF `sfig09_A.pdf`, embedded `Times New Roman`, panel letter `A` strictly in outer left white margin, zero canvas disclaimers (Iron Law 7A).

## Panel-by-Panel Data Contract & Strict Non-Fabrication Disclosures
1. **S9A (`data_small/s12_lm_forest.tsv`, `GSE225731` adjusted for age + gender)**:
   - Directly plots frozen multivariable linear regression point estimates (`beta`), 95% confidence intervals (`conf_low`, `conf_high`), two-sided `p_value`, and BH-adjusted `fdr_bh` across all four clinical endpoints with zero inline statistical test calls:
     - `VASM` (`n = 67`): `beta = 34.61` (`95% CI = -74.67 to 143.89`), `P = 0.529`, `FDR = 0.529` (HC3 robust `P = 0.521`, `95% CI = -72.54 to 141.76`).
     - `SJC28` (`n = 74`): `beta = 30.03` (`95% CI = 10.96 to 49.10`), `P = 0.0025`, `FDR = 0.0099` (HC3 robust `P = 0.0019`, `95% CI = 11.51 to 48.54`).
     - `TJC28` (`n = 74`): `beta = 33.88` (`95% CI = 9.54 to 58.22`), `P = 0.0070`, `FDR = 0.014` (HC3 robust `P = 0.0018`, `95% CI = 13.06 to 54.70`).
     - `DAS28CRP` (`n = 66`): `beta = 3.03` (`95% CI = -2.21 to 8.27`), `P = 0.253`, `FDR = 0.337` (HC3 robust `P = 0.221`, `95% CI = -1.87 to 7.92`).
   - Replicates the statistically significant age+gender-adjusted associations with joint counts (`SJC28`, `TJC28`) while honestly reporting non-significant multivariable slopes for `VASM` and `DAS28CRP`.
2. **S9B (`E-MTAB-11611`) & S9C (`E-MTAB-6141`) — External Unavailable Exclusion**:
   - Both cohorts are RAW FASTQ-only external bulk studies excluded per Owner Gate 1 Option B (`01_analysis/panel_data_contract.yaml`). Following the 2026-12-03 Gap Triage Policy & Iron Law 7A, `sfig09` is composed compactly around computable panel `S9A` with zero grey placeholder boxes or canvas disclaimers.
