# Fig. 2 Companion Methodological & Provenance Disclosure (`2025-sun-hcc-cacnb1`)

> **Iron Law 7A Separation**: The publication artwork (`runs/fig02.pdf`) preserves a clean journal canvas with zero uninvited grey disclaimers. All methodological boundaries, excluded schematic layout notes, Kiel cohort deduplication sensitivity arms, and sample exclusion manifests are transparently disclosed here.

## 1. Upstream Frozen Provenance & Excluded Schematic Panel (`2A`)
- **Source paper**: Sun et al., *International Journal of Biological Macromolecules* 308 (2025) 142315
- **Stage 5 receipt**: `runs/fig01_03_receipt.json` (`seed = 42`, T2-Omics PASS `1fe3cc4c`)
- **Native RDS object**: `data_small/objects/fig02_gsego_apear.rds` (`gseaResult`, `335` enriched GO BP candidate terms; native `aPEAR::enrichmentNetwork()` with `minClusterSize = 4` filters and renders **`226` connected nodes** and **`23` PageRank cluster labels**).
- **Panel 2A exclusion & compact layout (Gate 1 & Plan A)**: Original Panel 2A is a non-computational workflow schematic (`excluded_schematic`, denominator remains `12`, replicated rate `11/12 = 91.7%`). Per Plan A compact layout governance, no empty grey placeholder box is drawn for 2A; Panels B–K are arranged cleanly in two 5-card uniform-height rows above full-width Panel L (`canvas_gap < 7%`), preserving every card's original aspect ratio (`<= 10%` deviation).

## 2. MBDS Validation Across 6 Cohorts & 3 Fibrosis Cohorts (Panels B–J)
- **Panel B (`Combined_NASH`, `n = 348`)**: `MBC1` (`n = 157`) vs `MBC2` (`n = 191`), Wilcoxon `p = 1.17e-23` (`***`).
- **Panel C (`GSE59045`, small-sample cohort, `n = 15`)**: `Control` (`n = 6`), `NAFL` (`n = 4`), `NASH` (`n = 5`); Kruskal-Wallis `p = 0.3606` (**honestly annotated as `ns`** — zero fabricated significance stars; `notch = FALSE` applied due to small group sizes `n = 4–6`).
- **Panel D (`GSE167523`, `n = 98`)**: `NAFL` (`n = 51`) vs `NASH` (`n = 47`), Wilcoxon `p = 9.67e-14` (`***`).
- **Panel E (`GSE48452`, `n = 73`)**: `Control` (`n = 41`), `NAFL` (`n = 14`), `NASH` (`n = 18`), Kruskal-Wallis `p = 9.19e-5` (`***`).
- **Panel F (`GSE61260`, `n = 109` NAFLD+Control after excluding 25 PBC/PSC)**: `Control` (`n = 62`), `NAFL` (`n = 23`), `NASH` (`n = 24`), Kruskal-Wallis `p = 1.97e-4` (`***`).
- **Panel G (`E-MEXP-3291`, `n = 45`)**: `Control` (`n = 19`), `NAFL` (`n = 10`), `NASH` (`n = 16`), Kruskal-Wallis `p = 8.14e-5` (`***`).
- **Panels H–J (Fibrosis stage progression)**:
  - `GSE135251 & GSE162694` (`n = 328`: `F0-1` 159, `F2` 81, `F3-4` 88): Kruskal-Wallis `p = 8.70e-13` (`***`).
  - `GSE49541` (`n = 72`: `F0-1` 40, `F3-4` 32): Wilcoxon `p = 8.36e-8` (`***`).
  - `GSE130970` (`n = 78`: `F0-1` 53, `F2` 9, `F3-4` 16): Kruskal-Wallis `p = 7.98e-6` (`***`).

## 3. Panel K (`MBDS` vs `ECM assembly`): Kiel Homologous Cohort Deduplication & 250-Sample Exclusion Manifest
- **Homologous Kiel cohort overlap guard (`GSE48452` vs `GSE61260`)**: Both `GSE48452` and `GSE61260` originate from the University Hospital Schleswig-Holstein (Kiel) biobank and carry potential overlapping patient risk (exact sample-title string overlap = `0`, but de-identified cross-series donor overlap cannot be excluded).
- **Primary analysis plotted in Panel K**: Strictly **retains `GSE61260` (`47` NAFLD) and excludes `GSE48452` (`32` NAFLD)** across 9 non-overlapping cohorts: **`n = 744`, Pearson `r = 0.7378`, `p = 8.50e-129`**.
- **Two pre-specified sensitivity arms (`data_small/fig02k_kiel_sensitivity.tsv`)**:
  1. Retain `GSE48452` / exclude `GSE61260` (9 cohorts): **`n = 729`, `r = 0.7416`, `p = 3.48e-128`**;
  2. Include both Kiel cohorts (10 cohorts, **may contain duplicate Kiel subjects**): **`n = 776`, `r = 0.7341`, `p = 3.06e-132`**.
- **Breakdown of all `250` excluded non-target samples (`data_small/fig02k_sample_inclusion_manifest.tsv`, total pool `1,026` post-`GSE83452` baseline dedup)**:
  - Healthy controls excluded (`213`): `GSE61260` (`62`), `GSE83452` (`44`), `GSE48452` (`41`), `GSE162694` (`31`), `E-MEXP-3291` (`19`), `GSE135251` (`10`), `GSE59045` (`6`);
  - Non-NAFLD cholestatic liver disease (`PBC`/`PSC`) in `GSE61260`: `25`;
  - Non-steatotic controls (`steatosis = 0`) in `GSE130970`: `8`;
  - Undefined liver status in `GSE83452`: `4`.
  - (`213 + 25 + 8 + 4 = 250`; `1,026 - 250 = 776`; `776 - 32 [GSE48452 dedup] = 744`).

## 4. Panel L (`aPEAR` GO BP Pathway Similarity Network)
- Generated directly from T2-frozen `data_small/objects/fig02_gsego_apear.rds` (`335` enriched GO BP candidate terms) via native `aPEAR::enrichmentNetwork(simMethod = "jaccard", clustMethod = "markov", clustNameMethod = "pagerank", minClusterSize = 4, repelLabels = TRUE)`, which retains and renders **`226` nodes** grouped into **`23` labeled clusters** (isolates and micro-clusters `< 4` terms excluded by `minClusterSize = 4`).
- Because the maximum `setSize` among the enriched GO BP terms is **`483`** (`< 500`), the `Pathway size` bubble legend displays ticks `100, 200, 300, 400` (omitting `500` which exceeds the empirical maximum `setSize = 483`).
- Right-side vertical `NES` colorbar matches the 400-DPI original Fig. 2L slenderness (`barwidth = 19.5 pt × barheight = 94.0 pt`, `H/W = 4.82` vs original `4.89`; height `24.0%` of panel height).
