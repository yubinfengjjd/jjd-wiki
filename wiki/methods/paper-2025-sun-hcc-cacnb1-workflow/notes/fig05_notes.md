# Figure 5 Companion Methodological Notes & Disclosures (`2025-sun-hcc-cacnb1`)

> **Iron Law 7A Canvas Purity**: All single-donor exploratory boundaries, native `Mfuzz` cluster correspondences, precomputed LOESS parameters, effect-size definitions, and apparent ROC caveats are documented here rather than printed as grey disclaimers on the figure canvas.

## 1. Mesenchymal Subset & Single-Donor Exploratory Scope
- **Cell subset**: All **`n = 295` Mesenchyme cells** (100% retained, zero downsampling) from single female NAFLD-cirrhosis donor `Cirrhotic1` (`GSM4041161–63`; upstream Seurat object `data_small/objects/fig05_seurat_mesenchyme.rds`, SHA-256 `ebb69c84dcf78f1a0b2089a0bad72001c11b189cef373f01169f5e8f214839fc`), partitioned into 3 transcriptional states: `State 1 / HSC-like` (`n = 94`), `State 2 / Intermediate` (`n = 105`), and `State 3 / MFB-like` (`n = 96`).
- **Exploratory inference scope**: All cell-level trajectory correlations, Kruskal–Wallis tests, pathway comparisons, and ROC AUCs are **within-sample exploratory** within a single biological donor and should not be interpreted as donor-level independent replication.

## 2. Panel-by-Panel Provenance & Statistical Integrity Disclosures
- **Panel 5A (Native `Seurat::DimPlot` global -> zoomed Mesenchymal UMAP)**: Both panels rendered via native `Seurat::DimPlot()` directly on frozen `fig04_seurat_cirrhotic1_slim.rds` (`n = 5,565`) and `fig05_seurat_mesenchyme.rds` (`n = 295`), with the zoomed `subclusters` legend positioned strictly in empty right whitespace (`0` cells occluded).
- **Panels 5B–5C (Native `Seurat::FeaturePlot` + `Seurat::VlnPlot` marker cards)**: Dashed-framed composite cards (`HSC marker: COL1A2` & `MFB marker: MYH11`) rendered natively from `fig05_seurat_mesenchyme.rds` with locked identical outer card dimensions (`353.0 × 145.5 pt`, `0.000%` drift).
- **Panel 5D (Native `monocle::plot_cell_trajectory` DDRTree + Pseudotime inset)**: Rendered natively from `data_small/objects/fig05_monocle_cds.rds` (SHA-256 `dee66a6078a5895753b831f7f2d10c3610c505d98178ea57dbd726fa01b3a659`); upper y-headroom places the `Pseudotime` inset strictly in empty whitespace (`0/295` main cell centers occluded).
- **Panel 5E (`COL1A2` vs `MYH11` precomputed LOESS trajectories)**: Rendered strictly from Stage 5 frozen **`data_small/fig05e_loess_curves.tsv`** (`n = 200` grid points per gene, **95% pointwise CI (`qt(0.975, pred$df = 290.37) × SE`, `span = 0.75`)**; zero on-the-fly `loess()`/`geom_smooth()` in panel script).
- **Panel 5F (`Mfuzz` 6-cluster metabolic pathway dynamics via native `mfuzz_cl$centers`)**:
  - Member trajectories (`113` metabolic pathways across `HSC -> Inter -> MFB`) from frozen `data_small/fig05_mfuzz_6patterns.tsv` overlaid with native fuzzy c-means centroid curves extracted directly from **`mfuzz_cl$centers`** inside `data_small/objects/fig05_mfuzz_eset.rds`.
  - **Cluster correspondence table (Replicated vs Sun et al. Fig. 5F)**: Because `Mfuzz` cluster numbering is permutation-invariant up to random initialization, exact trajectory-shape correspondence is:
    | Replicated Cluster | Native `mfuzz_cl$centers` (`HSC`, `Inter`, `MFB`) | Dynamic Pattern | Closest Sun et al. Fig. 5F Cluster(s) |
    | --- | --- | --- | --- |
    | `Cluster 1` | `+1.02, −0.06, −0.96` | Monotonic HSC -> MFB decline | `Cluster 6` (and `Cluster 3`) |
    | `Cluster 2` | `+0.58, −1.13, +0.55` | Symmetric V-dip at Intermediate | `Cluster 5` (and `Cluster 4`) |
    | `Cluster 3` | `+1.10, −0.83, −0.27` | Steep early drop, low in Inter/MFB | `Cluster 2` / `Cluster 4` |
    | `Cluster 4` | `−1.06, +0.91, +0.14` | Transient peak at Intermediate | Intermediate-peak transition |
    | `Cluster 5` | `−0.48, −0.67, +1.14` | Late activation surge in MFB | `Cluster 1` (late rising) |
    | `Cluster 6` | `−1.09, +0.24, +0.85` | Monotonic HSC -> MFB rise | `Cluster 1` |
- **Panel 5G (33-gene dynamic pseudotime heatmap with frozen row dendrogram)**: Rendered via native `ComplexHeatmap::Heatmap()` consuming frozen `data_small/fig05_dynamic_heatmap_genes.tsv` (`33` exact trajectory genes × `50` pseudotime bins) and frozen hierarchical dendrogram **`data_small/fig05g_row_dendrogram.rds`** (`cluster_rows = dg$dendrogram`, `row_split = 6`, left dendrogram track restored, zero on-the-fly clustering). Two legacy lncRNA symbols absent from current annotation (`RP5-966M1.6`, `RP11-879F14.2`) are transparently excluded.
- **Panels 5H–5I (`N_Glycan_Biosynthesis` vs Pseudotime & 3-state raincloud)**:
  - `5H` LOESS curve and **95% pointwise CI (`qt(0.975, pred$df = 290.37) × SE`, `span = 0.75`)** ribbon read strictly from frozen **`data_small/fig05h_nglycan_loess.tsv`** (zero on-the-fly LOESS).
  - Frozen statistics from `data_small/fig05_nglycan_stats.tsv` (`n = 295` within-sample exploratory): Pearson `r = −0.4059` (`p = 3.9579e-13`, displayed `p < 0.001`), Kruskal–Wallis `p = 1.4921e-8` (`***`).
- **Panel 5J (Volcano plot of 113 metabolic pathways — HONEST X-AXIS)**: Rendered from `data_small/fig05_hsc_mfb_metab_diff.tsv` (`113` pathways, BH `fdr`). The x-axis honestly reports **`ssGSEA mean difference (HSC − MFB)`** rather than the original paper's mislabeled `Log2FC`.
- **Panel 5K (Top 10 altered metabolic pathways `M1..M10`)**: Dodged violin + notched boxplot (`HSC` vs `MFB`, crisp vertical dividers between all 10 pathways) from `data_small/fig05_top10_metab_scores.tsv` with BH `fdr` stars (`***`, all `fdr < 0.001`).
- **Panel 5L (11-curve empirical ROC — NO SYNTHETIC CI)**: Rendered strictly from frozen empirical coordinates in `data_small/fig05_top10_roc_curves.tsv` (`Combine` within-sample apparent AUC = `0.980718` on `n = 190` HSC vs MFB cells + 10 individual pathway curves; zero synthetic/parametric CI ribbon).

## 3. Plan A Decoupling & Cross-Wave Isolation
- All 12 atomic scripts (`src/panels/fig05/fig05_A.R` .. `fig05_L.R`) execute **zero statistical hypothesis tests**, **zero on-the-fly LOESS/clustering**, and source isolated `src/theme_tokens_wave2.R`. Composed losslessly at 1:1 scale via `PyMuPDF` (`runs/fig05.pdf`, `10.5 × 12.2 in`).
