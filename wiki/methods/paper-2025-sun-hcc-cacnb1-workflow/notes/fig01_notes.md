# Fig. 1 Companion Methodological & Provenance Disclosure (`2025-sun-hcc-cacnb1`)

> **Iron Law 7A Separation**: The publication artwork (`runs/fig01.pdf`) preserves a clean journal canvas with zero uninvited grey disclaimers. All methodological boundaries, cohort deduplication criteria, gene-set coverage, and frozen upstream statistical receipts are transparently disclosed here.

## 1. Upstream Frozen Provenance
- **Source paper**: Sun et al., *International Journal of Biological Macromolecules* 308 (2025) 142315 (DOI `10.1016/j.ijbiomac.2025.142315`)
- **Stage 5 receipt**: `runs/fig01_03_receipt.json` (`seed = 42`, T2-Omics PASS `1fe3cc4c`)
- **Native RDS object**: `data_small/objects/fig01_consensus_k2.rds` (`SHA-256: 5fe2ee15559bf4f3ea0e7e374ea033274fcf935f97b593c9518ba3b3d82599b8`)
- **Compute-Plot Decoupling (Plan A)**: Zero statistical hypothesis tests or model refits in `src/panels/fig01/*.R`; all `p`-values, BH FDR values, PERMANOVA statistics, and Pearson correlations are read verbatim from T2-frozen `data_small/fig01_*.tsv`.

## 2. Cohort Composition & `GSE83452` Baseline Deduplication (Panels A–D)
- **Merged training NASH cohort (`n = 348`)**:
  - `GSE135251`: `n = 155` NASH
  - `GSE162694`: `n = 89` NASH
  - `GSE83452`: `n = 104` **baseline-only** NASH (raw GEO series contains `231` microarrays = `152` baseline + `79` post-diet/bariatric-surgery follow-up samples; all `79` longitudinal follow-up samples were strictly removed prior to ComBat integration to prevent repeated-subject pseudoreplication; `104` of the `152` baseline subjects had NASH, vs. `126` in the original paper which included follow-up arrays).
- **ComBat PCA variance explained**: Before ComBat `Comp 1 = 76.1%, Comp 2 = 11.6%` (PC1 is displayed with sign-invariant reflection so cohort positions match original Fig. 1A and the top-left legend box sits in clear white space); after ComBat `Comp 1 = 20.1%, Comp 2 = 10.4%`.
- **Consensus clustering (`k = 2`, Panel C)**: Partitioned `348` NASH samples into `MBC1` (`n = 157`) and `MBC2` (`n = 191`) using `IOBR::signature_metabolism` (`114` input pathways; `110` effective pathways with sufficient gene overlap across the merged 3-platform gene intersection).
- **Bray-Curtis PCoA (Panel D)**: `PCoA1 = 13.6%`, `PCoA2 = 12.1%`, PERMANOVA `R² = 0.0813`, **`p = 0.001`** (`999` permutations, exact minimum attainable permutation p-value reported verbatim on Panel D). Coordinates are scaled by `1000×` for clean tick legibility while preserving exact relative geometry and cluster separation.

## 3. Metabolic Pathways (Panels E–F)
- Panels E & F display the **top 10 significantly upregulated metabolic pathways** (sorted by effect size `diff_MBC2_minus_MBC1`, ordered alphabetically on the x-axis matching the original paper, all `***`, `p < 0.001`):
  - **Panel E (MBC1 top 10)**: `Wilcoxon p = 1.87e-19 to 1.133e-8`, BH `FDR = 5.15e-18 to 2.832e-8`;
  - **Panel F (MBC2 top 10)**: `Wilcoxon p = 3.71e-28 to 1.490e-14`, BH `FDR = 4.09e-26 to 1.093e-13`.
- Overlap with the original paper's 20 named pathways: `6/10` direct hits in MBC1 (`ADP_Ribosylation`, `Glycogen_Degradation`, `Hexosamine_Biosynthesis`, `Propanoate_Metabolism`, `Retinoic_Acid_Metabolism`, `Retinoid_Metabolism`) and `6/10` in MBC2 (`Arginine_Biosynthesis`, `Estradiol_Biosynthesis`, `Glycosaminoglycan_Degradation`, `Lysine_Degradation`, `Sirtuin_Nicotinamide_Metabolism`, `Taurine_and_Hypotaurine_Metabolism`); in `IOBR::signature_metabolism`, `Cardiolipin_Metabolism` is named `Cardiolipin_Biosynthesis` (`diff = +0.256, p = 0.0037`).
- Y-axes in Panels E–H use zoom-only `coord_cartesian` (`[-2.8, 3.65]` / `[-2.7, 3.60]`) to preserve publication visual density without excluding any data points from box/whisker computation.

## 4. 28-Immune-Cell Signature Gene Coverage (Panels G–H)
- All **28/28 Charoentong immune cell types** (`15` Adaptive in Panel G + `13` Innate in Panel H) were computed via ssGSEA on the ComBat-merged gene matrix (`data_small/fig01_immune28_signature_coverage.tsv`).
- Cross-platform intersection gene coverage across the 3-platform merged matrix varies by signature; lowest-coverage signatures are explicitly disclosed:
  - **`Gamma_delta_T`**: `5 / 20` signature genes present (`NKG7, CST7, GNLY, CD160, FEZ1`)
  - **`Eosinophil`**: `7 / 20` signature genes present
  - **`NKT`**: `5 / 16`; **`iDC`**: `5 / 16`; **`NK`**: `6 / 16`; **`pDC`**: `7 / 17`; **`Activated_B`**: `7 / 15`
- Significance symbols on Panels G–H strictly reflect T2-frozen `wilcox_p` (`*** < 0.001`, `** < 0.01`, `* < 0.05`, `# >= 0.05`), ordered left-to-right by ascending `wilcox_p`. Full nominal `wilcox_p` and BH `fdr` values are archived in `data_small/fig01_immune28_stats.tsv`.

## 5. Fibrosis & Stroma Features (Panels I–M)
- **xCell StromaScore (I)**: median `MBC1 = 0.00136` vs `MBC2 = 0.00339`, `Wilcoxon p = 1.20e-8` (`FDR = 1.20e-8`, `***`).
- **Notch signaling (J)**: `p = 3.78e-13` (`FDR = 5.04e-13`, `***`).
- **ECM assembly (K)**: `p = 1.31e-14` (`FDR = 2.63e-14`, `***`).
- **Pan_F_TBRs (L)**: `p = 2.47e-20` (`FDR = 9.86e-20`, `***`).
- **Notch vs ECM assembly 2D KDE correlation (M)**: `MBC1` (`n = 157`, Pearson `r = 0.783`, `p = 8.35e-34`); `MBC2` (`n = 191`, Pearson `r = 0.781`, `p = 1.83e-40`).
