# Sun et al. (2026) 甲状腺乳头状癌 SPP1+ TAM 多组学与 111 组合 ML 转移预测 1:1 全图复刻画廊

- **文献**：Sun J, Huai J, Zhu W, Zhou Z, Wang Y, Xu S, Zhao T, Wang Y, Zhou X, Fang S, Zhang J, Huang Y, Shi R. *AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer*. *npj Precision Oncology* (2026) 10:452, DOI: `10.1038/s41698-026-01774-7` (`PMID 43064763`, `PMCID PMC13788201`)
- **上游源码与原生算法**：原文无公开代码仓库，全流程按 Methods、Supplementary Tables 1–3 与 Supplementary Data 1–2 原生重建，实跑 `Seurat`、`scDblFinder`、`decontX`、`Harmony`、`scDist`、`irGSEA`、`GeneNMF`、`infercnvpy`、`CytoTRACE2`、`Monocle 2`、`Libra`、`clusterProfiler + GseaVis`、`CellChat 2.2`、`spacexr::RCTD`、`SpaGene`、`phenoptr`、`GSVA::ssgseaParam`、`survminer`、`logistf`、`ComplexHeatmap`、`rmda`、`pROC` 与 12 算法 111 组合嵌套 CV 机器学习。
- **流程总览页**：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow.md`
- **本地工作区**：`<sources_root>/papers/pmc13788201/`
- **铁律 7 画布净洁与分层披露**：全部 12 张成图画布零灰字副标题、零 QA 免责条幅，全部单供体边界、截断口径与完整检验汇总留存于 `wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/`。
- **数据诚实边界与排除清单**：
  - `excluded_schematic`（1）：Fig. 1A（研究设计概念流程图）。
  - `excluded_imaging`（11）：Fig. 5K, 5M, 5N（临床 FFPE 组织 SPP1 IHC 与 mIHC 显微成像）；Fig. 6E, 6G, 6I, 6K, 6M, 6N, 6O, 6P（BCPAP 细胞划痕/Transwell/侵袭及裸鼠肺转移标本与 H&E/Ki67/SPP1/TUNEL 显微成像）。
  - `excluded_wet_lab`（5）：Fig. 5L（15 例临床 FFPE IHC H-score 定量，无公开原始评分）；Fig. 6F, 6H, 6J, 6L（BCPAP 细胞功能与裸鼠肺转移结节湿实验定量）。
  - `workflow.exclusions`（非计算不可复现结构/MD 排除，Owner `e157` 批准）：Fig. 6A–D（原文所用 PDB `3CXD` 实为抗骨桥蛋白单抗 23C3 Fab 与短表位肽复合物而非全长人 SPP1 受体结构，且原作者未公开 GROMACS `.xvg/.xtc/.trr/.tpr` 模拟轨迹，不具备科学可复现前提）。

## 12 张 1:1 复刻对比图（12/12 PASS · 92 个原子 Panel；覆盖 Main Fig. 1–5, 7 与 Supp. Fig. S1–S6；Fig. 6 整图排除）

### Fig. 1 (B–J; 1A schematic excluded) — Single-cell profiling of PTC and tumor microenvironment heterogeneity (28,963 cells across 5 samples / 3 donors)
- 覆盖面板（9 格）：`B, C, D, E, F, G, H, I, J`
- 复刻图：`figures/fig01_replica.png` (4320x4815 px)
- 原图并排对比：`figures/fig01_side_by_side.png` (3663x2102 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/fig01_notes.md`

### Fig. 2 — Tumor stemness meta-programs (GeneNMF MP1–MP8), infercnvpy CNV landscape, Monocle 2 DDRTree trajectory, and CancerSEA RRA
- 覆盖面板（15 格）：`A, B, C, D, E, F, G, H, I, J, K, L, M, N, O`
- 复刻图：`figures/fig02_replica.png` (4320x4950 px)
- 原图并排对比：`figures/fig02_side_by_side.png` (3740x2202 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/fig02_notes.md`

### Fig. 3 — Myeloid subtyping, SPP1+ TAM M2-polarization and hypoxia characterization, Libra DEG, Monocle 2 macrophage trajectory, and GseaVis Hallmark GSEA
- 覆盖面板（15 格）：`A, B, C, D, E, F, G, H, I, J, K, L, M, N, O`
- 复刻图：`figures/fig03_replica.png` (4320x5790 px)
- 原图并排对比：`figures/fig03_side_by_side.png` (3358x2302 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/fig03_notes.md`

### Fig. 4 — CellChat SPP1–CD44 crosstalk and GSE250521 10x Visium spatial niche organization (RCTD, phenoptr nearest-neighbor KDE, SpaGene)
- 覆盖面板（11 格）：`A, B, C, D, E, F, G, H, I, J, K`
- 复刻图：`figures/fig04_replica.png` (1728x2430 px)
- 原图并排对比：`figures/fig04_side_by_side.png` (2306x1657 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/fig04_notes.md`

### Fig. 5 (A–J; 5K/M/N IHC/mIHC imaging & 5L wet-lab H-score excluded) — Multi-cohort Bulk ssGSEA infiltration (TCGA-THCA + GTEx + Meta-PTC), KM survival stratification, and 60-month Logistic/Firth OR forest plots
- 覆盖面板（10 格）：`A, B, C, D, E, F, G, H, I, J`
- 复刻图：`figures/fig05_replica.png` (4320x3570 px)
- 原图并排对比：`figures/fig05_side_by_side.png` (4437x1902 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/fig05_notes.md`

### Fig. 7 — 12-algorithm 111-combination leakage-free nested-CV machine-learning benchmark for lymph node metastasis prediction (TCGA Train/Test + Meta-PTC dual-track)
- 覆盖面板（16 格）：`A, B, C, D, E, F, G, H, I, J, K, L, M, N, O, P`
- 复刻图：`figures/fig07_replica.png` (4320x6015 px)
- 原图并排对比：`figures/fig07_side_by_side.png` (3523x2504 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/fig07_notes.md`

### Supp. Fig. 1 — Single-cell cluster UMAP, native irGSEA activated Hallmark UpSet, and bidirectional RRA bubble enrichment in Tumor(LN−) and Tumor(LN+)
- 覆盖面板（4 格）：`A, B, C, D`
- 复刻图：`figures/sfig01_replica.png` (3960x3060 px)
- 原图并排对比：`figures/sfig01_side_by_side.png` (4758x1900 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/sfig01_notes.md`

### Supp. Fig. 2 — Sensitivity analysis of GeneNMF consensus metaprogram count (nMP = 4–12) across five clustering quality metrics
- 覆盖面板（5 格）：`A, B, C, D, E`
- 复刻图：`figures/sfig02_replica.png` (3600x2175 px)
- 原图并排对比：`figures/sfig02_side_by_side.png` (5398x1700 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/sfig02_notes.md`

### Supp. Fig. 3 — Activity gradients and tissue-group UCell distributions of epithelial metaprograms MP1–MP7 across ANT, Tumor(LN−), and Tumor(LN+)
- 覆盖面板（2 格）：`A, B`
- 复刻图：`figures/sfig03_replica.png` (3180x3480 px)
- 原图并排对比：`figures/sfig03_side_by_side.png` (3739x2100 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/sfig03_notes.md`

### Supp. Fig. 4 — Pooled 4-slice Visium RCTD cell-type enrichment Z-score heatmap, per-cluster spot proportion violins, and 16-cluster spatial composition pies
- 覆盖面板（3 格）：`A, B, C`
- 复刻图：`figures/sfig04_replica.png` (3300x3720 px)
- 原图并排对比：`figures/sfig04_side_by_side.png` (3624x2100 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/sfig04_notes.md`

### Supp. Fig. 5 — Five-method stacked violin comparison of CancerSEA Metastasis activity across malignant epithelial subtypes
- 覆盖面板（1 格）：`A`
- 复刻图：`figures/sfig05_replica.png` (2250x1680 px)
- 原图并排对比：`figures/sfig05_side_by_side.png` (3821x1500 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/sfig05_notes.md`

### Supp. Fig. 6 — TCGA-THCA (n = 505) multi-track oncoplot integrating Ti/Tv substitution spectrum, top-10 somatic mutations, 14 CancerSEA pathways, LOESS trends, and clinical tracks
- 覆盖面板（1 格）：`A`
- 复刻图：`figures/sfig06_replica.png` (3960x2400 px)
- 原图并排对比：`figures/sfig06_side_by_side.png` (6080x1900 px)
- 铁律 7 伴随统计披露：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/sfig06_notes.md`
