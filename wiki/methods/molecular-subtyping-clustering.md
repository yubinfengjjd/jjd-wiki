---
type: method
id: molecular-subtyping-clustering
title: 表达谱无监督聚类、分子分型与降维排序
status: ready
tags:
- transcriptomics
- multi-omics
data_domains:
- bulk-transcriptomics
- multi-omics
inputs: []
outputs:
- subgroup-effect-table
- pathway-score-table
render_bridges: []
source:
  kind: written
license: none
cite:
- 'Wilkerson MD, Hayes DN. ConsensusClusterPlus: a class discovery tool with confidence
  assessments and item tracking. Bioinformatics, 2010.'
- Anderson MJ. A new method for non-parametric multivariate analysis of variance (PERMANOVA/Adonis).
  Austral Ecology, 2001.
- 'Thevenot EA, Roux A, Xu Y, Ezan E, Junot C. Analysis of the human adult urinary
  metabolome variations with age, body mass index and gender by implementing a comprehensive
  workflow for univariate and OPLS statistical analyses. Journal of Proteome Research,
  2015;14:3322-3335. DOI: 10.1021/acs.jproteome.5b00354.'
favorite: false
method_kind: analysis
purposes:
- 降维与聚类
summary: 面向 Bulk 转录组、单细胞与多组学矩阵执行无监督分层聚类、共识聚类（ConsensusClusterPlus / MOVICS 等分子分型）、多供体
  GeneNMF 瘤内共识元程序分解（含 SVD 矩阵秩预检与 UCell 活性评分）、PCA/PCoA/描述性距离分解，以及严格区别于无监督分型的二分类 ropls
  OPLS-DA 监督排序与 VIP 导出。
data_contract:
  input: 标准化且经批次核查的样本×特征矩阵或单细胞非负对数表达矩阵（含 donor/patient_id 元信息）。
  output: subgroup-effect-table（样本/细胞分子亚型或元程序归属与预检矩阵秩）与 pathway-score-table（含元程序 UCell/PC1/签名得分）。
implementations:
- id: genenmf-intratumoral-mp
  title: 多供体 GeneNMF 瘤内共识元程序分解与 UCell 活性评分
  impl_tier: default
  language: R
  modality: scRNA-seq
  source_paper: pmc13788201
  entrypoint: code/genenmf_intratumoral_mp.R:run_genenmf_intratumoral_mp
  dependencies:
  - Seurat
  - SeuratObject
  - GeneNMF
  - Matrix
  - UCell
  verification: verification/genenmf-intratumoral-mp.json
- id: consensus-cluster-pcoa-permanova
  title: 原生 ConsensusClusterPlus 共识聚类、PAC 稳定性、PCoA 排序与描述性距离 R²（仅描述性，不含推断 PERMANOVA）
  impl_tier: variant
  language: R
  modality: Bulk RNA-seq / scRNA-seq
  source_paper: 2026-asthma-lactylation-scrna
  entrypoint: code/consensus_cluster_pcoa_permanova.R:run_consensus_cluster_pcoa_permanova
  dependencies:
  - ConsensusClusterPlus
  - vegan
  - stats
  verification: verification/consensus-cluster-pcoa-permanova.json
- id: ropls-oplsda-ordination
  title: ropls 二分类 OPLS-DA 监督排序、Score/VIP 与载荷导出
  impl_tier: variant
  language: R
  modality: Bulk metabolomics / multi-omics
  entrypoint: code/ropls_oplsda_ordination.R:run_ropls_oplsda_ordination
  dependencies:
  - ropls
  - stats
  - utils
  verification: verification/ropls-oplsda-ordination.json
keywords:
- ConsensusClusterPlus
- molecular subtyping
- PCA
- PCoA
- Adonis
- PERMANOVA
- OPLS-DA
- ropls
- heatmap
- 分子分型
- 共识聚类
figure_relations:
- figure: templates/consensus-cluster-matrix-heatmap
  compatibility: adaptable
  reason: 可将本方法对应的上游结果整理为模板所需预计算表。
  prerequisites:
  - 完整对称共识矩阵，共识指数位于 [0,1]。
  adaptation: 将共识矩阵按已定实体顺序展开，保留双轴分组。
  evidence:
  - interfaces/render-correlation-heatmap.md
  - templates/consensus-cluster-matrix-heatmap/spec.json
  verification:
    state: not_run
    scope: 核对模板输入语义；原课题分析到出图的联调未执行。
    evidence: []
- figure: templates/consensus-cdf-curve
  compatibility: adaptable
  reason: 可将本方法对应的上游结果整理为模板所需预计算表。
  prerequisites:
  - 各 K 使用同一共识度量与取点网格。
  adaptation: 导出各候选 K 的上游经验 CDF 网格。
  evidence:
  - interfaces/consensus-cdf-table.md
  - templates/consensus-cdf-curve/spec.json
  verification:
    state: not_run
    scope: 核对模板输入语义；原课题分析到出图的联调未执行。
    evidence: []
- figure: templates/pcoa-ellipse-marginal-box
  compatibility: adaptable
  reason: 可将本方法对应的上游结果整理为模板所需预计算表。
  prerequisites:
  - 按实际分析单位供表；聚类自分组仅描述分布，独立、有效的上游检验才可附摘要。
  adaptation: 导出二维坐标、分组和适用的排序轴说明。
  evidence:
  - interfaces/ordination-scatter-table.md
  - templates/pcoa-ellipse-marginal-box/spec.json
  verification:
    state: not_run
    scope: 核对模板输入语义；原课题分析到出图的联调未执行。
    evidence: []
next_steps:
- direction: 方向 1：检验分子亚型之间的临床生存预后差异
  when: 基于共识聚类确定稳健分子亚型后，比较不同亚型的生存曲线与预后风险比时
  analysis_templates:
  - methods/survival-prognosis-analysis
  intermediate_interface: survival-time-event-group
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
- direction: 方向 2：对比不同分子亚型间的肿瘤微环境与免疫浸润特征
  when: 刻画各分子亚型在免疫细胞丰度、免疫检查点与免疫分型上的异质性时
  analysis_templates:
  - methods/immune-infiltration-tme
  intermediate_interface: pathway-score-table
  viz_templates: []
- direction: 方向 3：识别各分子亚型的特异性标记基因与差异通路
  when: 通过一对多差异分析与功能富集解释各分型的分子生物学特征时
  analysis_templates:
  - methods/differential-expression
  - methods/gene-set-enrichment
  intermediate_interface: deg-result-table
  viz_templates:
  - templates/libra-deltapct-volcano
---
# 表达谱无监督聚类、分子分型与降维排序

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Wilkerson MD, Hayes DN. ConsensusClusterPlus: a class discovery tool with confidence assessments and item tracking. Bioinformatics, 2010.；Anderson MJ. A new method for non-parametric multivariate analysis of variance (PERMANOVA/Adonis). Austral Ecology, 2001.；Thevenot EA, Roux A, Xu Y, Ezan E, Junot C. Analysis of the human adult urinary metabolome variations with age, body mass index and gender by implementing a comprehensive workflow for univariate and OPLS statistical analyses. Journal of Proteome Research, 2015;14:3322-3335. DOI: 10.1021/acs.jproteome.5b00354.
- 标签：transcriptomics、multi-omics
- 分析用途：降维与聚类
- 输入接口：未声明
- 输出接口：[[interfaces/subgroup-effect-table|亚组效应量汇总表]] · [[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/aligned-table-arrow-forest|表图锁行截断箭头森林图]]（ready） · [[templates/irgsea-bidirectional-rra-bubble|双向多亚群通路富集气泡图（含左聚类树与未检叉号标记）]]（ready） · [[templates/outlier-free-classic-grouped-boxplot|无外框去离群点经典轴多特征分组箱线图（纯画布）]]（ready） · [[templates/scdist-perturbation-ci-forest|单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）]]（ready） · [[templates/stacked-zero-gap-multi-method-violin|零间距多算法纵向堆叠纯色小提琴图（VlnPlot堆叠风格）]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/molecular-subtyping-clustering/code/consensus_cluster_pcoa_permanova.R](/files/wiki/methods/molecular-subtyping-clustering/code/consensus_cluster_pcoa_permanova.R) · [methods/molecular-subtyping-clustering/code/genenmf_intratumoral_mp.R](/files/wiki/methods/molecular-subtyping-clustering/code/genenmf_intratumoral_mp.R) · [methods/molecular-subtyping-clustering/code/ropls_oplsda_ordination.R](/files/wiki/methods/molecular-subtyping-clustering/code/ropls_oplsda_ordination.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：检验分子亚型之间的临床生存预后差异**（触发条件：基于共识聚类确定稳健分子亚型后，比较不同亚型的生存曲线与预后风险比时；中间表：survival-time-event-group；分析模版：methods/survival-prognosis-analysis；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）
  - **方向 2：对比不同分子亚型间的肿瘤微环境与免疫浸润特征**（触发条件：刻画各分子亚型在免疫细胞丰度、免疫检查点与免疫分型上的异质性时；中间表：pathway-score-table；分析模版：methods/immune-infiltration-tme；可视化模版：无）
  - **方向 3：识别各分子亚型的特异性标记基因与差异通路**（触发条件：通过一对多差异分析与功能富集解释各分型的分子生物学特征时；中间表：deg-result-table；分析模版：methods/differential-expression、methods/gene-set-enrichment；可视化模版：templates/libra-deltapct-volcano）

- 方法配图关系（语义审查）：
  - [[templates/consensus-cluster-matrix-heatmap|共识聚类矩阵分块热图]]（draft）：需要适配（adaptable）；调用验证：not_run；范围：核对模板输入语义；原课题分析到出图的联调未执行。
    - 依据：可将本方法对应的上游结果整理为模板所需预计算表。；前提：完整对称共识矩阵，共识指数位于 [0,1]。；适配：将共识矩阵按已定实体顺序展开，保留双轴分组。
    - 关系证据：interfaces/render-correlation-heatmap.md；templates/consensus-cluster-matrix-heatmap/spec.json；运行证据：无
  - [[templates/consensus-cdf-curve|共识聚类经验CDF曲线图]]（draft）：需要适配（adaptable）；调用验证：not_run；范围：核对模板输入语义；原课题分析到出图的联调未执行。
    - 依据：可将本方法对应的上游结果整理为模板所需预计算表。；前提：各 K 使用同一共识度量与取点网格。；适配：导出各候选 K 的上游经验 CDF 网格。
    - 关系证据：interfaces/consensus-cdf-table.md；templates/consensus-cdf-curve/spec.json；运行证据：无
  - [[templates/pcoa-ellipse-marginal-box|降维排序分布椭圆与边际箱线图]]（draft）：需要适配（adaptable）；调用验证：not_run；范围：核对模板输入语义；原课题分析到出图的联调未执行。
    - 依据：可将本方法对应的上游结果整理为模板所需预计算表。；前提：按实际分析单位供表；聚类自分组仅描述分布，独立、有效的上游检验才可附摘要。；适配：导出二维坐标、分组和适用的排序轴说明。
    - 关系证据：interfaces/ordination-scatter-table.md；templates/pcoa-ellipse-marginal-box/spec.json；运行证据：无
<!-- facts:end -->

## 用途

在无先验分型标签或需要发现新异质性亚群时，利用表达谱或多组学矩阵进行共识聚类（Consensus Clustering）、层次聚类热图与主成分/主坐标（PCA / PCoA / PERMANOVA）分析，量化样本间总体结构与分组解释方差。

## 适用

- 经过同一平台归一化且无显著技术批次混杂的疾病队列（如 TCGA/GEO 肿瘤队列）。
- 从预设生物通路或高变异基因出发进行稳定 $K$ 值分子分型，以及通过 Adonis 评估临床/组学因子的结构解释度。

## 不适用

- **样本仅来自未去批次的多队列直接聚类**：聚类结果往往主要反映测序中心/平台而非生物学亚型。
- **使用测试集内部拟合的聚类质心泄露到模型性能评价**。
- **未检验聚类稳定性（PAC / 轮廓系数）仅凭视觉热图主观定分型**。
- **对同一特征矩阵自生成的聚类标签再用同源距离矩阵运行普通置换 PERMANOVA（双用/选择后循环检验）**：在 R1 的 6×30 独立正态噪声实验（种子 49–55，99 次置换）中 7/7 均产出假阳性 `P = 0.01`；自生成簇仅可报告 PAC、PCoA 排序与描述性距离 $R^2$，严禁输出有效 P 值。本家族 `consensus-cluster-pcoa-permanova` 变体严格限定为纯描述性实现，不提供外部分组推断性 PERMANOVA 入口。

## 输入

对齐样本 ID 的标准化 Bulk/多组学特征矩阵（及用于 PCoA/Adonis 的临床或环境因子表）。

## 怎么做

1. **特征选择与尺度标准化**：在训练集或独立预处理队列内筛选高变/目标通路基因（行 z-score 或相异度矩阵计算）。
2. **稳健分型与排序**：通过 `ConsensusClusterPlus` 重抽样评估不同 $K$（2–6）的 CDF 曲线与 PAC 指标确定最优亚型数；对样本结构运行 PCA/PCoA 与 `vegan::adonis2` 置换检验。
3. **跨分型与外部队列验证**：将确定的亚型标签写入 [[interfaces/subgroup-effect-table|亚型分组效应表]]，并在独立验证集上验证特征模式与临床结局可重复性。

## 代码

本目录已封装三套独立可运行的原生 R 分析实现（均已通过 `rwiki verify-method --require-params-used --check-determinism` 校验并附 SHA256 收据，依赖声明见 `runtime.json`；其中 OPLS-DA 是监督排序分支，不与无监督分型混用）：

- `genenmf-intratumoral-mp`（`default`, R, scRNA-seq）：`code/genenmf_intratumoral_mp.R:run_genenmf_intratumoral_mp`，在多供体单细胞非负对数矩阵上执行 SVD 矩阵秩预检、逐供体 NMF 与共识元程序分解及 `UCell` 活性打分。
- `consensus-cluster-pcoa-permanova`（`variant`, R, Bulk RNA-seq / scRNA-seq）：`code/consensus_cluster_pcoa_permanova.R:run_consensus_cluster_pcoa_permanova`，受哮喘乳酸化原创课题（`6.一致性聚类/consensus.R`）启发但**非原单细胞脚本等价回放**（原脚本在 `Mono/Mac` 单细胞 114 代谢通路 ssGSEA 行标准化矩阵取 $K=2$，并在 Bray-Curtis 排序前另做全矩阵 min-max 与 `sd > 0.01` 过滤；本新实现接收通用特征矩阵、显式指定 `max_k`/`k_select`、计算 `2..max_k` PAC、使用未缩放非负矩阵算 Bray 或缩放矩阵算 Euclidean 排序）。核心护栏：① **纯描述性、无推断 PERMANOVA**：自生成簇严格禁止循环置换显著性检验（`p_value = NA`、`f_stat = NA`、`valid_p_value = FALSE`、`inferential_permanova_supported = FALSE`），仅报分型、PAC、PCoA 坐标与描述性距离 $R^2$；② **已撤去可选 `external_groups` / `permanova_perms` 推断入口**：不调用 `vegan::adonis2`、不接受外部分组推断参数且不输出 `external_permanova` 表，`analysis_unit = "cell"` 显式标记 `pseudoreplication_warning = TRUE` 警示单细胞伪重复；③ 拒绝 `km` 配非 `euclidean` 距离静默改写、拒绝 `NA`/空/首尾空白/重名实体名与非整型/非逻辑参数，空 PDF 设备隔离杜绝 `Rplots.pdf` 泄漏。注：头部引用的 Wilkerson & Hayes (2010) 与 Anderson (2001) 仅支持底层共识聚类与距离方差分解方法，不背书具体课题结果；原创封装许可与依赖包许可（`ConsensusClusterPlus` GPL-2、`vegan` GPL-2）及公开 `GSE63142` 工程切片来源在 `runtime.json` 分别登记。
- `ropls-oplsda-ordination`（`variant`, R, Bulk metabolomics / multi-omics）：`code/ropls_oplsda_ordination.R:run_ropls_oplsda_ordination`，对二分类、完整且零方差已拒绝的样本×特征矩阵执行 ropls OPLS-DA，导出 predictive/orthogonal score、VIP、loading、系数与模型诊断。已通过 `verify-method` 在公开 `ropls::sacurine` 183×109 代谢组矩阵上校验确定性及重复样本键、NA、零方差、多分类和非法交叉验证折数护栏。OPLS-DA 是使用已知标签的监督排序/判别方法，不是无监督分子分型证据；验证只覆盖 `permI=0` 的描述性/预测性接口，不宣称置换显著性或独立外部队列性能。

## 输出

本家族各实现的实际返回表与标准接口适配边界如下（不假称所有分支直接输出完整标准接口）：

- `genenmf-intratumoral-mp`：返回 `preflight_ranks`、`metaprogram_genes`、`ucell_scores` 与 `params_used`；导出逐细胞元程序得分时需按 [[interfaces/pathway-score-table]] 补齐 `group`/`pathway` 列映射。
- `consensus-cluster-pcoa-permanova`：返回 `assignments`（`entity_id, subtype, consensus_cluster, pcoa_dim1, pcoa_dim2`）、`pac_summary`、`pcoa_variance`、`descriptive_separation`（含 `descriptive_r2` 与强制 `p_value = NA`）、`consensus_matrix` 与 `params_used`（无 `external_permanova` 表）；**不直接产出** [[interfaces/subgroup-effect-table]] 或 [[interfaces/pathway-score-table]]，需在下游结合随访/效应模型或通路打分表显式适配。
- `ropls-oplsda-ordination`：返回 `scores`（`sample_id,group,T1,OrthoT1`）、`variable_metrics`（VIP、predictive/orthogonal loading、scaled coefficient）、`model_metrics`、`summary_metrics` 与 `params_used`；score/VIP 表可显式适配排序图或差异代谢物候选表，但不构成本页无监督亚型标签。

## 参数

- `maxK`、`reps`、`pItem`、`clusterAlg`：共识聚类的候选簇数、重抽样次数及聚类算法。
- `distance`：降维/热图/PERMANOVA 的距离度量（如 `euclidean`、`pearson`、`bray`）。
- OPLS-DA 分支要求 `orthoI` 为 1 至 10 的整数。零正交成分会切换为 PLS-DA，本分支在拟合前拒绝。
- OPLS-DA 分支必须显式给出 `group_col/sample_id_col/feature_cols/predI/orthoI/scaleC/crossvalI/permI/seed`；本实现默认 `permI=0` 并记录 `permutation_tests_disabled=TRUE`，需要正式置换检验时必须另设明确重跑范围。

## 上一步 / 下一步

- 上一步可来自 [[methods/bulk-expression-preprocessing]]；下一步推荐进入 [[methods/survival-prognosis-analysis]]、[[methods/immune-infiltration-tme]] 或 [[methods/differential-expression]]。

## 知识关联检查

已核对 [[interfaces/subgroup-effect-table]] 与 [[interfaces/pathway-score-table]] 输出契约，与下游 [[methods/survival-prognosis-analysis]]、[[methods/immune-infiltration-tme]] 和 [[methods/differential-expression]] 衔接清晰。

## 使用记录

<!-- user:start -->
<!-- user:end -->
