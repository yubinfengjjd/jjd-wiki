# Supplementary Fig. 6 Methodological & Statistical Disclosure Companion (`pmc13788201`)

> **Iron Law 7 Layering**: To keep `runs/sfig06.{pdf,png}` publication-pure (zero top title/grey subtitle banner and zero bottom explanatory footer bar), all cohort ordering rules, mutation/pathway significance definitions, untruncated Z-score bounds, and full track provenance are archived verbatim here from frozen tables `data_small/fig05/sfig06_tcga_oncoplot_cancersea.tsv`, `sfig06_substitution_counts.tsv`, `sfig06_pathway_fdr.tsv`, and `runs/step08b_sfig06_tracks_receipt.json`.

---

## Cohort Ordering & Complete Track Provenance (`n = 505` TCGA-THCA Patients)
- **Column ordering**: All `n = 505` TCGA-THCA patients are strictly ordered left-to-right in ascending order of `SPP1⁺ TAM` score (`range 0.7025 .. 1.5524`, median cutoff = `1.0905`, partitioning `n = 252` `Low` vs `n = 253` `High`; tie-broken deterministically by `patient_id`).
- **Complete 1:1 original track coverage verified in frozen tables (`runs/step08b_sfig06_tracks_receipt.json`)**:
  1. **Top `Substitution` stacked barplot (`sfig06_substitution_counts.tsv`)**: `505/505` patients (`481` with `>= 1` mutation, `24` with `0` mutations; `7,600` total variants = `2,935` `Transition`, `4,391` `Transversion`, `274` `Indels/other`; `0` NAs/Infs).
  2. **Native `ComplexHeatmap::oncoPrint` Top-10 mutated genes**: Left percentage labels (`56% .. 1%`), alteration color bars, right gene-level mutation count barplot (`0, 100, 200`), and gene names with **nominal two-sided Fisher exact test** asterisks (`SPP1⁺ TAM High` vs `Low`, unadjusted: `* P < 0.05`, `** P < 0.01`, `*** P < 0.001`).
  3. **14 CancerSEA ssGSEA pathways heatmap**: Column-wise standardized Z-scores (`scale()`, full observed uncapped range **`−4.0832` to `+4.1835`**, symmetric color ramp anchored at `0`); right pathway labels carry **Benjamini–Hochberg FDR** significance asterisks from `sfig06_pathway_fdr.tsv` (`* FDR < 0.05`, `** FDR < 0.01`, `*** FDR < 0.001`).
  4. **4 continuous aligned scatter + real LOESS trend tracks** (`stats::loess(y ~ seq_along(y), span = 0.75)` overlaid directly in native coordinates via `ComplexHeatmap::decorate_annotation` across all `n = 505` ordered patients):
     - `Diagnosis Age`: `15 .. 89` years (LOESS fitted on raw uncapped values)
     - `Mutation Count`: observed `0 .. 459` (`12` hypermutated patients `> 60` displayed at `y = 60` for visual clarity, whereas the black **LOESS curve is fitted strictly on the raw uncapped `Mutation Count` values**; for full transparency, the maximum absolute trend difference between raw-uncapped LOESS and 60-capped LOESS is `~8.95` mutations)
     - `SPP1⁺ TAM`: `0.7025 .. 1.5524` (median `1.0905`; smooth LOESS trend tracks the monotonically ordered score)
     - **`TM4SF1⁺ Malig`**: **present in frozen table (`505/505`, 100% coverage)**, range `0.8157 .. 1.7025` (median `1.3590`; LOESS fitted on raw uncapped values)
  5. **9 clinical & stratification annotation ribbons**: `Sex`, `pT`, `pN`, **`pM`** (**present in frozen table, `505/505` harmonized**: `M0 = 282`, `M1 = 9`, `MX = 214`, with `1` raw NA harmonized to `MX` per `step08b_sfig06_tracks_receipt.json`), `pStage`, `OS Status`, `DFS Status`, `PFS Status`, and `SPP1⁺ TAM` (`Low` / `High`).
  6. **Missing clinical cells (`Missing / NA` light-grey `#E5E5E5` legend key)**: Across the clinical ribbons, exactly **`154` cells** are missing (`NA`) and rendered uniformly in `#E5E5E5`: **`pStage = 2`**, **`OS Status = 1`**, **`DFS Status = 150`**, and **`PFS Status = 1`** (`Sex = 0`, `pT/pN/pM` use explicit `TX/NX/MX` categories).

---

## Top-10 Mutated Genes (`n = 505`, Nominal Fisher Exact Test: `SPP1⁺ TAM High` vs `Low`)

| Gene | Mutated Patients (`n`) | Frequency (`%`) | Nominal Fisher Exact `P` | Asterisk |
|---|---:|---:|---:|---|
| `BRAF` | `285` | `56%` | `7.96e-09` | `***` |
| `NRAS` | `39` | `8%` | `5.39e-07` | `***` |
| `TTN` | `21` | `4%` | `0.5141` | — |
| `TG` | `19` | `4%` | `0.4947` | — |
| `HRAS` | `16` | `3%` | `0.0020` | `**` |
| `MUC16` | `13` | `3%` | `0.7876` | — |
| `DNAH9` | `10` | `2%` | `0.0626` | — |
| `ZFHX3` | `9` | `2%` | `0.1059` | — |
| `EIF1AX` | `7` | `1%` | `0.2851` | — |
| `KMT2A` | `7` | `1%` | `0.7244` | — |

## 14 CancerSEA Pathways (`sfig06_pathway_fdr.tsv`, Wilcoxon Rank-Sum + BH-FDR)

| Pathway | `Low` Median (`n = 252`) | `High` Median (`n = 253`) | Wilcoxon `P` | BH-FDR | Asterisk |
|---|---:|---:|---:|---:|---|
| `Angiogenesis` | `0.4385` | `0.4453` | `4.61e-02` | `4.61e-02` | `*` |
| `Apoptosis` | `0.5156` | `0.5539` | `1.42e-47` | `6.64e-47` | `***` |
| `CellCycle` | `0.0799` | `0.1036` | `1.64e-07` | `1.91e-07` | `***` |
| `Differentiation` | `0.2166` | `0.2432` | `6.93e-31` | `1.21e-30` | `***` |
| `DNADamage` | `0.4982` | `0.5189` | `7.39e-19` | `9.41e-19` | `***` |
| `DNARepair` | `0.4032` | `0.3930` | `4.07e-07` | `4.39e-07` | `***` |
| `EMT` | `0.4303` | `0.5494` | `4.93e-37` | `9.87e-37` | `***` |
| `Hypoxia` | `0.5892` | `0.6261` | `3.22e-23` | `4.50e-23` | `***` |
| `Inflammation` | `0.1376` | `0.2608` | `5.12e-63` | `7.17e-62` | `***` |
| `Invasion` | `0.5110` | `0.6366` | `4.15e-38` | `9.68e-38` | `***` |
| `Metastasis` | `0.5166` | `0.6067` | `2.49e-45` | `8.72e-45` | `***` |
| `Proliferation` | `0.1916` | `0.2288` | `3.63e-38` | `9.68e-38` | `***` |
| `Quiescence` | `0.2276` | `0.3480` | `3.58e-55` | `2.50e-54` | `***` |
| `Stemness` | `0.2056` | `0.2403` | `1.86e-29` | `2.89e-29` | `***` |
