---
type: project
slug: 2026-sun-ptc-spp1-tam
title: 甲状腺乳头状癌 SPP1+ TAM 多组学机制与 111 组合机器学习转移预测（Sun et al., 2026）
status: active
templates:
- aligned-table-arrow-forest
- beeswarm-median-iqr-brackets
- borderless-violin-pointrange
- cancersea-multitrack-oncoplot
- cellchat-dual-cohort-highlight-bubble
- cellchat-zero-collision-circle
- concentric-funnel-ml-upset
- deg-rank-waterfall-ribbon
- discrete-1dkde-quantile-band
- dual-scale-pathway-comp-heatmap
- feature-umap-contrast-grid
- grouped-spearman-lm-scatter
- gseavis-multigrid-running-es
- infercnv-chromosome-heatmap
- irgsea-activated-upset
- irgsea-bidirectional-rra-bubble
- km-paired-topbox-survminer
- libra-deltapct-volcano
- ml-111-combo-auc-heatmap
- ml-decile-calibration-curve
- ml-multimodel-pr-curve
- ml-multimodel-roc-panel
- ml-prob-threshold-boxplot
- ml-single-roc-bootstrap-ci
- ml-thick-gap-confusion-card
- ml-threshold-tradeoff-facets
- monocle2-ddrtree-pseudotime-ridges
- nmf-metaprogram-sensitivity
- outlier-free-classic-grouped-boxplot
- rmda-dual-axis-dca
- roe-centered-colorbar-heatmap
- scdist-perturbation-ci-forest
- scdist-perturbation-diverging-bar
- scrna-celltype-umap
- scrna-feature-umap-grid
- seurat-faceted-multibox-dotplot
- spatial-black-canvas-hotspot
- spatial-nn-kde-overlap
- split-condition-umap
- split-half-violin-pointrange
- stacked-zero-gap-multi-method-violin
methods:
- batch-integration
- binary-ml-benchmark
- cell-cell-communication
- cell-clustering
- cell-proportion-composition
- cell-type-annotation
- differential-expression
- dimensionality-reduction
- doublet-detection
- gene-set-enrichment
- gene-set-scoring
- genomic-epigenomic-landscape
- immune-infiltration-tme
- molecular-subtyping-clustering
- set-intersection-and-group-stats
- spatial-transcriptomics-microenvironment
- survival-prognosis-analysis
- trajectory-inference
summary: Sun et al. (npj Precision Oncology, 2026;10:452, DOI 10.1038/s41698-026-01774-7,
  PMID 43064763, PMC13788201) 甲状腺乳头状癌 SPP1+ TAM 多组学机制与 111 组合防泄漏机器学习淋巴结转移预测全流程复刻实录：覆盖
  12/12 主附图（92 原子 Panel，12 份铁律 7 伴随披露）、18 份分析脚本（27 唯一 1:1 步骤）、37 套铁律 7 gold 绘图模板（含
  9 项 promote-default 与 2 项跨槽迁移）、5 份最小标准接口与 7 个本篇衍生 verified 方法实现。
---
# 甲状腺乳头状癌 SPP1+ TAM 多组学机制与 111 组合机器学习转移预测（Sun et al., 2026）

- **原文献信息**：Sun J, Huai J, Zhu W, Zhou Z, Wang Y, Xu S, Zhao T, Wang Y, Zhou X, Fang S, Zhang J, Huang Y, Shi R. *AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer*. *npj Precision Oncology* (2026) 10:452 · DOI: `10.1038/s41698-026-01774-7` · PMID: `43064763` · PMCID: `PMC13788201`
- **复刻工作流与源码档案**：[[methods/ptc-spp1-tam-multiomics-ml-workflow|甲状腺乳头状癌 SPP1+ TAM 多组学与111组合ML预测流程]]（本地工程工作区 `<sources_root>/papers/pmc13788201/`，Wiki 固定存档 `wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/`）
- **1:1 视觉对照画廊**：[12 张计算主附图 1:1 视觉对比画廊（12/12 PASS · 92 原子 Panel）](../../gallery/2026-11-28-sun-ptc-spp1-tam/source.md)（Main Fig. 1–5, 7 + Supp. Fig. S1–S6；严格排除 `Fig. 1A`、`Fig. 5K–N` 与整张 `Fig. 6`）
- **铁律 7 伴随统计披露档案**：`wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/notes/README.md`（12/12 分图独立方法学与单供体边界说明，画布零灰字污染）

## 知识库资产沉淀总览（Stage 7 P0+P1 全量闭环）

| 资产类别 | 数量 | 核心清单与治理里程碑 |
|---|---|---|
| **计算主附图 & 原子 Panel** | **12 图 / 92 格** | 12/12 获 `Reviewer-QA` 独立只读 Gate 3 `PASS`（铁律 1–7）；`panel-manifest.yaml` (v2) 与 `code/panels/` 100% 双向集合相等（92/92 零孤儿） |
| **铁律 7 `craft_tier: gold` 模板** | **37 套**（覆盖 68 格） | **5 套翻新升 `gold`**（`dual-scale-pathway-comp-heatmap`, `spatial-nn-kde-overlap`, `ml-111-combo-auc-heatmap`, `nmf-metaprogram-sensitivity`, `cancersea-multitrack-oncoplot`）+ **32 套新建 `gold`**（全部通过换数据双边界压测与 `verify-template`） |
| **槽位竞选 `promote-default` & 迁槽** | **9 项竞选 + 2 项迁槽** | `promote-default` 取代旧默认 9 槽：`seurat-faceted-multibox-dotplot`, `roe-centered-colorbar-heatmap`, `irgsea-activated-upset`, `borderless-violin-pointrange`, `monocle2-ddrtree-pseudotime-ridges`, `gseavis-multigrid-running-es`, `grouped-spearman-lm-scatter`, `km-paired-topbox-survminer`, `cancersea-multitrack-oncoplot`；跨槽迁移 `ml-111-combo-auc-heatmap`（→ `binary-ml-benchmark/heatmap`）与 `cancersea-multitrack-oncoplot`（`heatmap→oncoprint`） |
| **现网三同复用 & 单篇专属** | **4 套复用（9 格）+ 15 格专属** | 实图核验 `✓/✓/✓` 复用：`scrna-celltype-umap`、`split-condition-umap`、`scrna-feature-umap-grid`、`feature-umap-contrast-grid`；15 格强定制版式归档于 workflow `code/panels/` |
| **新建最小标准接口页** | **5 份** | [[interfaces/binary-ml-predictions]]、[[interfaces/ml-multi-cohort-auc-matrix]]、[[interfaces/nmf-k-sensitivity-metrics]]、[[interfaces/cnv-chromosome-matrix]]、[[interfaces/spatial-nn-distance-table]]（37/37 `gold` 模板 100% 绑定标准接口） |
| **分析脚本 & `verified` 方法实现** | **18 脚本 / 27 步 / 7 新旧衍生 + 13 复用** | `method-manifest.yaml` (v2) 100% 覆盖 `00..09*.{R,py}`（零孤儿、零 `invalid`/`not_run`）；**7 个衍生 `verified` 实现**（Wave A 新增 `gene-set-scoring/irgsea-multi-method-rra`、`trajectory-inference/monocle2-ddrtree-trajectory`、`differential-expression/libra-singlecell-donor-boundary` + 既有 `scdist-perturbation-distance`、`genenmf-intratumoral-mp`、`spagene-spatial-lr`、`nested-cv-ml-benchmark`）+ **13 个 `verified` 现网复用实现** |

## 6 阶段科学步进走线实录

### Stage 1（Fig. 1B–J & Supp. Fig. S1）：PTC 全景单细胞图谱、Ro/e、scDist 与原生 irGSEA RRA
- **科学问题与底座**：基于 Zenodo `10.5281/zenodo.22290057` 公开 PTC 单细胞全量无偏 QC 底座（`28,963` 细胞 × `18,111` 基因，5 样本 / 3 例患者：`ANT` 2 供体、`Tumor(LN−)` 2 供体、`Tumor(LN+)` 1 供体 `P02`），以 `scDblFinder` + `decontX` + `Harmony` 整合注释 8 大细胞谱系。
- **核心算法与模板**：[[methods/doublet-detection]] + [[methods/batch-integration]] + [[methods/cell-proportion-composition]] (`roe-tissue-enrichment`) + [[methods/differential-expression]] (`scdist-perturbation-distance`) + [[methods/gene-set-scoring]] (`irgsea-multi-method-rra`)；产出 [[templates/seurat-faceted-multibox-dotplot]]、[[templates/roe-centered-colorbar-heatmap]]、[[templates/scdist-perturbation-diverging-bar]]、[[templates/irgsea-activated-upset]]、[[templates/irgsea-bidirectional-rra-bubble]]。
- **实跑与边界**：原生 `irGSEA::irGSEA.upset` 显式过滤 `direction == "up"` 精确复现激活 Hallmark 交集（`LN−` 69 项 / `LN+` 45 项）；明确声明 `LN+ n = 1` 供体共线边界仅作描述性探索，相关统计细目留存 `notes/fig01_notes.md`。

### Stage 2（Fig. 2A–O & Supp. Fig. S2, S3, S5）：上皮瘤内共识元程序（GeneNMF）、infercnvpy 与 Monocle 2 演化
- **科学问题与算法**：在 `2,528` 上皮细胞上运行逐样本 `GeneNMF`（`nMP = 4–12` 敏感性扫描锁定 `MP1–MP8`）、`infercnvpy 0.6.1`（T/B 参考、`chr1–22`）、`CytoTRACE2` 客观定根与原生 `Monocle 2` (`DDRTree`) 拟时序分支推断，并以原生 `irGSEA` CancerSEA 5 法 RRA 评估恶性亚群干性与转移潜能。
- **核心模板与方法**：[[methods/molecular-subtyping-clustering]] (`genenmf-intratumoral-mp`) + [[methods/genomic-epigenomic-landscape]] (`infercnvpy-totalcnv`) + [[methods/trajectory-inference]] (`cytotrace2-potency`, `monocle2-ddrtree-trajectory`)；产出 [[templates/nmf-metaprogram-sensitivity]]、[[templates/infercnv-chromosome-heatmap]]、[[templates/monocle2-ddrtree-pseudotime-ridges]]、[[templates/borderless-violin-pointrange]]、[[templates/discrete-1dkde-quantile-band]]、[[templates/stacked-zero-gap-multi-method-violin]]。

### Stage 3（Fig. 3A–O）：髓系精细分群、SPP1+ TAM 极化/缺氧重编程、Libra DEG 与 GseaVis
- **科学问题与算法**：重聚类 `11` 髓系亚群（含 `1,142` 巨噬细胞，4 亚型），完成 `Ro/e` + `scDist` 95% CI 森林图、原生 `Libra::run_de(singlecell, wilcox)` 差异火山图、`Monocle 2` 巨噬细胞分支轨迹、双色阶 M1/M2 + CancerSEA 复合热图、13 项免疫功能无离群点箱线图及 `clusterProfiler::GSEA` S4 对象直通原生 `GseaVis::gseaNb()` 2×2 富集曲线。
- **核心模板与方法**：[[methods/differential-expression]] (`libra-singlecell-donor-boundary`) + [[methods/gene-set-enrichment]] (`fgsea-msigdb-enrichment`, `clusterprofiler-gseavis`)；产出 [[templates/scdist-perturbation-ci-forest]]、[[templates/libra-deltapct-volcano]]、[[templates/dual-scale-pathway-comp-heatmap]]、[[templates/split-half-violin-pointrange]]、[[templates/deg-rank-waterfall-ribbon]]、[[templates/outlier-free-classic-grouped-boxplot]]、[[templates/gseavis-multigrid-running-es]]。

### Stage 4（Fig. 4A–K & Supp. Fig. S4）：CellChat SPP1–CD44 通讯与 Visium 空间生态位近邻验证
- **科学问题与算法**：以 `CellChat 2.2`（`triMean`, `min.cells=10`）对比 `LN−` 与 `LN+` 中 `SPP1+ TAM ↔ TM4SF1+ Malig` 通讯网络并留存原生 S4 RDS 对象；在 `GSE250521` 4 张 10x Visium 切片（`16,293` spots：`3 LN−` + `1 LN+` `PTC_4`）实跑 `spacexr::RCTD`、`SpaGene` 空间共定位（导出 `markers_spp1_spatial_152.tsv`）与原生 `phenoptr::find_nearest_distance` 跨点排除自身最近邻距离对账（与 `FNN` 误差 `5.1e-13`）。
- **核心模板与方法**：[[methods/cell-cell-communication]] (`cellchat-lr-inference`) + [[methods/spatial-transcriptomics-microenvironment]] (`rctd-spatial-deconv`, `spagene-spatial-lr`)；产出 [[templates/cellchat-zero-collision-circle]]、[[templates/cellchat-dual-cohort-highlight-bubble]]、[[templates/spatial-black-canvas-hotspot]]、[[templates/spatial-nn-kde-overlap]]。

### Stage 5（Fig. 5A–J & Supp. Fig. S6）：多队列 Bulk ssGSEA 反演、生存预后与 TCGA-THCA 多轨突变全景
- **科学问题与算法**：先以 `00_cohort_reconciliation.py` 完成全量样本 ID 对账与 `pNX` 严格剔除；通过 `GSVA::ssgseaParam` 在 `TCGA-THCA` + `GTEx` 与 5 套 GEO `Meta-PTC`（描述性 `ComBat`，与 Step 9 严格隔离）验证 `SPP1+ TAM` 与 `TM4SF1+ Malig` 协同升高；在 `TCGA-THCA` 完成 OS/PFS `maxstat` 与中位数双截断 `survminer` KM 曲线、PH 检验及固定 60 月删失剔除 Logistic/Firth OR 森林图；通过 `08b_sfig06_complete_tracks.R` 在 `n = 505` 患者上补齐 5 轨锁定多轨 Oncoplot。
- **核心模板与方法**：[[methods/gene-set-scoring]] (`gsva-bulk-scoring`) + [[methods/survival-prognosis-analysis]] (`cox-km-maxstat-exploratory`, `cox-km-fixed-cutpoint`)；产出 [[templates/beeswarm-median-iqr-brackets]]、[[templates/grouped-spearman-lm-scatter]]、[[templates/km-paired-topbox-survminer]]、[[templates/aligned-table-arrow-forest]]、[[templates/cancersea-multitrack-oncoplot]]。

### Stage 6（Fig. 7A–P）：零泄漏 12 算法 111 组合嵌套 CV 机器学习淋巴结转移预测基准
- **科学问题与防泄漏铁律**：融合无偏单细胞 Top 300 + 空转 152 `SPP1+ TAM` 候选特征，先锁定患者级 70/30 分层划分（`318` 训练 / `137` 锁定测试 / `33` 外部 `Meta-PTC`，零患者交集，收据 `runs/step09_split_receipt.json` 全程零漂移）；在 5-fold 嵌套 CV 内层独立执行 1,000 次 80% 重采样稳定性筛选与全部 111 组合建模；锁定 `pROC::roc(direction = "<")` 并冻结训练集 OOF Youden 阈值，双轨输出探索性跨队列比较与独立冻结泛化评估（含 `rmda` 双轴 DCA 与分箱校准曲线）。
- **核心模板与方法**：[[methods/binary-ml-benchmark]] (`nested-cv-ml-benchmark`)；全空域补齐 10 套 ML 评估 `gold` 模板：[[templates/concentric-funnel-ml-upset]]、[[templates/ml-111-combo-auc-heatmap]]、[[templates/ml-multimodel-roc-panel]]、[[templates/ml-single-roc-bootstrap-ci]]、[[templates/ml-multimodel-pr-curve]]、[[templates/rmda-dual-axis-dca]]、[[templates/ml-threshold-tradeoff-facets]]、[[templates/ml-decile-calibration-curve]]、[[templates/ml-prob-threshold-boxplot]]、[[templates/ml-thick-gap-confusion-card]]。

## 核心防坑与工程避障沉淀（9 条硬经验）

1. **`pROC::roc(direction = "<")` 显式锁定防 AUC < 0.5 静默翻转**：`pROC::roc()` 默认 `direction = "auto"` 会把低于 `0.50` 的弱模型自动翻转成 `1 - AUC` 制造虚假高分；全流程强制锁定 `levels = c(0, 1), direction = "<"`，确保跨队列评估与 `ml-single-roc-bootstrap-ci`、`ml-111-combo-auc-heatmap` 真实反映低 AUC 退化。
2. **`igraph >= 2.2` `neimode -> mode` 运行时垫片兼容 `Monocle 2`**：新版 `igraph 2.3.4` 废弃 `dfs(neimode=)` 参数导致 `monocle::orderCells()` 直接崩溃，通过在脚本与方法实现 `monocle2-ddrtree-trajectory` 内注入轻量 `neimode -> mode` 命名空间垫片，彻底根治崩溃且不修改系统 R 库。
3. **`irGSEA::irGSEA.upset` 显式过滤 `direction == "up"`**：原生 `irGSEA` RRA 结果同时包含 `up` 与 `down` 双向条目，若未显式筛选 `direction == "up"` 且限定名义 `p < 0.05`，会导致激活通路交集数被下调通路污染；该校验已固化入 `irgsea-multi-method-rra` 与 `irgsea-activated-upset`。
4. **`rmda::plot_decision_curve` `cost.benefit.axis = FALSE` + `Add_CostBenefit_Axis()` 防巨幅边距**：在紧凑多面板画布中直接开启默认 `cost.benefit.axis = TRUE` 会强占底部边距导致坐标轴裁切或留白爆炸，改用 `cost.benefit.axis = FALSE` 配合显式控制位置的 `Add_CostBenefit_Axis()` 精确还原 6 刻度双底轴。
5. **`ComplexHeatmap::anno_points` 忽略 `smooth` 参数 → `decorate_annotation()` 叠加真 `loess`**：`ComplexHeatmap::anno_points(..., smooth = TRUE)` 在多轨 Oncoplot 中不会绘制真实局部回归平滑线，须通过 `decorate_annotation()` 在渲染后按原始患者序号叠加真实 `stats::loess()` 曲线（已固化于 `cancersea-multitrack-oncoplot`）。
6. **`LN+ n = 1` 单供体/单切片共线性严格界定为描述性边界**：发现集 scRNA-seq（`P02`）与 Visium 空转（`PTC_4`）的 `LN+` 组均仅含 `n = 1` 独立生物学供体/切片，LN 状态与供体效应完全共线；细胞级 `Ro/e`、`scDist`、`Libra`、`CellChat` 与 spot 级 `SpaGene`/`phenoptr` 严禁宣称可推广组间统计推断，须在 `notes/*_notes.md` 与方法前置红线（`preconditions`）如实披露。
7. **Step 8 描述性 `ComBat` 与 Step 9 机器学习严格物理隔离**：Step 8 仅用于 Fig. 5 描述性可视化而对 5 套 GEO `Meta-PTC` 执行 `limma + sva::ComBat`；Step 9 严禁读取 Step 8 的 ComBat 产物，亦严禁跨队列联合标准化或把 `pN` 标签作 ComBat 协变量，确保 `318 / 137 / 33` 锁定划分零信息泄漏。
8. **`Fig. 6A–D`（PDB `3CXD`）科学不可复现诚实排除**：经核查原文所用 `PDB 3CXD` 实为抗骨桥蛋白单抗 `23C3 Fab` 与短表位肽复合物而非全长人 SPP1 受体结构，且未公开 GROMACS 轨迹；经老板 `e157` 批准整张排除 `Fig. 6`，并在 `panel-manifest.yaml` 仅对 `Fig. 6E–P` 使用合法 `excluded_wet_lab`/`excluded_imaging` 枚举，将 `Fig. 6A–D` 诚实记录于 `workflow.exclusions` 与正文说明。
9. **铁律 7 画布净洁 + `notes/*_notes.md` 分层披露 + 光学字号守恒**：彻底根除在发表级画布顶/底印制灰白副标题或 QA 免责条幅的反模式，把全部供体边界、截断上限、检验族与样本计数分层归档至伴随 `notes/*_notes.md`，同时按 `画布宽 / 7.2 in` 等比守恒字号与线宽，在 100% 整图阅读比例下 1:1 匹配原刊排版质感。
