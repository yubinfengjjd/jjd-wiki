---
type: method
id: dynamic-feature-analysis
title: 拟时序动态特征分析
status: ready
tags:
- 单细胞分析
- 转录组
inputs:
- pseudotime-trajectory-table
outputs:
- pseudotime-trajectory-table
source:
  kind: repo
  url: https://github.com/zhanghao-njmu/scp
  commit: b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0
license: GPL-3
cite:
- 'SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)'
- Futschik M, Carlisle B. Noise robust clustering of gene expression time-course data.
  Journal of Bioinformatics and Computational Biology, 2005:965-988.
- 'Kumar L, Futschik M. Mfuzz: a software package for soft clustering of microarray
  data. Bioinformation, 2007:5-7.'
favorite: false
method_kind: analysis
purposes:
- 轨迹与动态分析
summary: 沿 pseudotime 拟合每个特征的平滑趋势，输出变化显著性、解释度和峰/谷时间；另对显式有序时间/条件 profile 提供 Mfuzz 模糊
  c-means 动态聚类与隶属度导出。
data_contract:
  input: Seurat 对象 + pseudotime/lineage 列 + 候选 features；pseudotime 必须来自轨迹推断。Mfuzz
    分支则输入完整、有限、显式排序的 feature×time-course 数值矩阵。
  output: GAM 分支输出每 feature 的平滑趋势、解释度和峰/谷时间；Mfuzz 分支输出标准化表达、簇中心、簇归属与全部隶属度。
implementations:
- id: mgcv-gam-pseudotime-smooth
  title: 原生 mgcv 拟时序动态平滑
  impl_tier: default
  language: R
  modality: scRNA-seq
  source_paper: 2026-cai-brca-stromal
  entrypoint: code/mgcv_gam_pseudotime_smooth.R:run_mgcv_gam_pseudotime_smooth
  dependencies:
  - mgcv
  - stats
  verification: verification/mgcv-gam-pseudotime-smooth.json
- id: mfuzz-soft-clustering
  title: Mfuzz 标准化动态 profile 模糊 c-means 聚类与隶属度导出
  impl_tier: variant
  language: R
  modality: Bulk time-course / multi-omics dynamics
  entrypoint: code/mfuzz_soft_clustering.R:run_mfuzz_soft_clustering
  dependencies:
  - Mfuzz
  - Biobase
  - stats
  - utils
  verification: verification/mfuzz-soft-clustering.json
keywords:
- GAM
- mgcv
- pseudotime
- dynamic features
- RunDynamicFeatures
- Mfuzz
- fuzzy c-means
- time-course clustering
- SCP
figure_relations:
- figure: templates/scrna-feature-umap-grid
  compatibility: adaptable
  reason: 动态特征值可作为 feature 长表画在 UMAP 上；模板只画值，不拟合 GAM。
  prerequisites:
  - 值与 UMAP 坐标来自同一细胞集合；cell_id 一致。
  - value 的含义/单位明确；无 NA。
  adaptation: 导出 render-umap-feature-long.csv（feature=基因/特征, value=表达或拟合值）。
  evidence:
  - methods/dynamic-feature-analysis.md#输出
  - templates/scrna-feature-umap-grid/spec.json
  - templates/scrna-feature-umap-grid/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
next_steps:
- direction: 方向 1：动态表达基因簇的通路富集注释
  when: 对拟时序早/中/晚期波峰基因簇分别做 GO/KEGG 功能富集时
  analysis_templates:
  - methods/gene-set-enrichment
  intermediate_interface: pathway-score-table
  viz_templates:
  - templates/seurat-faceted-multibox-dotplot
- direction: 方向 2：核心动态驱动基因筛选与临床预后验证
  when: 提取沿疾病演化单调变化的关键基因作为候选标志物进入生存分析与机器学习建模时
  analysis_templates:
  - methods/survival-prognosis-analysis
  - methods/shap-explanation
  intermediate_interface: candidate-biomarker-list
  viz_templates:
  - templates/borderless-violin-pointrange
  - templates/km-paired-topbox-survminer
data_domains:
- single-cell
---
# 拟时序动态特征分析

<!-- facts:start -->
- 来源：https://github.com/zhanghao-njmu/scp（b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0）
- 许可证：GPL-3
- 引用：SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)；Futschik M, Carlisle B. Noise robust clustering of gene expression time-course data. Journal of Bioinformatics and Computational Biology, 2005:965-988.；Kumar L, Futschik M. Mfuzz: a software package for soft clustering of microarray data. Bioinformation, 2007:5-7.
- 标签：单细胞分析、转录组
- 分析用途：轨迹与动态分析
- 输入接口：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- 输出接口：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/diffusionmap-loess-bifurcation-trajectory|DiffusionMap 单双联拟时序与分岔平滑轨迹图]]（ready） · [[templates/gam-pseudotime-gene-curves|GAM 拟时序多基因平滑预测曲线分面图]]（ready） · [[templates/monocle2-ddrtree-pseudotime-ridges|DDRTree 拟时序分支轨迹与亚群密度山脊组合图]]（ready） · [[templates/monocle3-umap-pseudotime|Monocle3 UMAP 连续 PiYG 拟时序映射图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]（ready）
- 代码模板：[methods/dynamic-feature-analysis/code/mfuzz_soft_clustering.R](/files/wiki/methods/dynamic-feature-analysis/code/mfuzz_soft_clustering.R) · [methods/dynamic-feature-analysis/code/mgcv_gam_pseudotime_smooth.R](/files/wiki/methods/dynamic-feature-analysis/code/mgcv_gam_pseudotime_smooth.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：动态表达基因簇的通路富集注释**（触发条件：对拟时序早/中/晚期波峰基因簇分别做 GO/KEGG 功能富集时；中间表：pathway-score-table；分析模版：methods/gene-set-enrichment；可视化模版：templates/seurat-faceted-multibox-dotplot）
  - **方向 2：核心动态驱动基因筛选与临床预后验证**（触发条件：提取沿疾病演化单调变化的关键基因作为候选标志物进入生存分析与机器学习建模时；中间表：candidate-biomarker-list；分析模版：methods/survival-prognosis-analysis、methods/shap-explanation；可视化模版：templates/borderless-violin-pointrange、templates/km-paired-topbox-survminer）

- 方法配图关系（语义审查）：
  - [[templates/scrna-feature-umap-grid|标志基因表达 UMAP 网格（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：动态特征值可作为 feature 长表画在 UMAP 上；模板只画值，不拟合 GAM。；前提：值与 UMAP 坐标来自同一细胞集合；cell_id 一致。；value 的含义/单位明确；无 NA。；适配：导出 render-umap-feature-long.csv（feature=基因/特征, value=表达或拟合值）。
    - 关系证据：methods/dynamic-feature-analysis.md#输出；templates/scrna-feature-umap-grid/spec.json；templates/scrna-feature-umap-grid/verify/verify.json；运行证据：无
<!-- facts:end -->

## 用途

在轨迹 pseudotime 上拟合每个基因/特征的平滑趋势，找出随轨迹显著变化的特征，输出解释度、p 值、峰/谷时间和拟合曲线。用于描述分化/激活过程中的动态基因，不是因果或时间序列证据。

## 原理与选择

SCP `RunDynamicFeatures` 用 mgcv GAM（默认 `s(x, bs="cs")`）拟合特征随 pseudotime 的变化；计数数据可用负二项等 family，连续/归一化数据用 Gaussian。pseudotime 来自轨迹模型，其不确定性不会自动传入 GAM；特征选择、family、细胞数和光滑度都会影响结果。本页只验证了归一化数据/Gaussian 分支和软件夹具 pseudotime。



## 来源与实现选择

| 策略 / 实现 | 原始来源 | 输入与目标 | 本库状态 |
|---|---|---|---|
| SCP `RunDynamicFeatures` 的 mgcv GAM | ；`SCP-local/R/SCP-analysis.R` | Seurat + pseudotime/lineage + features；GAM 表 | 已封装并 verified（80 细胞 + 夹具 pseudotime，Gaussian） |
| 计数/负二项 family、多个 lineage、自动 HVF | 同上 | counts/多个轨迹 | 未运行；不能因 Gaussian 通过而声称全部支持 |
| 青光眼课题 | `source/` 中未发现独立动态特征脚本 | — | 不声称有独立课题实现 |
## 适用

- 已有轨迹 pseudotime/lineage，且细胞覆盖轨迹主要区间。
- 特征在足够细胞中表达/可测；需要描述趋势和峰/谷时间。
- 结果用独立时间点、marker 或扰动实验验证。

## 不适用

- 没有可靠 pseudotime，或把离散分组当连续轨迹。
- 用 GAM p 值证明因果、真实时间或治疗效应；pseudotime 本身不确定。
- 细胞数很少、特征稀疏时强行拟合复杂曲线；或只看 p 值不看解释度和曲线。

## 输入

Seurat 对象、`lineages`（pseudotime 列名，可多个）、`features`、`slot`、family 参数。每个 feature×lineage 一行结果；pseudotime 必须与细胞身份同源。

## 怎么做

1. 先完成轨迹推断并检查 pseudotime 覆盖和不确定性；不要把 cluster 序号当 pseudotime。
2. 选择候选特征（HVF/先验基因）和 family；计数与归一化数据的 family 不同。
3. 运行 `RunDynamicFeatures`，检查 `pvalue`、`padjust`、`r.sq`、`dev.expl`、峰/谷时间和拟合曲线。
4. 做特征集、平滑度、pseudotime 版本敏感性分析；用独立数据验证关键趋势。
5. 本页未验证计数/负二项分支；需要时另行运行并写收据。

## 代码

`mgcv-gam-pseudotime-smooth`（`default`, R）：`code/mgcv_gam_pseudotime_smooth.R:run_mgcv_gam_pseudotime_smooth` 是独立原生 mgcv 分支，输入基因×细胞表达矩阵和按细胞命名的有限单谱系 pseudotime，逐基因拟合 `expr ~ s(pseudotime, bs = bs, k = k_basis)` 并返回网格预测曲线、置信区间、EDF/p 值与 `params_used`。当前收据只覆盖 Gaussian/REML、单谱系、显式 pseudotime 接口和命名键对齐；计数/负二项、多个 lineage、特征自动选择、真实轨迹不确定性传播均未覆盖。

另有 `mfuzz-soft-clustering`（`variant`, R, Bulk time-course / multi-omics dynamics）：`code/mfuzz_soft_clustering.R:run_mfuzz_soft_clustering`，对显式时间列的完整数值动态 profile 做 Mfuzz `standardise` 后模糊 c-means 聚类，导出标准化矩阵、逐 feature 最大隶属度/簇归属、全部隶属度列、簇中心和簇大小。已通过 `verify-method` 在公开的 `Mfuzz::yeast` cdc28 时间序列前 120 个完整行上验证确定性、隶属度行和闭合、重复 feature、NA、零方差、乱序时间点和非法 fuzzifier/簇数护栏。该分支只描述动态 profile 相似性，不估计 pseudotime 曲线，也不把簇中心当作因果调控程序。

## 输出

`mgcv-gam-pseudotime-smooth` 返回 `curves`（`gene,pseudotime,fitted_expr,se_fit,ci_low,ci_high,gam_edf,gam_p`）与逐基因 `gam` 对象；`mfuzz-soft-clustering` 返回 `standardized_expression`、`membership`（`feature_id,cluster,max_membership` 加全部 `membership_cluster_*`）、`cluster_centers`、`cluster_sizes` 与 `params_used`。两者均没有强制 CSV；出图前显式导出长表。

## 知识关联检查

2026-10-23 检查了特征 UMAP 和分组小提琴模板。动态特征值可作 feature 长表或分组分布；均为 adaptable，模板不拟合 GAM 或轨迹。没有 direct；pseudotime/动态特征图不能替代轨迹曲线或因果验证。

复用分组小提琴模板时，当前 spec 要求同时提供 [[interfaces/render-grouped-values]] 与 [[interfaces/render-group-summaries]]。摘要表的均值、SD、p 标签及标注位置须由课题上游明确提供，并核对同源数据、分组及推断层级；本方法不自动生成这些统计或补值。缺少合法摘要时，当前模板不能直接调用；关系仍为 adaptable，未验证真实课题分析到绘图。


### scop 候选来源（未运行）

另有 ：`RunDynamicFeatures`、`RunDynamicEnrichment`。拟时序必须来自已说明的上游；模型 family、counts/归一化层和趋势不确定性分别核对。 本机尚未执行，不继承本页 SCP/其他实现的验证；未修改本页实现或统计逻辑。

## 使用记录

2026-10-23：在隔离 R 环境用软件夹具 pseudotime 实际运行并与上游比较；未做真实轨迹或计数模型验证。

## 本机组学课题来源增量（2026-11-02）

DynamicPlotMonocle2 在绘图内重拟合 mgcv GAM，并有 fallback；与 SCP 原生动态入口单列实现来源，未运行、未改算法。 来源清单见 [[methods/uc-ptm-source-catalog]]、[[methods/asthma-lactylation-source-catalog]]；具体实现与原始路径对照见 [[methods/local-omics-analysis-guide]]，图形调用见 [[methods/local-omics-visualization-guide]]。本段只补知识与来源，不更改现有实现、运行/独立性收据、状态或作者确认。

<!-- user:start -->
<!-- user:end -->


## 乳腺癌基质复刻方法与复用边界

原生 mgcv 独立入口拟合 `expr ~ s(pseudotime, bs="cs")`。输入为同一谱系已定根且有限的细胞拟时序及匹配表达。逐基因预测曲线与区间可供绘图，曲线网格不充当原始细胞记录。
