---
type: method
id: immune-infiltration-tme
title: 肿瘤微环境与免疫浸润评估
status: ready
tags:
- transcriptomics
- multi-omics
data_domains:
- bulk-transcriptomics
- multi-omics
inputs:
- bulk-de-table
outputs:
- pathway-score-table
render_bridges: []
source:
  kind: written
license: none
cite:
- Newman AM, et al. Robust enumeration of cell subsets from tissue expression profiles
  (CIBERSORT). Nature Methods, 2015.
- Yoshihara K, et al. Inferring tumour purity and stromal and immune cell admixture
  from expression data (ESTIMATE). Nature Communications, 2013.
- Becht E, et al. Estimating the population abundance of tissue-infiltrating immune
  and stromal cell populations using gene expression (MCP-counter). Genome Biology,
  2016.
favorite: false
method_kind: analysis
purposes:
- 细胞通讯与微环境
summary: 基于 Bulk 转录组表达谱结合单细胞参考图谱（BayesPrism 贝叶斯 in silico 反卷积）及 CIBERSORT/ssGSEA/ESTIMATE
  等策略定量肿瘤微环境细胞浸润丰度，并关联分子分型与临床预后；已内置原生 R BayesPrism 可执行实现并在真实 TCGA-PAAD 队列验证。
data_contract:
  input: 经过统一归一化的 Bulk 表达矩阵（TPM/FPKM 或对数芯片信号）及可选差异对比表 bulk-de-table，配对免疫细胞特征矩阵或基因集。
  output: 样本×免疫细胞/微环境评分表 pathway-score-table（含各算法丰度/富集得分、分组标签及校正 P 值）。
keywords:
- CIBERSORT
- ESTIMATE
- ssGSEA
- MCPcounter
- xCell
- tumor microenvironment
- immune infiltration
- 免疫浸润
- 肿瘤微环境
- BayesPrism
- in silico
- 贝叶斯反卷积
- 细胞反卷积
- Bulk反卷积
- 微环境反卷积
figure_relations: []
next_steps:
- direction: 方向 1：免疫浸润亚型与临床生存预后关联
  when: 按免疫浸润模式或 ESTIMATE 评分划分微环境亚型后，检验其总生存或无进展生存差异时
  analysis_templates:
  - methods/survival-prognosis-analysis
  intermediate_interface: survival-time-event-group
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
  - templates/outlier-free-classic-grouped-boxplot
- direction: 方向 2：高/低免疫浸润组间差异表达与功能富集
  when: 对比高浸润（热肿瘤）与低浸润（冷肿瘤）亚群的差异基因、免疫检查点与富集通路时
  analysis_templates:
  - methods/differential-expression
  - methods/gene-set-enrichment
  intermediate_interface: deg-result-table
  viz_templates:
  - templates/libra-deltapct-volcano
- direction: 方向 3：回溯单细胞水平解析细胞间通讯与组成重塑
  when: 在单细胞转录组数据中进一步定位 Bulk 推断出的关键免疫细胞亚群及其配受体通讯轴时
  analysis_templates:
  - methods/cell-cell-communication
  - methods/cell-proportion-composition
  intermediate_interface: cellchat-lr-table
  viz_templates:
  - templates/cellchat-circos-multi
implementations:
- id: bayesprism-bulk-deconv
  title: 原生 BayesPrism 单细胞参考贝叶斯 Bulk 反卷积
  impl_tier: default
  language: R
  modality: Bulk RNA-seq + scRNA ref
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/bayesprism_bulk_deconv.R:run_bayesprism_deconv
  dependencies:
  - BayesPrism
  - stats
  verification: verification/bayesprism-bulk-deconv.json
- id: bayesprism-anticircular-group-test
  title: BayesPrism 反循环剔除目标基因中位分组 Wilcoxon/BH 敏感性检验
  impl_tier: variant
  language: R
  modality: Bulk RNA-seq + scRNA ref
  source_paper: 2026-cai-brca-stromal
  entrypoint: code/bayesprism_anticircular_group_test.R:run_bayesprism_anticircular_group_test
  dependencies:
  - BayesPrism
  - stats
  verification: verification/bayesprism-anticircular-group-test.json
---
# 肿瘤微环境与免疫浸润评估

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Newman AM, et al. Robust enumeration of cell subsets from tissue expression profiles (CIBERSORT). Nature Methods, 2015.；Yoshihara K, et al. Inferring tumour purity and stromal and immune cell admixture from expression data (ESTIMATE). Nature Communications, 2013.；Becht E, et al. Estimating the population abundance of tissue-infiltrating immune and stromal cell populations using gene expression (MCP-counter). Genome Biology, 2016.
- 标签：transcriptomics、multi-omics
- 分析用途：细胞通讯与微环境
- 输入接口：[[interfaces/bulk-de-table|bulk 差异表达结果表]]
- 输出接口：[[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/irgsea-bidirectional-rra-bubble|双向多亚群通路富集气泡图（含左聚类树与未检叉号标记）]]（ready） · [[templates/outlier-free-classic-grouped-boxplot|无外框去离群点经典轴多特征分组箱线图（纯画布）]]（ready） · [[templates/stacked-zero-gap-multi-method-violin|零间距多算法纵向堆叠纯色小提琴图（VlnPlot堆叠风格）]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/immune-infiltration-tme/code/bayesprism_anticircular_group_test.R](/files/wiki/methods/immune-infiltration-tme/code/bayesprism_anticircular_group_test.R) · [methods/immune-infiltration-tme/code/bayesprism_bulk_deconv.R](/files/wiki/methods/immune-infiltration-tme/code/bayesprism_bulk_deconv.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：免疫浸润亚型与临床生存预后关联**（触发条件：按免疫浸润模式或 ESTIMATE 评分划分微环境亚型后，检验其总生存或无进展生存差异时；中间表：survival-time-event-group；分析模版：methods/survival-prognosis-analysis；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest、templates/outlier-free-classic-grouped-boxplot）
  - **方向 2：高/低免疫浸润组间差异表达与功能富集**（触发条件：对比高浸润（热肿瘤）与低浸润（冷肿瘤）亚群的差异基因、免疫检查点与富集通路时；中间表：deg-result-table；分析模版：methods/differential-expression、methods/gene-set-enrichment；可视化模版：templates/libra-deltapct-volcano）
  - **方向 3：回溯单细胞水平解析细胞间通讯与组成重塑**（触发条件：在单细胞转录组数据中进一步定位 Bulk 推断出的关键免疫细胞亚群及其配受体通讯轴时；中间表：cellchat-lr-table；分析模版：methods/cell-cell-communication、methods/cell-proportion-composition；可视化模版：templates/cellchat-circos-multi）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

利用 Bulk RNA-seq 或芯片表达谱推断样本中免疫细胞与基质细胞的浸润丰度、肿瘤纯度及免疫调节特征，用于比较不同分子亚型、风险分组或基因组变异状态下的肿瘤微环境（TME）格局。

## 适用

- 具备明确组织来源、相同平台或已去批次的 Bulk 基因表达矩阵（推荐使用 TPM/线性尺度供 CIBERSORT 回归类算法，或样本内排秩供 ssGSEA 类算法）。
- 基因标识（Symbol）覆盖目标特征矩阵（如 LM22、28 种免疫细胞基因集、MCP-counter 基因）的绝大多数基因。
- 需结合多算法交叉验证（如 CIBERSORT + ssGSEA + MCP-counter + ESTIMATE），而非依赖单一算法的单次打分。

## 不适用

- **混用不兼容的尺度前提**：把 log2 变换后的数据或极少基因子集直接喂给假定非负线性混合的 CIBERSORT；或直接跨算法数值混排在同一颜色标尺下比较绝对值。
- **跨样本绝对比例误读**：ssGSEA、MCP-counter 等输出的是相对富集/丰度得分（不可跨不同细胞类型横向比较谁占比更高），只有 CIBERSORT 相对模式输出总和为 1 的比例估计。
- **把去卷积推断等同于流式/单细胞实测计数**。

## 输入

关联 [[interfaces/bulk-de-table|bulk 差异表达结果表]]（或上游标准化的样本×基因表达矩阵）与明确的临床/分子分组表及免疫细胞参考特征库。

## 怎么做

1. **按算法前提准备表达矩阵**：CIBERSORT 使用线性非负 TPM/FPKM（无负数与 NA）；ssGSEA/GSVA/MCP-counter 可用对数表达矩阵；合并多队列前先做 ComBat 等批次核查。
2. **多算法并行推断**：分别计算 CIBERSORT（含置换 P 值过滤）、ESTIMATE（ImmuneScore/StromalScore/TumorPurity）、ssGSEA 及 MCP-counter 得分。
3. **关联分析与统计检验**：检验目标基因/风险评分与免疫细胞得分的 Spearman 相关性，或比较分组间的免疫细胞丰度差异（Wilcoxon/Kruskal-Wallis + FDR 校正）。
4. **整理输出**：将标准化后的微环境得分表输出为 `pathway-score-table`。

## 代码

本锚点页现已封装两支独立可运行分析实现（参见 frontmatter `implementations`）：`bayesprism-bulk-deconv`（`default`，纯贝叶斯 Gibbs 去卷积主分支）与 `bayesprism-anticircular-group-test`（`variant`，独立反循环偏倚分组敏感性检验分支）。更多背景源码配方亦可参考：

## 输出

[[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]：记录每个样本或分组在免疫细胞签名与微环境模块上的多算法得分及校正 P 值。

## 知识关联检查

2026-11-19 更新：已接入 Bulk 共现相关矩阵 （default）、检查点分组箱线图  与双轴配受体气泡图 （均为 adaptable，模板不重算检验）；多算法注释热图仍可参考历史归档模板  与 。

## 使用记录

<!-- user:start -->
<!-- user:end -->


## 乳腺癌基质复刻方法与复用边界

BayesPrism 的旧参数 `bulk_log2_mat, sc_counts_mat, cell_types, chain_length, burn_in, n_cores` 保持兼容。已重建整数计数显式传 `input_scale="raw_counts"`。下游目标落入反卷积特征时，调用拆分后的独立变体 `bayesprism_anticircular_group_test.R` 中 `run_bayesprism_anticircular_group_test`（单文件 `source()` 即可自动定位同目录 `bayesprism_bulk_deconv.R`），保留返回的逐样本分组、Wilcoxon/BH 汇总与 `params_used`；通过 `expr_scale` 显式选择 `"log2_cpm1"`（默认）或 `"log2_count1"`（乳腺癌复刻冻结口径）。
