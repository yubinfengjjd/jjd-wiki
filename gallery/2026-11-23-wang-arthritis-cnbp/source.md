# Wang et al. (2026) 泛关节炎外周血与滑膜单细胞-空转 CNBP+ 髓系细胞 1:1 全图复刻画廊

- **文献**：Wang L, Qi H, Zhang Y, Wei G, Pan Z, Li X, Ma F, Zhang H. *Single-cell and spatial profiling of peripheral blood and synovium unveils pro-arthritis CNBP+ myeloid cells*. *Journal of Translational Medicine* (2026), DOI: `10.1186/s12967-026-08075-4` (`PMID 41928282`, `PMCID PMC13169754`)
- **上游源码与原生算法**：归档作者开源仓库 `hmudd33-lab/arthritis`（commit `0e21d2fe58f88b5ae621e9d0b1495c266b5e7148`，7 个 R/Python 脚本）；全流程使用原生 `DoubletFinder`、`Harmony`、`ROGUE`、`AUCell`、`clusterProfiler+GseaVis`、`DoRothEA+VIPER`、`CytoTRACE2`、`Slingshot`、`CellChat`、`spacexr::RCTD`、`SpottedPy`、`GSVA`、`UpSetR`、`ggVennDiagram`、`ggradar`、`ggh4x` 实跑复刻。
- **流程总览页**：`wiki/methods/arthritis-cnbp-myeloid-workflow.md`
- **本地工作区**：`<sources_root>/papers/pmc13169754/`
- **数据诚实边界与排除清单**：
  - `excluded_schematic`：Fig. 1A（研究设计概念流程图）、Supp. Fig. 14（NK–巨噬细胞–T 细胞机制卡通示意图，整图排除）。
  - `excluded_imaging`：Fig. 3I, 3J、Fig. 8B（免疫荧光/多重免疫荧光组织显微影像）。
  - `excluded_external_cohort`：Fig. 6D/G–K、Supp. Fig. 9B–C、Supp. Fig. 10A–D/K–N（外部 ArrayExpress/未下载队列 `E-MTAB-8322`/`11611`/`6141`、`GSE211584`/`277596`）及登录受限 ImmPort `SDY2213` RA Visium 切片槽位（诚实标注绝不复制伪造）。

## 21 张 1:1 复刻对比图（21/21 PASS；覆盖 Main Fig. 1–8 与 Supp. Fig. S1–S13；S14 整图排除）

### Fig. 1 (B–K; 1A schematic excluded) — Single-cell transcriptomic landscape of peripheral blood and synovium across six types of arthritis
- 复刻图：`figures/fig01_replica.png` (4200x5329 px)
- 原图并排对比：`figures/fig01_side_by_side.png` (2136x1380 px)

### Fig. 2 — Identification and characterization of pro-inflammatory peripheral blood CNBP+ monocytes across arthritis
- 复刻图：`figures/fig02_replica.png` (4650x4029 px)
- 原图并排对比：`figures/fig02_side_by_side.png` (3117x1380 px)

### Fig. 3 (A–H; 3I–J IF microscopy excluded) — Synovial myeloid landscape and identification of pro-inflammatory CNBP+ macrophages across arthritis
- 复刻图：`figures/fig03_replica.png` (4350x5138 px)
- 原图并排对比：`figures/fig03_side_by_side.png` (2292x1380 px)

### Fig. 4 — Spatial profiling of CNBP+ macrophages, SpottedPy hotspot proximity, and MHC class II antigen presentation
- 复刻图：`figures/fig04_replica.png` (4350x5290 px)
- 原图并排对比：`figures/fig04_side_by_side.png` (2228x1380 px)

### Fig. 5 — Metabolic reprogramming (glycolysis, pyruvate, lactate), MYC/RFX5 regulons, Slingshot trajectory, and spatial metabolism
- 复刻图：`figures/fig05_replica.png` (4350x5307 px)
- 原图并排对比：`figures/fig05_side_by_side.png` (2220x1380 px)

### Fig. 6 (A–C, E–F, L–R; D, G–K external cohorts excluded) — Cross-cohort single-cell, mouse model, and clinical bulk validation of CNBP+ macrophage signatures
- 复刻图：`figures/fig06_replica.png` (4350x5502 px)
- 原图并排对比：`figures/fig06_side_by_side.png` (2142x1380 px)

### Fig. 7 — Synovial T/NK and CD56+CD16- NK landscape, receptor profiles, and CellChat ANXA1-FPR3 / CD86-CD28 crosstalk
- 复刻图：`figures/fig07_replica.png` (4500x4544 px)
- 原图并排对比：`figures/fig07_side_by_side.png` (2678x1380 px)

### Fig. 8 (A; 8B multiplex IF microscopy excluded) — Spatial validation of ANXA1-FPR3 NK-macrophage crosstalk and CD86-CD28 T-cell co-localization
- 复刻图：`figures/fig08_replica.png` (4350x4285 px)
- 原图并排对比：`figures/fig08_side_by_side.png` (2744x1380 px)

### Supp. Fig. 1 — Evaluation of Harmony batch correction using Local Inverse Simpson's Index (LISI) and GSE152805 PCA vs Harmony UMAP
- 复刻图：`figures/sfig01_replica.png` (4350x2153 px)
- 原图并排对比：`figures/sfig01_side_by_side.png` (5438x1380 px)

### Supp. Fig. 2 — Single-cell atlas of peripheral blood and synovial tissue, lineage markers, and PB myeloid similarity tree & DotPlot
- 复刻图：`figures/sfig02_replica.png` (4350x3403 px)
- 原图并排对比：`figures/sfig02_side_by_side.png` (3450x1380 px)

### Supp. Fig. 3 — Single-cell clustering resolution selection using native ROGUE purity across integrated atlases and GSE134420
- 复刻图：`figures/sfig03_replica.png` (4350x2691 px)
- 原图并排对比：`figures/sfig03_side_by_side.png` (4355x1380 px)

### Supp. Fig. 4 — Leave-one-dataset-out (LODO) AUC heatmap and Precision-Recall curves for PB CNBP+ monocyte robustness
- 复刻图：`figures/sfig04_replica.png` (4650x1498 px)
- 原图并排对比：`figures/sfig04_side_by_side.png` (8341x1380 px)

### Supp. Fig. 5 — PB myeloid functional heterogeneity (GO BP, TNFSF14, Sphingolipid, Aging), GSE93272 bulk, and 5-cohort UpSetR
- 复刻图：`figures/sfig05_replica.png` (4500x2825 px)
- 原图并排对比：`figures/sfig05_side_by_side.png` (4293x1380 px)

### Supp. Fig. 6 — Synovial myeloid condition/marker maps, DotPlots, PB CNBP+ signature ridgeline, LODO AUC, and spatial negative controls
- 复刻图：`figures/sfig06_replica.png` (4050x4975 px)
- 原图并排对比：`figures/sfig06_side_by_side.png` (2206x1380 px)

### Supp. Fig. 7 — Spatial acute inflammation, glucose metabolism, LDHB/LDHA, CytoTRACE2/Slingshot trajectory, and SpottedPy metabolic distances
- 复刻图：`figures/sfig07_replica.png` (4200x4257 px)
- 原图并排对比：`figures/sfig07_side_by_side.png` (2668x1380 px)

### Supp. Fig. 8 — Spatial profiling of GSM7146858 metabolism, PKM/LDHA comparisons, MYC VIPER NES, and MYC-metabolism Venn overlaps
- 复刻图：`figures/sfig08_replica.png` (4050x5869 px)
- 原图并排对比：`figures/sfig08_side_by_side.png` (1874x1380 px)

### Supp. Fig. 9 (A; B–C external ArrayExpress cohorts excluded) — Multivariable linear regression forest plots (age + sex adjusted) for CNBP+ macrophage signatures in RA bulk cohorts
- 复刻图：`figures/sfig09_replica.png` (4800x884 px)
- 原图并排对比：`figures/sfig09_side_by_side.png` (9621x924 px)

### Supp. Fig. 10 (E–J; A–D E-MTAB-8322 & K–N GSE211584 excluded) — Cross-cohort and cross-species elevation of CNBP+ macrophage signatures in GSE243917 and mouse K/BxN GSE134420
- 复刻图：`figures/sfig10_replica.png` (4500x3406 px)
- 原图并排对比：`figures/sfig10_side_by_side.png` (3564x1380 px)

### Supp. Fig. 11 — Transcriptional diversity of PB T/NK and NK cells, ggh4x grouped receptor heatmap, synovial CD86/CD28, and RGS10+ T distances
- 复刻图：`figures/sfig11_replica.png` (4350x4048 px)
- 原图并排对比：`figures/sfig11_side_by_side.png` (2904x1380 px)

### Supp. Fig. 12 — Transcriptional diversity of synovial T/NK and NK cells and bulk validation of CD56+CD16- NK signatures
- 复刻图：`figures/sfig12_replica.png` (4200x4171 px)
- 原图并排对比：`figures/sfig12_side_by_side.png` (2722x1380 px)

### Supp. Fig. 13 — Spatial T-cell abundance maps, SpottedPy NK/ANXA1-FPR3 hotspot distances, and 1,000-permutation specificity histograms
- 复刻图：`figures/sfig13_replica.png` (4500x2434 px)
- 原图并排对比：`figures/sfig13_side_by_side.png` (4978x1380 px)
