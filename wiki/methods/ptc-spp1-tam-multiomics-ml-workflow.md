---
type: method
id: ptc-spp1-tam-multiomics-ml-workflow
title: 甲状腺乳头状癌 SPP1+ TAM 多组学与111组合ML预测流程
status: draft
method_kind: workflow
tags:
- single-cell
- transcriptomics
- multi-omics
- machine-learning
- survival-analysis
data_domains:
- single-cell
- spatial-omics
- bulk-transcriptomics
- clinical-prognosis
- genomics-epigenomics
- multi-omics
inputs: []
outputs: []
source:
  kind: written
  url: https://doi.org/10.1038/s41698-026-01774-7
license: LicenseRef-Literature-Workflow
cite:
- 'Sun J, Huai J, Zhu W, Zhou Z, Wang Y, Xu S, Zhao T, Wang Y, Zhou X, Fang S, Zhang
  J, Huang Y, Shi R. AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages
  as a therapeutic target and predicts lymph node metastasis in papillary thyroid
  cancer. npj Precision Oncology. 2026;10:452. DOI: 10.1038/s41698-026-01774-7'
favorite: false
summary: 文献《AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as
  a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer》（Sun
  et al., npj Precision Oncology 2026;10:452, PMID 43064763, PMC13788201）全原生 R/Python
  多组学与防泄漏 111 组合机器学习复刻流程，覆盖 12 张计算主附图（92 原子 Panel + 17 诚实排除面板，Fig. 6A–D 另于 workflow.exclusions
  排除）、18 份分析脚本（27 唯一 1:1 步骤）、37 套铁律 7 gold 模板及 12 份分层披露说明。
keywords:
- 文献复刻
- paper-replication
- papillary-thyroid-cancer
- PTC
- SPP1+ TAM
- TM4SF1+ Malig
- spatial-transcriptomics
- bulk-rna
- tumor-microenvironment
- TCGA-THCA
- GTEx
- GSE250521
- GSE29265
- GSE60542
- GSE33630
- GSE6004
- GSE35570
- Seurat
- scDblFinder
- decontX
- Harmony
- scDist
- irGSEA
- GeneNMF
- infercnvpy
- CytoTRACE2
- Monocle2
- Libra
- GseaVis
- CellChat
- spacexr-RCTD
- SpaGene
- phenoptr
- GSVA
- survminer
- rmda
- pROC
- 111-combination-ML
data_contract:
  input: 公开多组学真实数据集（Zenodo 10.5281/zenodo.22290057 PTC scRNA-seq 28,963 细胞/5 样本/3
    供体；GSE250521 4 张 10x Visium 空间切片 16,293 spots；TCGA-THCA 505–515 例 + GTEx 279 例
    + 5 套 GEO Meta-PTC 队列 GSE29265/60542/33630/6004/35570）与原文献 Methods 及附加材料 MOESM1–MOESM3。
  output: 12 张 1:1 复刻主附图（92 原子 Panel 脚本 + 12 份铁律 7 notes/*_notes.md 分层披露档案）、Schema-v2
    panel-manifest.yaml 与 method-manifest.yaml、92 项 verified panel-receipts.json、37
    套铁律 7 gold 绘图模板（含 9 项 promote-default 与 2 项跨槽迁移）、5 份最小标准接口页及 7 个衍生 verified 方法实现。
scale_down_boundary: 基于原文献公开多组学真实数据（Zenodo scRNA-seq 28,963 细胞/5 样本/3 供体，GSE250521
  4 张 Visium 切片 16,293 spots，TCGA-THCA 与 GTEx 及 5 套 GEO 外部队列）在 Windows 本地全原生 R/Python
  复现；Steps 01–06 在全量无偏 QC 底座实跑，Step 07 采用无偏封顶参考矩阵逐切片 RCTD 缓存；Step 09 严格执行 70/30 患者级分层锁定划分（318
  训练/137 锁定测试/33 外部 Meta-PTC 零患者重叠）与冻结阈值双轨验证；LN+ 单供体（P02/PTC_4）跨组比较统一界定为描述性探索边界。
derived_methods:
- binary-ml-benchmark
- differential-expression
- gene-set-scoring
- molecular-subtyping-clustering
- spatial-transcriptomics-microenvironment
- trajectory-inference
derived_templates:
- dual-scale-pathway-comp-heatmap
- spatial-nn-kde-overlap
- ml-111-combo-auc-heatmap
- nmf-metaprogram-sensitivity
- cancersea-multitrack-oncoplot
- seurat-faceted-multibox-dotplot
- roe-centered-colorbar-heatmap
- scdist-perturbation-diverging-bar
- scdist-perturbation-ci-forest
- irgsea-activated-upset
- irgsea-bidirectional-rra-bubble
- borderless-violin-pointrange
- split-half-violin-pointrange
- stacked-zero-gap-multi-method-violin
- outlier-free-classic-grouped-boxplot
- infercnv-chromosome-heatmap
- monocle2-ddrtree-pseudotime-ridges
- gseavis-multigrid-running-es
- cellchat-zero-collision-circle
- cellchat-dual-cohort-highlight-bubble
- spatial-black-canvas-hotspot
- beeswarm-median-iqr-brackets
- grouped-spearman-lm-scatter
- km-paired-topbox-survminer
- aligned-table-arrow-forest
- concentric-funnel-ml-upset
- ml-multimodel-roc-panel
- ml-single-roc-bootstrap-ci
- ml-multimodel-pr-curve
- rmda-dual-axis-dca
- ml-threshold-tradeoff-facets
- ml-decile-calibration-curve
- ml-prob-threshold-boxplot
- ml-thick-gap-confusion-card
- libra-deltapct-volcano
- discrete-1dkde-quantile-band
- deg-rank-waterfall-ribbon
---
# 甲状腺乳头状癌 SPP1+ TAM 多组学与111组合ML预测流程

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：LicenseRef-Literature-Workflow
- 引用：Sun J, Huai J, Zhu W, Zhou Z, Wang Y, Xu S, Zhao T, Wang Y, Zhou X, Fang S, Zhang J, Huang Y, Shi R. AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer. npj Precision Oncology. 2026;10:452. DOI: 10.1038/s41698-026-01774-7
- 标签：single-cell、transcriptomics、multi-omics、machine-learning、survival-analysis
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/ptc-spp1-tam-multiomics-ml-workflow/code/00_cohort_reconciliation.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/00_cohort_reconciliation.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/01_scrna_qc_harmony.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/01_scrna_qc_harmony.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/02_roe_scdist_rra.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/02_roe_scdist_rra.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/02b_irgsea_native.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/02b_irgsea_native.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/03_epithelial_genenmf.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/03_epithelial_genenmf.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/04_epithelial_infercnv_trajectory.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/04_epithelial_infercnv_trajectory.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/04b_epithelial_infercnvpy.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/04b_epithelial_infercnvpy.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/04c_monocle2_native.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/04c_monocle2_native.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/05_myeloid_subtyping_polarization.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/05_myeloid_subtyping_polarization.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/05b_libra_native.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/05b_libra_native.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/05c_export_gsea_obj.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/05c_export_gsea_obj.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/06_cellchat_crosstalk.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/06_cellchat_crosstalk.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/06b_export_cellchat_obj.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/06b_export_cellchat_obj.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/07_spatial_visium_rctd_spagene.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/07_spatial_visium_rctd_spagene.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/07b_phenoptr_native.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/07b_phenoptr_native.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/08_bulk_ssgsea_survival_oncoplot.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/08_bulk_ssgsea_survival_oncoplot.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/08b_sfig06_complete_tracks.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/08b_sfig06_complete_tracks.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/09_ml_111_combinations.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/09_ml_111_combinations.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig01.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig01.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig02.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig02.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig03.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig03.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig04.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig04.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig05.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig05.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig07.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig07.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig01.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig01.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig02.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig02.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig03.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig03.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig04.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig04.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig05.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig05.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig06.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig06.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/panel_spec.yaml](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/panel_spec.yaml) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/theme_npj_po.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/theme_npj_po.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/theme_tokens.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/theme_tokens.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/README.md](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/README.md) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/runtime.json](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/runtime.json) · 独立 Panel 脚本：共 97 个（见前端「论文复刻」面板）
- 面板覆盖清单：13 张图 / 109 条面板条目（实测/补表 0、本地重算 92、代理 0、剔除湿实验 5、剔除示意图 1、剔除显微影像 11），引用 41 套去重模板

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

全原生 R/Python 复刻 Sun et al. (*npj Precision Oncology*, 2026;10:452, DOI `10.1038/s41698-026-01774-7`, `PMID 43064763`, `PMC13788201`) 整合甲状腺乳头状癌（PTC）单细胞转录组（scRNA-seq）、10x Visium 空间转录组、多中心 Bulk RNA-seq / 临床随访 / 体细胞突变队列与 12 算法 111 组合机器学习框架的完整计算链路：系统解析 `TM4SF1+` 恶性上皮细胞干性元程序（`GeneNMF` `MP8`）、缺氧/M2 极化 **`SPP1+ TAM`** 亚群、空间 **`SPP1–CD44`** 邻近通讯生态位及其驱动淋巴结转移（LNM）的临床预测价值。

- **课题复盘卡**：[[projects/2026-sun-ptc-spp1-tam|甲状腺乳头状癌 SPP1+ TAM 多组学机制与 111 组合机器学习转移预测（Sun et al., 2026）]]
- **1:1 视觉对照画廊**：[12 张计算主附图 1:1 视觉对比画廊（12/12 PASS · 92 原子 Panel）](../../gallery/2026-11-28-sun-ptc-spp1-tam/source.md)
- **铁律 7 伴随披露档案**：`methods/ptc-spp1-tam-multiomics-ml-workflow/notes/README.md`（12 份分图独立方法学、供体边界与统计校验说明）

## 数据诚实边界与排除清单

1. **全量无偏 QC 底座与防 OOM 策略**：
   - Discovery scRNA-seq（Zenodo `10.5281/zenodo.22290057`）：全量无偏 QC 保留 `28,963` 细胞 × `18,111` 基因（5 样本 / 3 例独立患者：`ANT` 2 供体、`Tumor(LN−)` 2 供体、`Tumor(LN+)` **`n = 1` 供体 `P02`**）；Steps 01–06 全部在无偏全量 QC 底座实跑。
   - Visium 空间转录组（`GSE250521`）：4 张 PTC 切片共计 `16,293` 个 `55 μm` spots（`GSM7980864_PTC_1`、`GSM7980865_PTC_2`、`GSM7980866_PTC_3` 为 3 张 `LN−` 切片；`GSM7980867_PTC_4` 为 **`n = 1` `LN+` 切片**）；`spacexr::RCTD` 使用无偏封顶参考矩阵并保留全部罕见群（`SPP1+ TAM`、`TM4SF1+ Malig`）。
   - 多队列 Bulk 与防泄漏划分：`TCGA-THCA` + `GTEx` + 5 套 GEO `Meta-PTC`（`GSE29265`、`GSE60542`、`GSE33630`、`GSE6004`、`GSE35570`）经 `00_cohort_reconciliation.py` 逐例对账剔除 `pNX`/缺失标签；**Step 8 描述性 `ComBat` 与 Step 9 机器学习严格物理隔离**。Step 9 锁定患者级 70/30 分层划分（`318` 训练 / `137` 锁定测试 / `33` 外部 `Meta-PTC`，零患者重叠），在嵌套 5-fold 内层独立完成 1,000 次 80% 稳定性筛选与 111 组合建模，冻结训练集 OOF Youden 阈值并锁定 `pROC::roc(direction = "<")`，双轨报告探索性跨队列比较与独立冻结泛化评估。
2. **单供体/单切片共线性声明**：
   - scRNA-seq `Tumor(LN+)` 仅 `1` 例供体（`P02`），Visium `LN+` 仅 `1` 张切片（`PTC_4`），LN 状态与供体/切片效应完全共线；细胞级 `Ro/e`、`scDist`、`Libra`、`CellChat` 与 spot 级 `SpaGene`/`phenoptr` 的 `LN+` 跨组比较统一界定为**描述性探索可视化**，严禁宣称可推广组间统计显著性。
3. **严格排除清单（零伪造、零复制，合法枚举与 `workflow.exclusions` 分离）**：
   - `excluded_schematic`（1）：`Fig. 1A`（实验设计与研究流程概念图）。
   - `excluded_imaging`（11）：`Fig. 5K, 5M, 5N`（临床 FFPE 组织 SPP1 IHC 与 mIHC 显微影像）；`Fig. 6E, 6G, 6I, 6K, 6M, 6N, 6O, 6P`（BCPAP 细胞迁移/侵袭及裸鼠肺转移标本与病理/免疫荧光显微影像）。
   - `excluded_wet_lab`（5）：`Fig. 5L`（15 例临床 FFPE IHC H-score 定量，无公开原始评分）；`Fig. 6F, 6H, 6J, 6L`（BCPAP 细胞功能与裸鼠肺转移结节湿实验定量）。
   - **`Fig. 6A–D`（Owner `e157` 批准于 `workflow.exclusions` 诚实排除，不写入非法 `evidence_tier` 枚举）**：原文所用 `PDB 3CXD` 实为抗骨桥蛋白单抗 `23C3 Fab` 与短表位肽复合物而非全长人 SPP1 受体结构，且原作者未公开 GROMACS `.xvg/.xtc/.trr/.tpr` 模拟轨迹文件，不具备科学可复现前提。
4. **铁律 1–7 复现保障**：
   - **铁律 5（原生对象直通）**：上游 `02b_irgsea_native.R`、`04c_monocle2_native.R`、`05c_export_gsea_obj.R`、`06b_export_cellchat_obj.R` 均保留轻量原生 R S4 `.rds` 对象直通绘图层（`irGSEA::irGSEA.upset/bubble`、`monocle::plot_cell_trajectory`、`GseaVis::gseaNb`、`CellChat::netVisual_circle/bubble`）。
   - **铁律 6–7（400-DPI 解剖卡 + 纯画布分层披露 + 光学字号守恒）**：全部 92 格均具备 8 字段 `code/figures/panel_spec.yaml` 解剖卡，画布零灰字免责声明，全部统计边界分层归档于 `notes/*_notes.md`。

## 适用

- 适用于整合肿瘤原发灶/癌旁单细胞转录组、10x Visium 空间转录组、多中心 Bulk 表达与临床预后/突变数据以及多算法二分类机器学习预测基准的转化医学研究。
- 原文开源代码仓库：无（严格按 Methods、Supplementary Tables 1–3 与 Supplementary Data 1–2 全原生重建）。
- 关联公开数据编号：`Zenodo 10.5281/zenodo.22290057`、`GSE250521`、`TCGA-THCA`、`GTEx`、`GSE29265`、`GSE60542`、`GSE33630`、`GSE6004`、`GSE35570`。
- 附加材料：`41698_2026_1774_MOESM1_ESM.pdf`、`41698_2026_1774_MOESM2_ESM.xlsx`、`41698_2026_1774_MOESM3_ESM.xlsx`（仅作只读结果对账参考，绝不反推特征筛选、划分或阈值）。

## 不适用

- **不可把 `LN+ n = 1` 单供体（`P02`）或单张 Visium 切片（`PTC_4`）的细胞/spot 级名义 P 值外推为人群水平组间统计推断**。
- **不可将 Step 8 用于描述性可视化的 `Meta-PTC` `ComBat` 表达矩阵传入 Step 9 机器学习训练或验证**，亦不可在跨队列合并后拟合特征筛选、标准化或最佳分类阈值。
- **不可取消 `pROC::roc(direction = "<")` 方向锁定**，否则 AUC < 0.50 的弱模型会被静默翻转为高分。
- **不可在未提供完整受体结构与模拟轨迹的情况下虚构 `Fig. 6A–D` 分子对接或分子动力学曲线**。

## 输入

公开多组学真实数据集（位于本地工程工作区 `<sources_root>/papers/pmc13788201/`，各派生模板与方法均已绑定标准接口 `wiki/interfaces/`）：
- scRNA-seq：Zenodo `10.5281/zenodo.22290057`（5 样本 / 3 患者，QC 后 `28,963` 细胞 × `18,111` 基因）。
- 10x Visium 空转：`GSE250521` 4 张 PTC 切片（`GSM7980864`–`GSM7980867`，`16,293` spots）。
- Bulk RNA-seq / 临床 / 突变：`TCGA-THCA`（含 cBioPortal MAF `n = 505` 与生存/pN 临床表）+ `GTEx` 正常甲状腺 + 5 套 GEO `Meta-PTC` 队列（`GSE29265`/`60542`/`33630`/`6004`/`35570`）。

## 怎么做

1. **Step 00（`code/00_cohort_reconciliation.py`）**：跨队列临床口径统一（`pN0/pN1/pNX`）、样本去重与防泄漏底座对账（`paper_specific_only`）。
2. **Step 01（`code/01_scrna_qc_harmony.R`）**：`scDblFinder` 双细胞剔除 + `decontX` 去污染 + `Harmony` 去批次整合 + Seurat 8 谱系冻结注释。
3. **Step 02 & 02b（`code/02_roe_scdist_rra.R`, `code/02b_irgsea_native.R`）**：STARTRAC-dist `Ro/e`、`scDist` 扰动距离与原生 `irGSEA` 多法双向 RRA（Hallmark 6 法 / CancerSEA 5 法，留存原生 `.rds`）。
4. **Step 03（`code/03_epithelial_genenmf.R`）**：逐样本 `GeneNMF` 瘤内共识元程序（`MP1–MP8`）与 `nMP = 4–12` 五指标敏感性分析。
5. **Step 04, 04b & 04c（`code/04_epithelial_infercnv_trajectory.R`, `code/04b_epithelial_infercnvpy.py`, `code/04c_monocle2_native.R`）**：`infercnvpy 0.6.1` 全染色体 CNV 推断、`CytoTRACE2` 干性客观定根、辅助 `Slingshot` 核验与原生 `Monocle 2` (`DDRTree`, 含 `igraph >= 2.2` `neimode -> mode` 垫片) 分支轨迹。
6. **Step 05, 05b & 05c（`code/05_myeloid_subtyping_polarization.R`, `code/05b_libra_native.R`, `code/05c_export_gsea_obj.R`）**：11 髓系亚群注释、UCell M1/M2 与 13 免疫功能评分、原生 `Libra` 单细胞差异表达（含单供体边界声明）、`fgsea` 与 `clusterProfiler::GSEA` S4 对象导出直通 `GseaVis::gseaNb()`。
7. **Step 06 & 06b（`code/06_cellchat_crosstalk.R`, `code/06b_export_cellchat_obj.R`）**：`CellChat 2.2` 分层（`LN−` vs `LN+`）配受体网络推断（`SPP1–CD44` 轴）与原生 S4 `.rds` 直通导出。
8. **Step 07 & 07b（`code/07_spatial_visium_rctd_spagene.R`, `code/07b_phenoptr_native.R`）**：4 张 Visium 切片 `spacexr::RCTD` 反卷积、`SpaGene` 空间 L-R 共定位（`152` 空间 Marker）与原生 `phenoptr::find_nearest_distance` 跨点排除自身最近邻对账。
9. **Step 08 & 08b（`code/08_bulk_ssgsea_survival_oncoplot.R`, `code/08b_sfig06_complete_tracks.R`）**：多队列 `GSVA::ssgseaParam` 描述性反演（`ComBat` 与 Step 9 严格隔离）、`survminer` OS/PFS KM 与 PH 检验、60 月固定时点 Logistic/Firth OR，以及 `n = 505` TCGA-THCA 5 轨 Oncoplot 宽表整理。
10. **Step 09（`code/09_ml_111_combinations.R`）**：患者级 70/30 锁定划分（`318` 训练 / `137` 锁定测试 / `33` 外部 `Meta-PTC`，零患者重叠）+ 嵌套 5-fold 内层 1,000 次稳定性筛选 + 12 算法 111 组合基准 + 冻结阈值双轨评估 + `rmda` 双轴 DCA 与分箱校准曲线。

## 代码

- **本地工程工作区**：`<sources_root>/papers/pmc13788201/`（`src/` 全量分步分析、原子面板与无损拼版脚本）
- **Wiki 固定代码存档**：`methods/ptc-spp1-tam-multiomics-ml-workflow/code/`（18 份分步分析脚本 + 92 份原子面板脚本 + 5 份 `*_helpers.R` + 12 份 `compose_*.py` + `theme_tokens.R` + `panel_spec.yaml` + `runtime.json`）与 `source/source-manifest.json`（原文无开源仓库，0 个上游脚本）。
- **铁律 7 伴随披露档案**：`methods/ptc-spp1-tam-multiomics-ml-workflow/notes/`（`fig01_notes.md`–`fig05_notes.md`, `fig07_notes.md`, `sfig01_notes.md`–`sfig06_notes.md` + `README.md`）。
- 关联衍生方法家族：[[methods/binary-ml-benchmark]]、[[methods/differential-expression]]、[[methods/gene-set-scoring]]、[[methods/molecular-subtyping-clustering]]、[[methods/spatial-transcriptomics-microenvironment]]、[[methods/trajectory-inference]]
- 关联新建标准接口：[[interfaces/binary-ml-predictions]]、[[interfaces/ml-multi-cohort-auc-matrix]]、[[interfaces/nmf-k-sensitivity-metrics]]、[[interfaces/cnv-chromosome-matrix]]、[[interfaces/spatial-nn-distance-table]]

## 输出

- 12 张 1:1 复刻主附图（Main Fig. 1–5, 7 + Supp. Fig. S1–S6，共 92 个原子计算 Panel）及对应 12 份铁律 7 `notes/*_notes.md` 伴随披露档案。
- Schema-v2 `panel-manifest.yaml`（92 计算格 + 17 合法排除格 = 109 条目，100% 双向覆盖 `code/panels/`）、Schema-v2 `method-manifest.yaml`（27 唯一 1:1 步骤，100% 双向覆盖 18 份分析脚本）、`panel-receipts.json`（92/92 面板 `verified` 字节 SHA-256 收据）。
- 37 套铁律 7 `craft_tier: gold` 绘图模板（含 9 项 `promote-default`、2 项跨槽迁移与 5 份最小标准接口页）及 7 个本篇衍生 `verified` 方法实现。

## 知识关联检查

2026-11-28：已完成全量面板 400-DPI 三同实图去重与双向脚本核对（`panel-manifest.yaml` v2 覆盖 92/92 计算格：37 套 `gold` 覆盖 68 格 + 4 套 `reuse_identical` 覆盖 9 格 + 15 格 `paper_specific_only`，另按合法 `evidence_tier` 排除 17 格并将 `Fig. 6A–D` 诚实记入 `workflow.exclusions`）、全量分析脚本双向核对（`method-manifest.yaml` v2 18/18 脚本 → 27 唯一 `step_id`：7 `method_impl` + 13 `reuse_impl` 全量现网 `verified` + 7 `paper_specific_only`，零指向 `invalid`/`not_run`）、1:1 视觉画廊（`gallery/2026-11-28-sun-ptc-spp1-tam`）及课题复盘卡（[[projects/2026-sun-ptc-spp1-tam]]）双向关联。workflow 页仅记录跨方法串联流程，不声明 `figure_relations` 主记录。

## 使用记录

<!-- user:start -->
<!-- user:end -->
