# Figure 4 Companion Methodological Notes & Disclosures (`2025-sun-hcc-cacnb1`)

> **Iron Law 7A Canvas Purity**: All methodological boundaries, donor-scope disclaimers, sensitivity controls, cell-lineage median order comparisons, and pathway availability disclosures are documented here rather than stamped as grey text onto the publication figure canvas.

## 1. Cohort & Single-Donor Scope Disclosure
- **Primary single-cell cohort (`Cirrhotic1`)**: GSE136103 donor `Cirrhotic1` (1 female NAFLD-cirrhosis donor across 3 FACS-sorted libraries: `GSM4041161` CD45⁺, `GSM4041162` CD45⁻A, `GSM4041163` CD45⁻B), totaling **`n = 5,565`** cells across **10 annotated cell lineages** (`Epithelia` 1,400; `Endothelia` 1,081; `T_cell` 1,069; `ILC` 897; `MP` 349; `Mesenchyme` 295; `pDC` 258; `B_cell` 90; `Cycling` 65; `Plasma` 61; 100% of available `Cirrhotic1` cells retained below the 20,000-cell cap).
- **Isolated sensitivity control (`Cirrhotic4`)**: GSE136103 `GSM4041168` (`n = 4,805` CD45⁺ cells, **0 cell-barcode overlap** with `Cirrhotic1`) is preserved separately in `data_small/fig04_cirrhotic4_sensitivity.tsv` as a descriptive sensitivity check and is strictly excluded from primary UMAP and CellChat inference.
- **Statistical scope**: Because `Cirrhotic1` represents a single biological donor, all cell-level distribution comparisons and CellChat permutation tests are **within-sample exploratory** only.

## 2. Panel-by-Panel Provenance & Key Discrepancy Disclosures
- **Panels 4A–4B (Native `Seurat` UMAPs)**: Rendered via native `Seurat::DimPlot()` (`4A`, paired with `tidydr::theme_dr()`) and `Seurat::FeaturePlot()` (`4B`, `q2..q98` display range) directly on frozen `data_small/objects/fig04_seurat_cirrhotic1_slim.rds` (SHA-256 `b36e2019502eb21b28c50c61fea41ca0b9202f419a273b2c79c533235e797435`).
- **Panel 4C (10-lineage Glutathione metabolism distribution & ordering comparison)**:
  - Rendered from frozen `data_small/fig04_scrna_umap_meta.tsv` sorted strictly by descending replicated median ssGSEA Glutathione metabolism score:
    1. `Epithelia` (`0.2644`)
    2. `pDC` (`0.2360`)
    3. `MP` (`0.2336`)
    4. `Mesenchyme` (`0.2291`)
    5. `Cycling` (`0.2285`)
    6. `Plasma` (`0.2264`)
    7. `Endothelia` (`0.2162`)
    8. `ILC` (`0.2023`)
    9. `T_cell` (`0.1989`)
    10. `B_cell` (`0.1988`)
  - **Comparison with Sun et al. Fig. 4C**: The original order was `Epithelia > MP > Cycling > Mesenchyme > Endothelia > pDC > ILC > Plasma > B_cell > T_cell`. Both original and replicated cohorts confirm **`Epithelia`** as the highest-scoring lineage and **`T_cell` / `B_cell`** as the lowest-scoring lineages; mid-tier rank shifts (`pDC`, `Plasma`, `Endothelia`) reflect expected single-donor ssGSEA vs AUCell scoring variance across intermediate lineages (`median 0.216–0.236`) and are displayed honestly by true descending median without artificial reordering.
- **Panel 4D (Global 20-group CellChat circular network)**: Rendered via native `CellChat::netVisual_circle()` directly on frozen `data_small/objects/fig04_cellchat_gm.rds` (SHA-256 `aae72d091860bbb767d5f0891d5397f504eae5d9ee926aca8cae906c4de1ed61`; `68` active signaling pathways, `4,289` significant ligand–receptor interactions), with non-overlapping hemisphere-aligned perimeter labels (`0` text-box collisions).
- **Panels 4E–4G (Pathway-specific CellChat heatmaps & bipartite hierarchies)**:
  - **Transparent disclosure for Panel 4E (`TGFb` absent -> `SPP1` shown)**: In frozen `fig04_cellchat_gm.rds`, **`TGFb` yielded `0` statistically significant interactions** (`"TGFb" %in% cc@netP$pathways == FALSE`; 0 rows in `fig04_cellchat_epithelia_lr.tsv`). Panel 4E therefore transparently displays **`SPP1 signaling network`** (top active fibrogenic pathway in `Cirrhotic1`, 42 Epithelia L–R edges), while **4F (`ANNEXIN`, 84 interactions)** and **4G (`PARs`, 20 interactions)** directly reproduce the original pathways.
  - All three panels use native `ComplexHeatmap::Heatmap()` with explicit locked square cells (`1.92 mm × 1.92 mm`, aspect `1.000`) paired with a 3-column Source–Target–Source bipartite hierarchy.
- **Panels 4H–4I (Epithelial low-GM vs high-GM sender L–R bubble plots)**:
  - Extracted directly via native `CellChat::netVisual_bubble(..., return.data = TRUE)` on frozen `fig04_cellchat_gm.rds` across a shared deterministic set of top-42 active ligand–receptor pairs (`ANGPTL1 - PIRB` .. `VTN - PLAUR`) to 9 non-epithelial targets (`B_cell` .. `T_cell`).
  - **Closed significance endpoint**: Bubble size encodes CellChat's native permutation p-value tier with closed lower boundary **`p ≤ 0.01`** (CellChat code `3`, capturing exact `p = 0.01` endpoints) versus **`0.01 < p < 0.05`** (code `2`).
  - **Monotone perceptual color scaling**: Raw `prob.original` values are mapped via a shared strictly monotone `log10(prob)` scale across both `4H` and `4I` simultaneously for direct cross-panel comparability. Exact data-frame dimensions are `gtable`-locked (`555.0 pt × 102.0 pt`, `0.000%` drift).

## 3. Plan A Decoupling & Cross-Wave Isolation
- All 9 atomic scripts (`src/panels/fig04/fig04_A.R` .. `fig04_I.R`) execute **zero statistical hypothesis tests** and **zero model refits**, sourcing isolated `src/theme_tokens_wave2.R` and `src/primitives_wave2.R` so Wave 1 signed shared modules remain byte-immutable. Composed losslessly at 1:1 vector scale via `PyMuPDF` (`runs/fig04.pdf`, `10.5 × 13.6 in`).
