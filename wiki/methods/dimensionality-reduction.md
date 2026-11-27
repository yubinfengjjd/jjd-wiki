---
type: method
id: dimensionality-reduction
title: 单细胞降维分析
status: ready
tags:
- 单细胞分析
inputs: []
outputs: []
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
- 降维与聚类
summary: 在标准化/缩放后的表达上计算 PCA 与 UMAP，为聚类、可视化和轨迹提供低维表示。
data_contract:
  input: 已标准化、选 HVF 并缩放的 Seurat 对象；features 或 reduction_use 显式。
  output: PCA/UMAP 嵌入，每细胞一行坐标。
implementations:
- id: scp-dimreduction
  title: SCP RunDimReduction 封装
  impl_tier: default
  language: R
  modality: scRNA-seq
  source_paper: SCP
  entrypoint: code/analysis.R:run_dimensionality_reduction
  dependencies:
  - Seurat
  - SeuratObject
  - Matrix
  - rlang
  - data.table
  - uwot
  - intrinsicDimension
  verification: verification/scp-dimreduction-standalone.json
- id: cycif-pca-umap-embedding
  title: CyCIF PCA 方差贡献/载荷排序与 UMAP 降维嵌入
  impl_tier: variant
  language: Python
  modality: Spatial Proteomics (CyCIF)
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/cycif_pca_umap.py:run_cycif_pca_umap
  dependencies:
  - numpy
  - pandas
  - scikit-learn
  - umap-learn
  verification: verification/cycif-pca-umap-embedding.json
keywords:
- PCA
- UMAP
- RunDimReduction
- HVF
- 降维
- SCP
figure_relations:
- figure: templates/scrna-celltype-umap
  compatibility: adaptable
  reason: Standard_SCP 产出 StandardUMAP2D，可作为 UMAP 分组着色；模板只画表，不降维。
  prerequisites:
  - 坐标与 group 来自同一嵌入；cell_id 唯一；坐标无 NA。
  - group 明确为 cluster 或 celltype；group_levels 由课题给出。
  adaptation: 导出 render-umap-groups.csv（cell_id, umap_1, umap_2, group）。
  evidence:
  - methods/dimensionality-reduction.md#输出
  - methods/scp-standard-workflow.md#知识关联检查
  - methods/scp-standard-workflow.md#输出
  - templates/scrna-celltype-umap/spec.json
  - templates/scrna-celltype-umap/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
- figure: templates/scrna-feature-umap-grid
  compatibility: adaptable
  reason: 降维嵌入可与 marker 表达长表拼成特征 UMAP 网格；模板不重做降维或表达。
  prerequisites:
  - UMAP 坐标与表达来自同一 Seurat 对象；cell_id 一致。
  - 目标细胞类型映射由注释步骤给出；每个 feature 至少有一个正表达细胞。
  adaptation: 导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature,
    value）。
  evidence:
  - methods/dimensionality-reduction.md#输出
  - methods/scp-standard-workflow.md#知识关联检查
  - methods/scp-standard-workflow.md#输出
  - templates/scrna-feature-umap-grid/spec.json
  - templates/scrna-feature-umap-grid/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
- figure: templates/tri-panel-stage-umap
  compatibility: adaptable
  reason: 降维生成的 UMAP 坐标可联合细胞类型、进展分期与患者编号按 Cancer Discovery 风格三联并排展示；模板不重算 UMAP。
  prerequisites:
  - 坐标与三列离散注释来自同一降维对象；cell_id 唯一且坐标无 NA。
  adaptation: 导出 umap_tripanel_cells.csv（cell_id, umap_1, umap_2, cell_type, stage,
    patient_id）。
  evidence:
  - methods/dimensionality-reduction.md#输出
  - templates/tri-panel-stage-umap/spec.json
  verification:
    state: not_run
    scope: 2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/group-hull-pca
  compatibility: adaptable
  reason: 空间微区域（PickSeq/GeoMx）或样本级主成分坐标（PC1, PC2）可绘制为带 Chaikin 光滑半透明虚线凸包包络与内嵌组名的 PCA
    散点图。
  prerequisites:
  - PC1/PC2 坐标及解释方差比由上游 PCA 给定；每组至少 3 个样本以拟合凸包。
  adaptation: 导出 pca_sample_coords.csv（sample_id, site, PC1, PC2, pc1_var_pct, pc2_var_pct）。
  evidence:
  - methods/dimensionality-reduction.md#输出
  - templates/group-hull-pca/spec.json
  verification:
    state: not_run
    scope: 2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/pca-scree-loadings-panel
  compatibility: adaptable
  reason: PCA 各主成分解释方差比衰减碎石图与 PC1/PC2 特征绝对载荷排序谱可组合为双联诊断面板。
  prerequisites:
  - 方差贡献率表与特征载荷表来自同一 PCA 拟合结果。
  adaptation: 导出 pca_variance_scree.csv 与 pca_feature_loadings.csv。
  evidence:
  - methods/dimensionality-reduction.md#输出
  - templates/pca-scree-loadings-panel/spec.json
  verification:
    state: not_run
    scope: 2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/nebulosa-kde-umap
  compatibility: adaptable
  reason: 以深色背景 magma 二维核密度（Nebulosa）呈现降维坐标上的稀疏基因/通路富集热点，作为 (dimensionality-reduction,
    umap) 默认模板。
  prerequisites:
  - 提供 UMAP_1、UMAP_2 与非负连续 feature_value 列。
  adaptation: 导出 nebulosa_umap_cells.csv（cell_id, UMAP_1, UMAP_2, feature_value）。
  evidence:
  - methods/dimensionality-reduction.md#输出
  - templates/nebulosa-kde-umap/spec.json
  verification:
    state: not_run
    scope: 2026-11-22 核对方法输出语义与模板 spec.json 契约并通过真实 PDAC 切片 verify-template 验证。
    evidence:
    - templates/nebulosa-kde-umap/verify/figure.png
- figure: templates/nebulosa-white-kde-umap
  compatibility: adaptable
  reason: 白底无框 Nebulosa::plot_density 风格连续 magma 密度流形图，可切换为 variant 核密度 UMAP。
  prerequisites:
  - 提供 UMAP 坐标与非负连续特征值。
  adaptation: 导出 nebulosa_white_cells.csv。
  evidence:
  - methods/dimensionality-reduction.md#输出
  - templates/nebulosa-white-kde-umap/spec.json
  verification:
    state: not_run
    scope: 2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    evidence:
    - templates/nebulosa-white-kde-umap/verify/figure.png
data_domains:
- single-cell
next_steps:
- direction: 方向 1：基于低维嵌入构建 SNN 图与无监督聚类
  when: PCA/UMAP 嵌入稳定后，划分离散细胞 cluster 作为注释和比较单位时
  analysis_templates:
  - methods/cell-clustering
  intermediate_interface: scrna-annotated-cells
  viz_templates:
  - templates/scrna-celltype-umap
- direction: 方向 2：结合 Marker 表达与参考图谱开展细胞类型注释
  when: 在降维嵌入上叠加经典 marker 分布、SingleR 或 Seurat 锚点标签转移完成细胞注释时
  analysis_templates:
  - methods/cell-type-annotation
  - methods/reference-mapping
  intermediate_interface: scrna-annotated-cells
  viz_templates:
  - templates/scrna-feature-umap-grid
  - templates/marker-bubble-dotplot
- direction: 方向 3：在降维流形上推断细胞拟时序分化轨迹
  when: 已锁定连续发育或激活谱系亚群，准备基于 PCA/UMAP 坐标构建 lineage 与 pseudotime 时
  analysis_templates:
  - methods/trajectory-inference
  intermediate_interface: pseudotime-trajectory-table
  viz_templates:
  - templates/scrna-celltype-umap
---
# 单细胞降维分析

<!-- facts:start -->
- 来源：https://github.com/zhanghao-njmu/scp（b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0）
- 许可证：GPL-3
- 引用：SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)
- 标签：单细胞分析
- 分析用途：降维与聚类
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/dimensionality-reduction/code/analysis.R](/files/wiki/methods/dimensionality-reduction/code/analysis.R) · [methods/dimensionality-reduction/code/cycif_pca_umap.py](/files/wiki/methods/dimensionality-reduction/code/cycif_pca_umap.py) · [methods/dimensionality-reduction/code/dimreduction_native.R](/files/wiki/methods/dimensionality-reduction/code/dimreduction_native.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：基于低维嵌入构建 SNN 图与无监督聚类**（触发条件：PCA/UMAP 嵌入稳定后，划分离散细胞 cluster 作为注释和比较单位时；中间表：scrna-annotated-cells；分析模版：methods/cell-clustering；可视化模版：templates/scrna-celltype-umap）
  - **方向 2：结合 Marker 表达与参考图谱开展细胞类型注释**（触发条件：在降维嵌入上叠加经典 marker 分布、SingleR 或 Seurat 锚点标签转移完成细胞注释时；中间表：scrna-annotated-cells；分析模版：methods/cell-type-annotation、methods/reference-mapping；可视化模版：templates/scrna-feature-umap-grid、templates/marker-bubble-dotplot）
  - **方向 3：在降维流形上推断细胞拟时序分化轨迹**（触发条件：已锁定连续发育或激活谱系亚群，准备基于 PCA/UMAP 坐标构建 lineage 与 pseudotime 时；中间表：pseudotime-trajectory-table；分析模版：methods/trajectory-inference；可视化模版：templates/scrna-celltype-umap）

- 方法配图关系（语义审查）：
  - [[templates/scrna-celltype-umap|单细胞细胞类型 UMAP（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：Standard_SCP 产出 StandardUMAP2D，可作为 UMAP 分组着色；模板只画表，不降维。；前提：坐标与 group 来自同一嵌入；cell_id 唯一；坐标无 NA。；group 明确为 cluster 或 celltype；group_levels 由课题给出。；适配：导出 render-umap-groups.csv（cell_id, umap_1, umap_2, group）。
    - 关系证据：methods/dimensionality-reduction.md#输出；methods/scp-standard-workflow.md#知识关联检查；methods/scp-standard-workflow.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[templates/scrna-feature-umap-grid|标志基因表达 UMAP 网格（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：降维嵌入可与 marker 表达长表拼成特征 UMAP 网格；模板不重做降维或表达。；前提：UMAP 坐标与表达来自同一 Seurat 对象；cell_id 一致。；目标细胞类型映射由注释步骤给出；每个 feature 至少有一个正表达细胞。；适配：导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature, value）。
    - 关系证据：methods/dimensionality-reduction.md#输出；methods/scp-standard-workflow.md#知识关联检查；methods/scp-standard-workflow.md#输出；templates/scrna-feature-umap-grid/spec.json；templates/scrna-feature-umap-grid/verify/verify.json；运行证据：无
  - [[templates/tri-panel-stage-umap|三联分群分期患者 UMAP]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：降维生成的 UMAP 坐标可联合细胞类型、进展分期与患者编号按 Cancer Discovery 风格三联并排展示；模板不重算 UMAP。；前提：坐标与三列离散注释来自同一降维对象；cell_id 唯一且坐标无 NA。；适配：导出 umap_tripanel_cells.csv（cell_id, umap_1, umap_2, cell_type, stage, patient_id）。
    - 关系证据：methods/dimensionality-reduction.md#输出；templates/tri-panel-stage-umap/spec.json；运行证据：无
  - [[templates/group-hull-pca|微区域样本半透明凸包包络 PCA 图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：空间微区域（PickSeq/GeoMx）或样本级主成分坐标（PC1, PC2）可绘制为带 Chaikin 光滑半透明虚线凸包包络与内嵌组名的 PCA 散点图。；前提：PC1/PC2 坐标及解释方差比由上游 PCA 给定；每组至少 3 个样本以拟合凸包。；适配：导出 pca_sample_coords.csv（sample_id, site, PC1, PC2, pc1_var_pct, pc2_var_pct）。
    - 关系证据：methods/dimensionality-reduction.md#输出；templates/group-hull-pca/spec.json；运行证据：无
  - [[templates/pca-scree-loadings-panel|主成分方差碎石图与特征载荷排序面板]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：PCA 各主成分解释方差比衰减碎石图与 PC1/PC2 特征绝对载荷排序谱可组合为双联诊断面板。；前提：方差贡献率表与特征载荷表来自同一 PCA 拟合结果。；适配：导出 pca_variance_scree.csv 与 pca_feature_loadings.csv。
    - 关系证据：methods/dimensionality-reduction.md#输出；templates/pca-scree-loadings-panel/spec.json；运行证据：无
  - [[templates/nebulosa-kde-umap|深色背景 Nebulosa 核密度加权 UMAP 图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对方法输出语义与模板 spec.json 契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：以深色背景 magma 二维核密度（Nebulosa）呈现降维坐标上的稀疏基因/通路富集热点，作为 (dimensionality-reduction, umap) 默认模板。；前提：提供 UMAP_1、UMAP_2 与非负连续 feature_value 列。；适配：导出 nebulosa_umap_cells.csv（cell_id, UMAP_1, UMAP_2, feature_value）。
    - 关系证据：methods/dimensionality-reduction.md#输出；templates/nebulosa-kde-umap/spec.json；运行证据：templates/nebulosa-kde-umap/verify/figure.png
  - [[templates/nebulosa-white-kde-umap|白底无框 Nebulosa 核密度 UMAP 图（药敏/基因富集）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：白底无框 Nebulosa::plot_density 风格连续 magma 密度流形图，可切换为 variant 核密度 UMAP。；前提：提供 UMAP 坐标与非负连续特征值。；适配：导出 nebulosa_white_cells.csv。
    - 关系证据：methods/dimensionality-reduction.md#输出；templates/nebulosa-white-kde-umap/spec.json；运行证据：templates/nebulosa-white-kde-umap/verify/figure.png
<!-- facts:end -->

## 用途

把高维表达压缩到 PCA/UMAP，用于可视化、聚类和轨迹。PCA 保留线性方差结构，UMAP 强调局部邻域；两者都是表示，不是生物学距离的绝对度量。

## 原理与选择

SCP `RunDimReduction` 支持 PCA/SVD/ICA/NMF/MDS/glmpca 等线性降维和 UMAP/tSNE/DM/PHATE 等非线性降维；本页只验证 PCA + UMAP。非线性降维需要先有 features 或已有 reduction；数据未缩放时 Seurat 会拒绝。HVF 数、PC 数、邻居数和 UMAP 参数都会改变图形，必须记录。



## 来源与实现选择

| 策略 / 实现 | 原始来源 | 输入与目标 | 本库状态 |
|---|---|---|---|
| SCP `RunDimReduction` 的 PCA + UMAP | [[methods/scp-standard-workflow]]；`SCP-local/R/SCP-workflow.R` | 标准化/缩放对象/HVF；嵌入 | 已封装并 verified（200 细胞/100 HVF/20 PC） |
| 其他线性/非线性分支 | 同上 | ICA/NMF/tSNE/DM/PHATE 等 | 未运行；不能因 PCA/UMAP 通过而声称全部支持 |
| 青光眼 `preprocess.R` 的 PCA/UMAP/Harmony | [[methods/scrna-preprocess-doublet-qc-harmony]]；`source/preprocess.R` | Seurat 流程 | 原脚本未函数化；未在本库验证 |
## 适用

- 已归一化、选 HVF 并缩放的 Seurat 对象；需要低维表示做聚类/可视化。
- 有明确的 features 或已存在的 reduction；参数可追溯。
- 用于探索结构和生成假设，后续用 marker/独立数据验证。

## 不适用

- raw counts 未标准化/缩放，或基因数远少于目标 PC 数。
- 把 UMAP 欧氏距离当真实转录距离、把 UMAP 分离当细胞类型差异。
- 只展示一个随机种子/参数的结果，不检查稳定性。

## 输入

Seurat 对象、`features` 或 `reduction_use`/`reduction_dims`、`linear_reduction`、`nonlinear_reduction`、dims 和 seed。每个细胞一行嵌入；细胞身份必须保留。

## 怎么做

1. 完成归一化、HVF 和缩放；检查 HVF 是否被批次/技术基因主导。
2. 选择线性/非线性方法和维度；显式设置 `features` 或已有 reduction。
3. 运行后检查 PCA 方差、UMAP 邻域结构、参数/种子敏感性；与已知 marker 对照。
4. 把嵌入交给聚类/轨迹，但不要用 UMAP 图形反推统计显著性。
5. 其他降维方法未在本页验证，不能因 PCA/UMAP 通过就声称全部支持。

## 代码

本目录是所选分支的最小调用闭包：复制 `code/`（以及 `runtime.json` 列出的资源）即可在课题环境运行，不再需要完整 `SCP-local`。`bundle` 参数仅为兼容旧调用而接受，函数不会读取；必要/可选依赖、复制清单和独立性证据见 `runtime.json` 与 `verification/*-portability.json`。

入口 `methods/dimensionality-reduction/code/analysis.R:run_dimensionality_reduction(srt, bundle = NULL, parameters)`，封装 SCP `RunDimReduction`。2026-10-23 在 `pancreas_sub` 200 细胞、100 HVF、20 PC 上实际调用；PCA 与 UMAP 嵌入与保留的完整 bundle 参考一致（异目录复制、新进程、仅必需包）。scope 仅软件调用；测试数据已显式缩放，函数本身不替调用方做预处理。

其他线性/非线性分支未运行。

## 输出

Seurat 对象增加 `PCA`/`UMAP` 等 reduction；每细胞一行坐标。可导出 `cell_id, umap_1, umap_2` 供模板；本页不强制 CSV。

## 知识关联检查

2026-10-23 检查了 UMAP 分组和特征 UMAP 模板。降维坐标可按 cluster/样本着色，或与 marker 长表拼成特征网格；均为 adaptable。没有 direct：模板不读 Seurat reduction，需先导出接口表。UMAP 图不证明聚类或生物学差异显著。


### scop 候选来源（未运行）

另有 [[methods/scop-analysis-guide|scop 0.9.2 候选来源]]：`RunDimsReduction`、`RunPCA`、`RunUMAP`、`RunLargeVis`、`RunFR`。RunFR 是图布局；低维图相邻不等于生物学相近或完成批次校正。 本机尚未执行，不继承本页 SCP/其他实现的验证；未修改本页实现或统计逻辑。

## 使用记录

2026-10-23：在隔离 R 环境用 `pancreas_sub` 200 细胞实际运行 PCA/UMAP 并与上游比较；未做真实课题参数选择。

## 本机组学课题来源增量（2026-11-02）

PCA/UMAP 来源与参数配置；不按课题新建降维方法，也不授予来源脚本已验证。 来源清单见 [[methods/uc-ptm-source-catalog]]、[[methods/asthma-lactylation-source-catalog]]；具体实现与原始路径对照见 [[methods/local-omics-analysis-guide]]，图形调用见 [[methods/local-omics-visualization-guide]]。本段只补知识与来源，不更改现有实现、运行/独立性收据、状态或作者确认。

<!-- user:start -->
<!-- user:end -->
