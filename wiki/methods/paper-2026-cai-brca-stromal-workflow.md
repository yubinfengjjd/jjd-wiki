---
type: method
id: paper-2026-cai-brca-stromal-workflow
title: 乳腺癌单细胞与空转基质图谱复刻流程
status: draft
method_kind: workflow
tags:
- single-cell
- transcriptomics
- multi-omics
- survival-analysis
data_domains:
- single-cell
- spatial-omics
- bulk-transcriptomics
- clinical-prognosis
inputs: []
outputs: []
source:
  kind: written
license: LicenseRef-Literature-Workflow
cite:
- 'Integration of single-cell and spatial transcriptomics reveals stromal cell features
  in breast cancer (npj Precision Oncology, 2026) DOI: 10.1038/s41698-026-01718-1'
favorite: false
summary: 文献《Integration of single-cell and spatial t》纯生信方法拆解与复刻组合流程（已剔除湿实验，含正文-附加材料映射与双份代码存档）。
keywords:
- GSE210616
- Zenodo 19562098
- Zenodo 19562239
- scrna
- spatial-transcriptomics
- breast-cancer
- stromal-tme
- cellchat
- bayesprism
- rctd
- cox
- 文献复刻
- TCGA-BRCA
- GSE167036
- GSE139495
- GSE148673
data_contract:
  input: >-
    本地复算输入为TCGA-BRCA（01A 计数与随访）、GSE176078（全微环境单细胞参考）、GSE210616（43 张公开 Visium 切片）、Zenodo 19562098（3 份基质谱系单细胞 .qs）和 Zenodo 19562239（8 份自测 Visium .qs）。原文补表仅按计划指定口径使用。
  output: 复用方法分支（cell-cell-communication, cell-proportion-composition, survival-prognosis-analysis,
    trajectory-inference, batch-integration, gene-set-enrichment, dynamic-feature-analysis,
    immune-infiltration-tme, spatial-transcriptomics-microenvironment, gene-set-scoring,
    differential-expression）、本地 `src/` 与 Wiki `methods/paper-2026-cai-brca-stromal-workflow/code/`
    源码及复刻可视化模板。
derived_methods:
- cell-cell-communication
- cell-proportion-composition
- survival-prognosis-analysis
- trajectory-inference
- batch-integration
- gene-set-enrichment
- dynamic-feature-analysis
- immune-infiltration-tme
- spatial-transcriptomics-microenvironment
- gene-set-scoring
- differential-expression
derived_templates:
- sctour-velocity-stream-scatter
- monocle3-umap-pseudotime
- multichannel-score-blend-embedding
- gam-pseudotime-gene-curves
- classic-grouped-boxplot-outliers-bh
- dual-strip-lr-arrow-dotplot
- cellphonedb-marginal-bar-heatmap
- scmetabolism-multidot-ribbon-lollipop
- batch-umap-ratio-patient-prop-panel
- kegg-ora-faceted-burgundy-bars
- kegg-ora-multicluster-dotmatrix
- stacked-cox-phhatch-roe-heatmap
- column-split-zscore-pathway-heatmap
- diffusionmap-loess-bifurcation-trajectory
- cellchat-single-prgn-bottomleft-bubble
- corrplot-hclust-box-leader-matrix
- visium-multislice-uniform-square-grid
- visium-multichannel-coexpr-slimbar-grid
- visium-he-aspectfit-spatial-panel
- seurat-classic-openaxis-dotplot
- cellchat-dense-fanspread-circle
---
# 乳腺癌单细胞与空转基质图谱复刻流程

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：LicenseRef-Literature-Workflow
- 引用：Integration of single-cell and spatial transcriptomics reveals stromal cell features in breast cancer (npj Precision Oncology, 2026) DOI: 10.1038/s41698-026-01718-1
- 标签：single-cell、transcriptomics、multi-omics、survival-analysis
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/paper-2026-cai-brca-stromal-workflow/code/00_common.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/00_common.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/00_ram_probe.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/00_ram_probe.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/01_wave1_endo_pipeline.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/01_wave1_endo_pipeline.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/02_wave1_pvl_pipeline.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/02_wave1_pvl_pipeline.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/03_wave1_sctour.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/03_wave1_sctour.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/04_wave1_visium_51slices.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/04_wave1_visium_51slices.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/05_wave1_tcga_gse176_prep.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/05_wave1_tcga_gse176_prep.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/06_wave2_caf_pipeline.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/06_wave2_caf_pipeline.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/06b_wave2_caf_sctour.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/06b_wave2_caf_sctour.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/07_wave2_crosstalk_cellchat.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/07_wave2_crosstalk_cellchat.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/07b_wave2_cellphonedb.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/07b_wave2_cellphonedb.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/08_spatial_rctd_51slices.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/08_spatial_rctd_51slices.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/09_bulk_bayesprism_cox.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/09_bulk_bayesprism_cox.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/09b_fig3c_primary_sample_groups.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/09b_fig3c_primary_sample_groups.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/10_t2_pii_paired_destiny.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/10_t2_pii_paired_destiny.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig01.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig01.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig02.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig02.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig03.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig03.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig04.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig04.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig05.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig05.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig06.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_fig06.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig01.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig01.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig02.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig02.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig03.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig03.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig04.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig04.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig05.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig05.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig06.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/compose_sfig06.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/panel_spec.yaml](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/panel_spec.yaml) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/qa_utils.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/qa_utils.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/run_fig.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/run_fig.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/theme_tokens.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/theme_tokens.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/verify_cellchat_size_parity.R](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/verify_cellchat_size_parity.R) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/verify_wave1.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/verify_wave1.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/figures/verify_wave2.py](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/figures/verify_wave2.py) · [methods/paper-2026-cai-brca-stromal-workflow/code/README.md](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/README.md) · [methods/paper-2026-cai-brca-stromal-workflow/code/runtime.json](/files/wiki/methods/paper-2026-cai-brca-stromal-workflow/code/runtime.json) · 独立 Panel 脚本：共 70 个（见前端「论文复刻」面板）
- 面板覆盖清单：12 张图 / 74 条面板条目（实测/补表 0、本地重算 70、代理 0、剔除湿实验 1、剔除示意图 2、剔除显微影像 1），引用 25 套去重模板

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

复刻文献《Integration of single-cell and spatial transcriptomics reveals stromal cell features in breast cancer》的纯生信分析链路与全量可复刻发表级图表；已明确剔除动物/细胞湿实验部分。

## 适用

- 原文开源代码仓库：https://github.com/qingyaolab/breastcancer-Stromal-Cell
- **论文引用的公开队列**：TCGA-BRCA, GSE167036, GSE190811, GSE139495, GSE148673, GSE161529, GSE176078, GSE180286, GSE195861, GSE225600, GSE246613, E-MTAB-10607。
- **本地实际复算输入**：TCGA-BRCA（01A 计数与随访）、GSE176078（全微环境单细胞参考）、GSE210616（43 张公开 Visium 切片）、Zenodo 19562098（3 份基质谱系单细胞 .qs）和 Zenodo 19562239（8 份自测 Visium .qs）。原文补表仅按计划指定口径使用。
- 附加材料：41698_2026_1718_MOESM1_ESM.docx, 41698_2026_1718_MOESM2_ESM.xlsx, 41698_2026_1718_MOESM3_ESM.xlsx, 41698_2026_1718_MOESM4_ESM.xlsx, 41698_2026_1718_MOESM5_ESM.xlsx, 41698_2026_1718_MOESM6_ESM.xlsx, 41698_2026_1718_MOESM7_ESM.xlsx, 41698_2026_1718_MOESM8_ESM.xlsx

## 不适用

- Full-cohort computation executed on 233,518 stromal cells (114,225 CAF / 83,477 EC / 35,816 Mural), 51 Visium slices (88,616 QC-passing spots; 22 confirmed GSE210616 patients for formal patient-clustered inference + 8 unmapped in-house slices descriptive-only), and 1,081 strict 01A TCGA-BRCA patients (complete-case multivariable Cox n=804, events=113, df=7, EPV=16.14); unbiased stratified scRNA subsets (2,500 CAF / 2,400 EC / 2,000 Mural / 2,400 GSE176078 TME) used strictly where bounded by 16 GB RAM with same-cohort internal-control concordance verified. All in-house clinical identifiers anonymized (IH_PT_01..14, recursive total_pii_hits=0).

## 输入

详见各关联分析方法与衍生模板数据契约。

## 怎么做

- **步骤 1 · 质控与标准化预处理**：关键词 `seurat, quality control` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 2 · 多样本整合与批次校正**：关键词 `harmony, batch` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Supplementary Figure 1, Supplementary Figure 2, Supplementary Figure 4, Supplementary Figure 5`
- **步骤 3 · 降维（PCA/UMAP）与细胞聚类**：关键词 `pca, umap, findclusters, clustering` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Fig. 2, Fig. 4, Fig. 5, Fig. 6, Supplementary Figure 1, Supplementary Figure 2, Supplementary Figure 4, Supplementary Figure 5`
- **步骤 4 · 差异表达分析**：关键词 `differential, deg, findallmarkers` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 5 · 功能通路富集与活性评分（GO/KEGG/GSEA/PROGENy/scMetabolism）**：关键词 `enrichment, gsea, progeny, scmetabolism, pathway, kegg` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`Fig2_CAF_program_distribution_progeny.R` ｜ 关联图：`Supplementary Figure 2, Supplementary Figure 4, Supplementary Figure 5`
- **步骤 6 · 共表达网络（WGCNA/hdWGCNA）与互作分析**：关键词 `co-expression` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 7 · 空间转录组反卷积与邻域定位**：关键词 `rctd, visium, deconvolution, spatial` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`ST_RCTD_CAF_multiSample.R` ｜ 关联图：`Supplementary Figure 3, Supplementary Figure 6`
- **步骤 8 · 细胞通讯分析**：关键词 `ligand-receptor` ｜ 附加材料：2 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Supplementary Figure 5, Supplementary Figure 6`
- **步骤 9 · 拟时序/细胞轨迹分析（Monocle2/3/DiffusionMap）**：关键词 `monocle3, diffusion map, trajectory, pseudotime` ｜ 附加材料：正文主导 ｜ 参考脚本：`CAF_PVL_Endo_pseudotime.R` ｜ 关联图：`见图表清单`
- **步骤 10 · 细胞比例与组织偏好分析（Ro/e）**：关键词 `ro/e, proportion, composition` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Supplementary Figure 2, Supplementary Figure 4, Supplementary Figure 5`
- **步骤 11 · 生存分析与预后建模（KM/Cox/Nomogram）**：关键词 `survival` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`

## 代码

- **本地工程工作区**：`<sources_root>/papers/2026-cai-brca-stromal/`（`upstream_repo/` 原始镜像 + `src/` 分步源码）
- **只读上游快照**：`source/breastcancer-stromal-cell/` 固定为论文作者仓库提交 `95118a8c`。保留作者原脚本的机器路径（例如 `Fig1_stromal_annotation_and_subset.R:61`、`ST_RCTD_CAF_multiSample.R:26–28`）供溯源。运行复刻时请使用 `code/`。
- **可执行复刻归档**：全部复刻脚本位于 `code/`，本机绝对路径扫描零命中。上游快照与复刻脚本的归档索引见 `source/source-manifest.json`。
- 关联分析家族：[[methods/cell-cell-communication]]、[[methods/cell-proportion-composition]]、[[methods/survival-prognosis-analysis]]、[[methods/trajectory-inference]]、[[methods/batch-integration]]、[[methods/gene-set-enrichment]]、[[methods/dynamic-feature-analysis]]、[[methods/immune-infiltration-tme]]、[[methods/spatial-transcriptomics-microenvironment]]、[[methods/gene-set-scoring]]、[[methods/differential-expression]]
- 衍生可视化模板：[[templates/sctour-velocity-stream-scatter]]、[[templates/monocle3-umap-pseudotime]]、[[templates/multichannel-score-blend-embedding]]、[[templates/gam-pseudotime-gene-curves]]、[[templates/classic-grouped-boxplot-outliers-bh]]、[[templates/dual-strip-lr-arrow-dotplot]]、[[templates/cellphonedb-marginal-bar-heatmap]]、[[templates/scmetabolism-multidot-ribbon-lollipop]]、[[templates/batch-umap-ratio-patient-prop-panel]]、[[templates/kegg-ora-faceted-burgundy-bars]]、[[templates/kegg-ora-multicluster-dotmatrix]]、[[templates/stacked-cox-phhatch-roe-heatmap]]、[[templates/column-split-zscore-pathway-heatmap]]、[[templates/diffusionmap-loess-bifurcation-trajectory]]、[[templates/cellchat-single-prgn-bottomleft-bubble]]、[[templates/corrplot-hclust-box-leader-matrix]]、[[templates/visium-multislice-uniform-square-grid]]、[[templates/visium-multichannel-coexpr-slimbar-grid]]、[[templates/visium-he-aspectfit-spatial-panel]]、[[templates/seurat-classic-openaxis-dotplot]]、[[templates/cellchat-dense-fanspread-circle]]

## 输出

各阶段分析中间表与复刻图表产物。

## 知识关联检查

查重说明：Zero new method families created; 7 new method branches + 4 calibrated existing-method boundary upgrades placed strictly into existing wiki/methods/ families per Reviewer-QA CURATION_ADJUST audit; 15/15 non-plotting analysis scripts bidirectionally reconciled; 21 new gold templates deduplicated under P0 three-same rule by Viz-Director. workflow 页仅记录跨方法串联流程，不声明 `figure_relations` 主记录；已挂载衍生方法：[[methods/cell-cell-communication]]、[[methods/cell-proportion-composition]]、[[methods/survival-prognosis-analysis]]、[[methods/trajectory-inference]]、[[methods/batch-integration]]、[[methods/gene-set-enrichment]]、[[methods/dynamic-feature-analysis]]、[[methods/immune-infiltration-tme]]、[[methods/spatial-transcriptomics-microenvironment]]、[[methods/gene-set-scoring]]、[[methods/differential-expression]]；衍生模板：[[templates/sctour-velocity-stream-scatter]]、[[templates/monocle3-umap-pseudotime]]、[[templates/multichannel-score-blend-embedding]]、[[templates/gam-pseudotime-gene-curves]]、[[templates/classic-grouped-boxplot-outliers-bh]]、[[templates/dual-strip-lr-arrow-dotplot]]、[[templates/cellphonedb-marginal-bar-heatmap]]、[[templates/scmetabolism-multidot-ribbon-lollipop]]、[[templates/batch-umap-ratio-patient-prop-panel]]、[[templates/kegg-ora-faceted-burgundy-bars]]、[[templates/kegg-ora-multicluster-dotmatrix]]、[[templates/stacked-cox-phhatch-roe-heatmap]]、[[templates/column-split-zscore-pathway-heatmap]]、[[templates/diffusionmap-loess-bifurcation-trajectory]]、[[templates/cellchat-single-prgn-bottomleft-bubble]]、[[templates/corrplot-hclust-box-leader-matrix]]、[[templates/visium-multislice-uniform-square-grid]]、[[templates/visium-multichannel-coexpr-slimbar-grid]]、[[templates/visium-he-aspectfit-spatial-panel]]、[[templates/seurat-classic-openaxis-dotplot]]、[[templates/cellchat-dense-fanspread-circle]]。

## 使用记录

<!-- user:start -->
<!-- user:end -->
