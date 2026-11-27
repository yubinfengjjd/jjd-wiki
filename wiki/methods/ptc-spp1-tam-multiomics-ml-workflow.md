---
type: method
id: ptc-spp1-tam-multiomics-ml-workflow
title: 甲状腺乳头状癌 SPP1+ TAM 多组学与111组合ML预测流程
status: draft
method_kind: workflow
tags:
- single-cell
- spatial-transcriptomics
- bulk-rna
- machine-learning
- tumor-microenvironment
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
license: LicenseRef-Literature-Workflow
cite:
- 'AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as a therapeutic
  target and predicts lymph node metastasis in papillary thyroid cancer (npj Precision
  Oncology, 2026) DOI: 10.1038/s41698-026-01774-7'
favorite: false
summary: 文献《AI-driven multi-omics identifies SPP1⁺ t》纯生信方法拆解与复刻组合流程（已剔除湿实验，含正文-附加材料映射与双份代码存档）。
keywords:
- 文献复刻
- TCGA-THCA
- GSE29265
- GSE60542
- GSE33630
data_contract:
  input: 原始数据/抽样子集（TCGA-THCA, GSE29265, GSE60542, GSE33630, GSE6004, GSE35570, GSE250521,
    TCGA-THAC）与文献 Methods/附加材料流程。
  output: 复用方法分支（binary-ml-benchmark, differential-expression, gene-set-scoring, molecular-subtyping-clustering,
    spatial-transcriptomics-microenvironment, trajectory-inference）、本地 `src/` 与 Wiki
    `methods/ptc-spp1-tam-multiomics-ml-workflow/code/` 源码及复刻可视化模板。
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
- 引用：AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer (npj Precision Oncology, 2026) DOI: 10.1038/s41698-026-01774-7
- 标签：single-cell、spatial-transcriptomics、bulk-rna、machine-learning、tumor-microenvironment、survival-analysis
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/ptc-spp1-tam-multiomics-ml-workflow/code/00_cohort_reconciliation.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/00_cohort_reconciliation.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/01_scrna_qc_harmony.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/01_scrna_qc_harmony.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/02_roe_scdist_rra.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/02_roe_scdist_rra.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/02b_irgsea_native.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/02b_irgsea_native.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/03_epithelial_genenmf.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/03_epithelial_genenmf.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/04_epithelial_infercnv_trajectory.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/04_epithelial_infercnv_trajectory.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/04b_epithelial_infercnvpy.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/04b_epithelial_infercnvpy.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/04c_monocle2_native.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/04c_monocle2_native.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/05_myeloid_subtyping_polarization.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/05_myeloid_subtyping_polarization.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/05b_libra_native.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/05b_libra_native.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/05c_export_gsea_obj.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/05c_export_gsea_obj.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/06_cellchat_crosstalk.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/06_cellchat_crosstalk.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/06b_export_cellchat_obj.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/06b_export_cellchat_obj.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/07_spatial_visium_rctd_spagene.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/07_spatial_visium_rctd_spagene.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/07b_phenoptr_native.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/07b_phenoptr_native.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/08_bulk_ssgsea_survival_oncoplot.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/08_bulk_ssgsea_survival_oncoplot.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/08b_sfig06_complete_tracks.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/08b_sfig06_complete_tracks.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/09_ml_111_combinations.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/09_ml_111_combinations.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig01.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig01.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig02.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig02.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig03.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig03.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig04.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig04.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig05.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig05.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig07.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_fig07.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig01.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig01.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig02.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig02.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig03.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig03.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig04.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig04.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig05.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig05.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig06.py](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/compose_sfig06.py) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/panel_spec.yaml](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/panel_spec.yaml) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/theme_npj_po.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/theme_npj_po.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/theme_tokens.R](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/figures/theme_tokens.R) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/README.md](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/README.md) · [methods/ptc-spp1-tam-multiomics-ml-workflow/code/runtime.json](/files/wiki/methods/ptc-spp1-tam-multiomics-ml-workflow/code/runtime.json) · 独立 Panel 脚本：共 97 个（见前端「论文复刻」面板）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

复刻文献《AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer》的纯生信分析链路与全量可复刻发表级图表；已明确剔除动物/细胞湿实验部分。

## 适用

- 原文开源代码仓库：无（按 Methods 重建）
- 关联数据编号：TCGA-THCA, GSE29265, GSE60542, GSE33630, GSE6004, GSE35570, GSE250521, TCGA-THAC
- 附加材料：41698_2026_1774_MOESM1_ESM.pdf, 41698_2026_1774_MOESM2_ESM.xlsx, 41698_2026_1774_MOESM3_ESM.xlsx

## 不适用

- 基于原文献公开多组学真实数据（Zenodo scRNA-seq 28,963细胞/5样本/3供体，GSE250521 4张Visium切片16,293 spots，TCGA-THCA 505例及5套GEO外部队列共708例）在Windows本地全原生R/Python复现；ML模块严格执行70/30患者级分层锁定划分（318训练/137锁定测试/33外部Meta队列零重叠）与冻结阈值双轨验证；LN+单供体（P02/PTC_4）跨组比较统一界定为描述性探索边界。

## 输入

详见各关联分析方法与衍生模板数据契约。

## 怎么做

- **步骤 1 · 质控与标准化预处理**：关键词 `seurat, quality control, preprocessing` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 2 · 多样本整合与批次校正**：关键词 `harmony, batch` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 3 · 降维（PCA/UMAP）与细胞聚类**：关键词 `pca, findclusters, clustering` ｜ 附加材料：3 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 4 · 差异表达分析**：关键词 `differential, findallmarkers, limma` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 5 · 功能通路富集与活性评分（GO/KEGG/GSEA/PROGENy/scMetabolism）**：关键词 `enrichment, gsva, pathway` ｜ 附加材料：3 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Supplementary Figure 1, Supplementary Figure 6`
- **步骤 6 · 空间转录组反卷积与邻域定位**：关键词 `rctd, visium, deconvolution, spatial` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Fig. 4, Supplementary Figure 4`
- **步骤 7 · 细胞通讯分析**：关键词 `cellchat, cell-cell communication, ligand-receptor` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 8 · 拟时序/细胞轨迹分析（Monocle2/3/DiffusionMap）**：关键词 `monocle2, trajectory` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 9 · 细胞比例与组织偏好分析（Ro/e）**：关键词 `ro/e, composition` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 10 · 生存分析与预后建模（KM/Cox/Nomogram）**：关键词 `survival` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 11 · 机器学习特征筛选与模型评价**：关键词 `lasso, random forest, xgboost, svm, roc, auc` ｜ 附加材料：3 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`

## 代码

- **本地工程工作区**：`<sources_root>/papers/pmc13788201/`（`upstream_repo/` 原始镜像 + `src/` 分步源码）
- **Wiki 固定代码存档**：`methods/ptc-spp1-tam-multiomics-ml-workflow/source/`（已归档原文脚本 0 个，见 `source-manifest.json`）与 `methods/ptc-spp1-tam-multiomics-ml-workflow/code/`（已归档复刻脚本 132 个）
- 关联分析家族：[[methods/binary-ml-benchmark]]、[[methods/differential-expression]]、[[methods/gene-set-scoring]]、[[methods/molecular-subtyping-clustering]]、[[methods/spatial-transcriptomics-microenvironment]]、[[methods/trajectory-inference]]
- 衍生可视化模板：[[templates/dual-scale-pathway-comp-heatmap]]、[[templates/spatial-nn-kde-overlap]]、[[templates/ml-111-combo-auc-heatmap]]、[[templates/nmf-metaprogram-sensitivity]]、[[templates/cancersea-multitrack-oncoplot]]、[[templates/seurat-faceted-multibox-dotplot]]、[[templates/roe-centered-colorbar-heatmap]]、[[templates/scdist-perturbation-diverging-bar]]、[[templates/scdist-perturbation-ci-forest]]、[[templates/irgsea-activated-upset]]、[[templates/irgsea-bidirectional-rra-bubble]]、[[templates/borderless-violin-pointrange]]、[[templates/split-half-violin-pointrange]]、[[templates/stacked-zero-gap-multi-method-violin]]、[[templates/outlier-free-classic-grouped-boxplot]]、[[templates/infercnv-chromosome-heatmap]]、[[templates/monocle2-ddrtree-pseudotime-ridges]]、[[templates/gseavis-multigrid-running-es]]、[[templates/cellchat-zero-collision-circle]]、[[templates/cellchat-dual-cohort-highlight-bubble]]、[[templates/spatial-black-canvas-hotspot]]、[[templates/beeswarm-median-iqr-brackets]]、[[templates/grouped-spearman-lm-scatter]]、[[templates/km-paired-topbox-survminer]]、[[templates/aligned-table-arrow-forest]]、[[templates/concentric-funnel-ml-upset]]、[[templates/ml-multimodel-roc-panel]]、[[templates/ml-single-roc-bootstrap-ci]]、[[templates/ml-multimodel-pr-curve]]、[[templates/rmda-dual-axis-dca]]、[[templates/ml-threshold-tradeoff-facets]]、[[templates/ml-decile-calibration-curve]]、[[templates/ml-prob-threshold-boxplot]]、[[templates/ml-thick-gap-confusion-card]]、[[templates/libra-deltapct-volcano]]、[[templates/discrete-1dkde-quantile-band]]、[[templates/deg-rank-waterfall-ribbon]]

## 输出

各阶段分析中间表与复刻图表产物。

## 知识关联检查

查重说明：92个计算Panel全量双向覆盖并经400-DPI三同铁律实图去重：5套既有衍生模板翻新升gold（9格）+32套新建铁律7 gold模板（59格，含9项promote-default与2项跨槽迁移）+4套现网模板reuse_identical（9格）+15格paper_specific_only；Fig 1A/5K-N/6E-P按合法evidence_tier排除，Fig 6A-D因PDB 3CXD仅为Fab片段缺全长受体与MD轨迹经Owner e157批准于workflow.exclusions诚实排除。 workflow 页仅记录跨方法串联流程，不声明 `figure_relations` 主记录；已挂载衍生方法：[[methods/binary-ml-benchmark]]、[[methods/differential-expression]]、[[methods/gene-set-scoring]]、[[methods/molecular-subtyping-clustering]]、[[methods/spatial-transcriptomics-microenvironment]]、[[methods/trajectory-inference]]；衍生模板：[[templates/dual-scale-pathway-comp-heatmap]]、[[templates/spatial-nn-kde-overlap]]、[[templates/ml-111-combo-auc-heatmap]]、[[templates/nmf-metaprogram-sensitivity]]、[[templates/cancersea-multitrack-oncoplot]]、[[templates/seurat-faceted-multibox-dotplot]]、[[templates/roe-centered-colorbar-heatmap]]、[[templates/scdist-perturbation-diverging-bar]]、[[templates/scdist-perturbation-ci-forest]]、[[templates/irgsea-activated-upset]]、[[templates/irgsea-bidirectional-rra-bubble]]、[[templates/borderless-violin-pointrange]]、[[templates/split-half-violin-pointrange]]、[[templates/stacked-zero-gap-multi-method-violin]]、[[templates/outlier-free-classic-grouped-boxplot]]、[[templates/infercnv-chromosome-heatmap]]、[[templates/monocle2-ddrtree-pseudotime-ridges]]、[[templates/gseavis-multigrid-running-es]]、[[templates/cellchat-zero-collision-circle]]、[[templates/cellchat-dual-cohort-highlight-bubble]]、[[templates/spatial-black-canvas-hotspot]]、[[templates/beeswarm-median-iqr-brackets]]、[[templates/grouped-spearman-lm-scatter]]、[[templates/km-paired-topbox-survminer]]、[[templates/aligned-table-arrow-forest]]、[[templates/concentric-funnel-ml-upset]]、[[templates/ml-multimodel-roc-panel]]、[[templates/ml-single-roc-bootstrap-ci]]、[[templates/ml-multimodel-pr-curve]]、[[templates/rmda-dual-axis-dca]]、[[templates/ml-threshold-tradeoff-facets]]、[[templates/ml-decile-calibration-curve]]、[[templates/ml-prob-threshold-boxplot]]、[[templates/ml-thick-gap-confusion-card]]、[[templates/libra-deltapct-volcano]]、[[templates/discrete-1dkde-quantile-band]]、[[templates/deg-rank-waterfall-ribbon]]。

## 使用记录

<!-- user:start -->
<!-- user:end -->
