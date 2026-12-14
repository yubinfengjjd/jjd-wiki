---
type: method
id: differential-expression
title: 差异表达分析
status: ready
tags:
- 单细胞分析
- 转录组
inputs:
- scrna-annotated-cells
outputs:
- deg-result-table
- pathway-diff-table
source:
  kind: repo
  url: https://github.com/zhanghao-njmu/scp
  commit: b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0
license: GPL-3
cite:
- 'SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)'
favorite: false
method_kind: analysis
purposes:
- 差异与功能分析
summary: 在明确对比组之间检验单细胞与 Bulk 表达差异：覆盖单细胞 Wilcoxon 秩和检验（Seurat/SCP）、Bulk 原始计数负二项模型（DESeq2）与经验贝叶斯线性模型（原生
  R limma::eBayes）（3 套已验证 R 实现）。
data_contract:
  input: 已标准化/注释的 Seurat 对象 + 分组列；比较组与参照组显式给出，组内细胞数足够。
  output: SCP tools 中的 gene×contrast 表：gene、group1、group2、avg_log2FC、p_val、p_val_adj、pct.1、pct.2。
implementations:
- id: deseq2-mrseq-de
  title: Bulk / PickSeq mrSEQ 原始计数 DESeq2 负二项差异表达检验
  impl_tier: variant
  language: R
  modality: Bulk / mrSEQ
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/deseq2_mrseq_de.R:run_deseq2_mrseq_de
  dependencies:
  - DESeq2
  - stats
  - utils
  verification: verification/deseq2-mrseq-de.json
- id: limma-bulk-de
  title: 原生 limma 经验贝叶斯 Bulk 差异表达分析
  impl_tier: default
  language: R
  modality: Bulk RNA-seq / Microarray
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/limma_bulk_de.R:run_limma_bulk_de
  dependencies:
  - limma
  - stats
  verification: verification/limma-bulk-de.json
- id: scdist-perturbation-distance
  title: 原生 scDist 跨条件细胞亚群转录扰动距离与驱动基因归因
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: pmc13788201
  entrypoint: code/scdist_perturbation_distance.R:run_scdist_perturbation_distance
  dependencies:
  - scDist
  - stats
  verification: verification/scdist-perturbation-distance.json
- id: libra-singlecell-donor-boundary
  title: 原生 Libra 单细胞 Wilcoxon 差异表达（含方向自检与供体共线硬边界降级）
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: pmc13788201
  entrypoint: code/libra_singlecell_donor_boundary.R:run_libra_singlecell_donor_boundary
  dependencies:
  - Libra
  - Seurat
  - SeuratObject
  - Matrix
  - stats
  verification: verification/libra-singlecell-donor-boundary.json
- id: limma-one-vs-rest-pathway
  title: 通路得分单群对其余群 limma 对比
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-cai-brca-stromal
  entrypoint: code/limma_one_vs_rest_pathway.R:run_limma_one_vs_rest_pathway
  dependencies:
  - limma
  - stats
  verification: verification/limma-one-vs-rest-pathway.json
keywords:
- DE
- FindMarkers
- Wilcoxon
- avg_log2FC
- p_val_adj
- 差异基因
- SCP
- limma
- DESeq2
- eBayes
- Bulk差异分析
- 差异表达
figure_relations: []
next_steps:
- direction: 方向 1：功能富集分析（ORA / GSEA 通路定位）
  when: 已获得显著上/下调差异基因或完整 log2FC 排序列表，需要解析富集通路时
  analysis_templates:
  - methods/gene-set-enrichment
  intermediate_interface: pathway-score-table
  viz_templates:
  - templates/seurat-faceted-multibox-dotplot
  - templates/roe-centered-colorbar-heatmap
- direction: 方向 2：火山图、气泡图与分组表达热图渲染
  when: 需要直接展示差异检验显著性、效应量及目标基因在各亚群的表达分布时
  analysis_templates:
  - templates/libra-deltapct-volcano
  intermediate_interface: deg-result-table
  viz_templates:
  - templates/libra-deltapct-volcano
  - templates/seurat-faceted-multibox-dotplot
- direction: 方向 3：多集合交集筛选与生存/机器学习预后建模
  when: 将 DEG 与 WGCNA 模块或单细胞靶基因取交集，进入生存分析或 LASSO/SVM/RF 特征筛选时
  analysis_templates:
  - methods/set-intersection-and-group-stats
  - methods/survival-prognosis-analysis
  - methods/binary-ml-benchmark
  intermediate_interface: candidate-biomarker-list
  viz_templates:
  - templates/irgsea-activated-upset
  - templates/km-paired-topbox-survminer
- direction: 方向 4：差异基因关联免疫微环境浸润或细胞通讯信号轴
  when: 进一步评估核心差异基因与 Bulk 免疫细胞浸润或单细胞配受体互作网络的关联时
  analysis_templates:
  - methods/immune-infiltration-tme
  - methods/cell-cell-communication
  intermediate_interface: pathway-score-table
  viz_templates:
  - templates/cellchat-circos-multi
data_domains:
- single-cell
- bulk-transcriptomics
render_bridges:
- interface: render-de-results
  from_output: deg-result-table
  extractor_note: 筛选单一 group1 对比后的 AllMarkers 表，映射并保留 gene、group1、group2、avg_log2FC、pct_1、pct_2、p_val、p_val_adj
    列供火山图模板读取。
  unit: 基因 × 对比组
- interface: render-group-heatmap
  from_output: deg-result-table
  extractor_note: 针对 DE 选出的显著特征基因，按细胞群计算各分组平均/标准化表达与阳性比例并附上矩阵/分组/基因排序，导出 render-group-heatmap
    长表。
  unit: 基因 × 细胞分组
- interface: render-dotplot-long
  from_output: deg-result-table
  extractor_note: 基于 DE 选出的候选 marker 基因，回表统计各细胞分组的平均表达与阳性比例，导出 render-dotplot-long
    长表（不能用 avg_log2FC 替代 avg_expression）。
  unit: 分组 × 差异基因
---
# 差异表达分析

<!-- facts:start -->
- 来源：https://github.com/zhanghao-njmu/scp（b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0）
- 许可证：GPL-3
- 引用：SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)
- 标签：单细胞分析、转录组
- 分析用途：差异与功能分析
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/deg-result-table|差异表达标准结果表]] · [[interfaces/pathway-diff-table|多亚群通路活性差异统计表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/gseavis-multigrid-running-es|多通路运行富集曲线网格图（GseaVis条码红蓝带）]]（ready） · [[templates/multi-cluster-strip-volcano|多亚群并列条带全基因组火山图]]（ready） · [[templates/pvalue-gradient-bubble-volcano|显著性渐变气泡差异火山图]]（draft） · [[templates/scdist-perturbation-diverging-bar|双向条件扰动基因贡献水平条形图（scDist风格）]]（ready） · [[templates/scmetabolism-multidot-ribbon-lollipop|多亚群代谢通路活性横向灰带多点棒棒糖图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/gene-set-enrichment|基因集富集分析]]（ready）
- 代码模板：[methods/differential-expression/code/deseq2_mrseq_de.R](/files/wiki/methods/differential-expression/code/deseq2_mrseq_de.R) · [methods/differential-expression/code/libra_singlecell_donor_boundary.R](/files/wiki/methods/differential-expression/code/libra_singlecell_donor_boundary.R) · [methods/differential-expression/code/limma_bulk_de.R](/files/wiki/methods/differential-expression/code/limma_bulk_de.R) · [methods/differential-expression/code/limma_one_vs_rest_pathway.R](/files/wiki/methods/differential-expression/code/limma_one_vs_rest_pathway.R) · [methods/differential-expression/code/scdist_perturbation_distance.R](/files/wiki/methods/differential-expression/code/scdist_perturbation_distance.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：功能富集分析（ORA / GSEA 通路定位）**（触发条件：已获得显著上/下调差异基因或完整 log2FC 排序列表，需要解析富集通路时；中间表：pathway-score-table；分析模版：methods/gene-set-enrichment；可视化模版：templates/seurat-faceted-multibox-dotplot、templates/roe-centered-colorbar-heatmap）
  - **方向 2：火山图、气泡图与分组表达热图渲染**（触发条件：需要直接展示差异检验显著性、效应量及目标基因在各亚群的表达分布时；中间表：deg-result-table；分析模版：templates/libra-deltapct-volcano；可视化模版：templates/libra-deltapct-volcano、templates/seurat-faceted-multibox-dotplot）
  - **方向 3：多集合交集筛选与生存/机器学习预后建模**（触发条件：将 DEG 与 WGCNA 模块或单细胞靶基因取交集，进入生存分析或 LASSO/SVM/RF 特征筛选时；中间表：candidate-biomarker-list；分析模版：methods/set-intersection-and-group-stats、methods/survival-prognosis-analysis、methods/binary-ml-benchmark；可视化模版：templates/irgsea-activated-upset、templates/km-paired-topbox-survminer）
  - **方向 4：差异基因关联免疫微环境浸润或细胞通讯信号轴**（触发条件：进一步评估核心差异基因与 Bulk 免疫细胞浸润或单细胞配受体互作网络的关联时；中间表：pathway-score-table；分析模版：methods/immune-infiltration-tme、methods/cell-cell-communication；可视化模版：templates/cellchat-circos-multi）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

在两组细胞之间找出表达差异的基因，输出效应量、p 值、校正后 p 值和两组阳性比例。用于生成候选 marker、检查注释是否合理，或为富集分析提供基因列表。

## 原理与选择

SCP `RunDEtest` 默认调用 Seurat `FindMarkers` 的 Wilcoxon 分支，并按指定方法重新校正 p 值；它支持自定义细胞组、 conserved/disturbed marker 等分支。细胞级检验把每个细胞当独立观测，适合筛选描述性 marker，但不能直接当作样本/患者水平的组间推断；后者需要伪 bulk 或按样本聚合。检验方法、`only.pos`、`fc.threshold`、`min.pct` 都必须显式记录。



## 来源与实现选择

| 策略 / 实现 | 原始来源 | 输入与目标 | 本库状态 |
|---|---|---|---|
| SCP `RunDEtest`：Seurat `FindMarkers` + p 校正 | ；`SCP-local/R/SCP-analysis.R` | 标准化 Seurat、分组列；gene×contrast 表 | 已封装并 verified（Ductal vs Endocrine） |
| conserved/disturbed marker 等分支 | 同上 | 多分组/配对设计 | 未实现、未运行 |
| 青光眼课题 | `source/` 中未发现独立 DE 脚本；旧 SCP 技术页只归档 SCP 实现 | — | 不声称有独立课题实现 |
## 适用

- 已标准化/注释的 Seurat 对象，比较组和参照组明确。
- 组内细胞数足够（SCP 要求每组至少 3 个细胞），且细胞类型/状态相对一致。
- 用于 marker 筛选、注释检查或为 ORA/GSEA 提供排序列表。

## 不适用

- 把细胞级 p 值当作患者/样本级显著性或组间因果证据。
- 分组与批次、供体或处理完全混杂时，DE 结果不可解释为处理效应。
- 只用 p 值排序、不看效应量和阳性比例；或反复改分组直到得到想要的基因。

## 输入

已标准化/注释的 Seurat 对象、`group_by` 列、`group1`/`group2`（不指定 group2 时与其余细胞比较）。每个基因×对比一行结果；细胞身份和分组必须在对象中可追踪。

## 怎么做

1. 先明确对比：哪两组、参照是谁、是否只看正向 marker；把分组和批次写进分析记录。
2. 在课题环境检查数据是否为 log-normalized；按需设置 `test.use`、`only.pos`、`fc.threshold`、`min.pct`。
3. 运行 `RunDEtest`，从 `tools$DEtest_custom$AllMarkers_<test>` 取表；检查 gene、group1/2、avg_log2FC、p_val_adj、pct.1/2。
4. 用效应量和阳性比例筛选，不只用 p 值；对关键结论做 pseudobulk/样本级敏感性分析。
5. 把筛选规则和完整表一起保存；富集分析的输入基因列表要能追溯到这里。

## 代码

本目录是所选分支的最小调用闭包：复制 `code/`（以及 `runtime.json` 列出的资源）即可在课题环境运行，不再需要完整 `SCP-local`。`bundle` 参数仅为兼容旧调用而接受，函数不会读取；必要/可选依赖、复制清单和独立性证据见 `runtime.json` 与 `verification/*-portability.json`。

入口 `methods/differential-expression/code/analysis.R:run_differential_expression(srt, bundle = NULL, parameters)`，封装 SCP `RunDEtest`，统计逻辑未改。2026-10-23 在 `pancreas_sub` 全数据、`Ductal` vs `Endocrine`、wilcox 上实际调用；`AllMarkers_wilcox` 表与保留的完整 bundle 参考一致（异目录复制、新进程、`BiocParallel::SerialParam`）。scope 仅软件调用，不代表这些基因在真实研究中显著或可重复。

输出对象是 Seurat；DE 表在 `result$result@tools$DEtest_custom$AllMarkers_wilcox`，不是直接 CSV。页面不把对象存在当成科学结论。

## 输出

`AllMarkers_<test>` 为 data.frame，一行一个 gene×对比，含 `gene`、`group1`、`group2`、`avg_log2FC`、`p_val`、`p_val_adj`、`pct.1`、`pct.2` 等列。可另导出为 CSV；出图模板读取的是整理后的 `render-dotplot-long` 或 `render-de-results`，不是这个原始对象。

## 知识关联检查

2026-10-23 检查了气泡点图和火山图模板。DE marker 可整理为 group×feature 的平均表达/阳性比例，或 gene×effect/p 值的火山图输入；两者均为 adaptable，模板不重算 DE。没有 direct：模板不读 Seurat tools 槽。细胞级 p 值不能直接标注为样本级显著性，图注需说明检验层级。


### scop 候选来源（未运行）

另有 ：`RunDEtest`、`FindMarkers`、`FindAllMarkers`。scop 的 Seurat 和 SummarizedExperiment 方法、细胞级检验和样本级伪批量检验要分开；sample_col/condition_col/design/contrast 不能靠猜测补齐。 本机尚未执行，不继承本页 SCP/其他实现的验证；未修改本页实现或统计逻辑。

## 使用记录

2026-10-23：在隔离 R 环境用 `pancreas_sub` 实际运行并与上游表比较；未做真实课题的 pseudobulk 或样本级推断。

## 本机组学课题来源增量（2026-11-02）

limma 与 Seurat FindMarkers/FindAllMarkers 的新增来源；保留样本/细胞单位与对比模型。 来源清单见 [[methods/uc-ptm-source-catalog]]、[[methods/asthma-lactylation-source-catalog]]；具体实现与原始路径对照见 [[methods/local-omics-analysis-guide]]，图形调用见 [[methods/local-omics-visualization-guide]]。本段只补知识与来源，不更改现有实现、运行/独立性收据、状态或作者确认。

<!-- user:start -->
<!-- user:end -->


## 乳腺癌基质复刻方法与复用边界

limma 输入已经计算的通路得分，逐群对其余群估计均值得分差。`logFC/P.Value/adj.P.Val` 映射 `score_diff/p_value/p_adjust`，`contrast` 记录该群对其余群。细胞级比较描述群间得分；供体层推断需要供体级设计。
