---
type: method
id: coexpression-ppi-network
title: 共表达网络（WGCNA）与分子互作网络分析
status: ready
tags:
- transcriptomics
- network-pharmacology
data_domains:
- bulk-transcriptomics
- multi-omics
inputs: []
outputs:
- candidate-biomarker-list
- highlight-gene-sets
render_bridges: []
source:
  kind: written
license: none
cite:
- 'Langfelder P, Horvath S. WGCNA: an R package for weighted correlation network analysis.
  BMC Bioinformatics, 2008.'
- 'Szklarczyk D, et al. The STRING database in 2023: protein-protein association networks
  and functional enrichment analyses. Nucleic Acids Research, 2023.'
- 'Morabito S, Reese F, Rahimzadeh N, Miyoshi E, Swarup V. hdWGCNA identifies co-expression
  networks in high-dimensional transcriptomics data. Cell Reports Methods, 2023;3(6):100498.
  PMID: 37426759.'
favorite: false
method_kind: analysis
purposes:
- 降维与聚类
- 细胞通讯与微环境
summary: 基于标准化表达谱构建基因共表达网络（Spearman/WGCNA）识别核心枢纽基因 1-hop 邻域与性状关联模块，并结合 STRING/PPI
  证据挖掘候选生物标志物集合；已封装 Python Spearman/Hub 实现与 R hdWGCNA 单细胞 metacell 网络实现，二者数据粒度不可互换。
data_contract:
  input: 经过归一化与批次核查的 Bulk/mrSEQ 或多组学表达矩阵（建议样本量 >= 15）与目标 Hub 基因或临床性状矩阵；hdWGCNA 分支输入已完成
    PCA 的 Seurat 对象、显式 metacell 分组键与单一目标网络组。
  output: candidate-biomarker-list（基因标志物、模块归属、相关性与网络度值）与 highlight-gene-sets（模块/枢纽基因集、逐样本模块打分或
    hdWGCNA 软阈值/模块/kME/hub 表）。
implementations:
- id: spearman-coexpr-hub
  title: Spearman 共表达网络构建、Hub 基因 1-hop 邻域提取与模块打分
  impl_tier: default
  language: Python
  modality: Bulk / mrSEQ
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/spearman_coexpr_hub.py:run_spearman_coexpr_hub
  dependencies:
  - numpy
  - pandas
  - scipy
  verification: verification/spearman-coexpr-hub.json
- id: hdwgcna-metacell-network
  title: hdWGCNA k-NN metacell 单细胞共表达网络、软阈值扫描与 kME Hub 基因提取
  impl_tier: variant
  language: R
  modality: scRNA-seq
  entrypoint: code/hdwgcna_metacell_network.R:run_hdwgcna_metacell_network
  dependencies:
  - hdWGCNA
  - WGCNA
  - Seurat
  - SeuratObject
  - Matrix
  - stats
  - utils
  verification: verification/hdwgcna-metacell-network.json
keywords:
- WGCNA
- co-expression
- PPI
- STRING
- MCODE
- hub gene
- 共表达网络
- 蛋白互作网络
figure_relations: []
next_steps:
- direction: 方向 1：对核心模块基因做通路富集与功能注释
  when: 识别出与关键临床性状显著相关的 WGCNA 模块或高连通度 PPI 子模块时
  analysis_templates:
  - methods/gene-set-enrichment
  intermediate_interface: pathway-score-table
  viz_templates:
  - templates/borderless-violin-pointrange
- direction: 方向 2：检验模块枢纽基因的预后价值与风险建模
  when: 将网络筛选出的核心候选基因纳入单/多因素 Cox 生存分析或预后列线图评估时
  analysis_templates:
  - methods/survival-prognosis-analysis
  - methods/regression-resampling-evaluation
  intermediate_interface: survival-time-event-group
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
- direction: 方向 3：关联药物靶点与 CMap 候选化合物重定位
  when: 围绕核心基因模块或调控网络检索潜在靶向药物或小分子逆转特征时
  analysis_templates:
  - methods/drug-sensitivity-repositioning
  intermediate_interface: subgroup-effect-table
  viz_templates: []
---
# 共表达网络（WGCNA）与分子互作网络分析

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Langfelder P, Horvath S. WGCNA: an R package for weighted correlation network analysis. BMC Bioinformatics, 2008.；Szklarczyk D, et al. The STRING database in 2023: protein-protein association networks and functional enrichment analyses. Nucleic Acids Research, 2023.；Morabito S, Reese F, Rahimzadeh N, Miyoshi E, Swarup V. hdWGCNA identifies co-expression networks in high-dimensional transcriptomics data. Cell Reports Methods, 2023;3(6):100498. PMID: 37426759.
- 标签：transcriptomics、network-pharmacology
- 分析用途：降维与聚类、细胞通讯与微环境
- 输入接口：未声明
- 输出接口：[[interfaces/candidate-biomarker-list|多算法筛选候选特征基因表]] · [[interfaces/highlight-gene-sets|待标注基因与所属基因集]]
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/coexpression-ppi-network/code/hdwgcna_metacell_network.R](/files/wiki/methods/coexpression-ppi-network/code/hdwgcna_metacell_network.R) · [methods/coexpression-ppi-network/code/spearman_coexpr_hub.py](/files/wiki/methods/coexpression-ppi-network/code/spearman_coexpr_hub.py)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：对核心模块基因做通路富集与功能注释**（触发条件：识别出与关键临床性状显著相关的 WGCNA 模块或高连通度 PPI 子模块时；中间表：pathway-score-table；分析模版：methods/gene-set-enrichment；可视化模版：templates/borderless-violin-pointrange）
  - **方向 2：检验模块枢纽基因的预后价值与风险建模**（触发条件：将网络筛选出的核心候选基因纳入单/多因素 Cox 生存分析或预后列线图评估时；中间表：survival-time-event-group；分析模版：methods/survival-prognosis-analysis、methods/regression-resampling-evaluation；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）
  - **方向 3：关联药物靶点与 CMap 候选化合物重定位**（触发条件：围绕核心基因模块或调控网络检索潜在靶向药物或小分子逆转特征时；中间表：subgroup-effect-table；分析模版：methods/drug-sensitivity-repositioning；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

从系统生物学视角识别协同变化的基因共表达模块（WGCNA）及其与临床/表型特征的关联，或基于 STRING 等先验蛋白互作网络提取功能紧密的互作子模块与核心调控节点（Hub Genes）。

## 适用

- 拥有足够独立样本量（WGCNA 通常要求 >= 15 例样本）的标准化表达矩阵与数值型/二分类临床性状矩阵。
- 单细胞转录组如需在特定谱系内探索基因共表达模块，可通过 `hdWGCNA` 在同谱系、同样本内构建 k-NN metacell 后拟合加权共表达网络（须显式做 `k` 稀疏度敏感性扫描并限定为探索性模块发现）。
- 从差异表达、多组学筛选结果出发结合 STRING 互作证据评分筛选核心模块与互作关系图谱。

## 不适用

- **极小样本运行无尺度网络**：样本量过少导致相关系数极度不稳定，软阈值强行拟合伪无尺度拓扑。
- **把表达共线或数据库共现等同于直接物理结合或因果调控**。
- **把单细胞 `hdWGCNA` metacell 当作独立患者样本或直接与 Bulk WGCNA 互换**：同一供体/样品内聚合成的 metacell 仍存在共享细胞邻域与供体相关性，模块–表型（`ModuleTraitCorrelation`）相关显著性仅作探索性筛选依据，严禁宣称独立患者级统计推断；且须先核验 `k` 参数对稀疏度与 metacell 数量的影响（如 `k = 10, 25, 50` 诊断曲线）及 `SetDatExpr` 目标细胞群命名一致性（防止模块前缀与实际细胞群不一致引发歧义）。
- **未经过多组交叉验证仅凭单队列度值（Degree）宣称临床金标准标志物**。

## 输入

标准化且过滤低表达/低方差基因的表达矩阵（配对性状表），或明确过滤阈值后的候选基因列表。

## 怎么做

1. **样本质控与基因过滤**：剔除离群样本（样本聚类树检查），按方差或 MAD 筛选前 25%–50% 高变异基因降低噪声。
2. **无尺度软阈值选择与模块划分**：在满足无尺度拓扑拟合度的候选值中（常用阈值 $R^2 \ge 0.8$，严格场景可取 0.85）选取仍保持平均连通度的最小软阈值 $\beta$，构建拓扑重叠矩阵（TOM）与动态剪切树模块，并关联性状计算 Module Eigengene 相关性。
3. **PPI 子网络挖掘与枢纽筛选**：结合 STRING 综合得分阈值筛选高置信边集，结合模块内连通度（kME/MM）与 Trait GS 联合定位候选标志物，并导出标准基因列表供下游验证。

## 代码

本目录已封装 Python Bulk/mrSEQ 与 R 单细胞 hdWGCNA 两条实现分支（均附 `verify-method` 收据，依赖声明见 `runtime.json`；适用范围和数据粒度不可互换）：

- `spearman-coexpr-hub`（`default`, Python, Bulk / mrSEQ）：`code/spearman_coexpr_hub.py:run_spearman_coexpr_hub`，计算全基因 Spearman 秩相关矩阵，按 `|r| >= r_threshold` 构建无向共表达边集、提取指定 Hub 基因（如 `S100B`）1-hop 邻域并计算逐样本模块均值与 Z-score。
- `hdwgcna-metacell-network`（`variant`, R, scRNA-seq）：`code/hdwgcna_metacell_network.R:run_hdwgcna_metacell_network`，在显式声明的元数据分组内构建 hdWGCNA k-NN metacell，对单一目标细胞群执行软阈值扫描、signed WGCNA 网络构建、模块 eigengene/kME 连通度与 top hub 导出；已通过 `verify-method` 在公开 `pbmc_small` 接口夹具上校验确定性、TOM 副作用隔离和分组/元数据负向护栏。该实现要求 `network_group_by` 同时包含在 metacell 分组键中，避免 metacell 跨目标网络组混杂；`ModuleExprScore(UCell)`、`ModuleTraitCorrelation` 与多供体/批次设计仍是独立分支，未由本收据覆盖。

WGCNA 与 STRING/PPI 网络扩展流程亦可参考 FigureYa L1 源码配方（、）。

## 输出

关联 [[interfaces/candidate-biomarker-list|核心候选标志物列表]] 与 [[interfaces/highlight-gene-sets|高亮基因集]]，用于下游功能富集、生存建模或靶向药物分析。`hdwgcna-metacell-network` 返回软阈值扫描表、模块/颜色与逐基因 kME 表、top hub 表、模块大小、基因树顺序、轻量 dendrogram/network 对象和完整 `params_used`；这些表可直接进入模块富集或候选基因整理，但 metacell 层级不得当作独立患者重复。

## 参数

- `power`（软阈值 $\beta$）与 `networkType`（`signed` / `unsigned`）。
- `minModuleSize`、`mergeCutHeight`：模块最小基因数与相似模块合并阈值。
- `string_score_cutoff`：PPI 网络过滤的高置信度互作阈值（如 `>= 0.7`）。
- 本页 hdWGCNA 分支仅支持 `network_type = "signed"` 与同类型 TOM。默认以 `bicor` 扫描软阈值，以 Pearson 相关建网。稀疏 kME 通过 `corSparse` 计算 Pearson 相关，独立于扫描参数。
- hdWGCNA 分支必须显式给出 `group_by`、`network_group_name`、`k/max_shared/min_cells/target_metacells`、扫描 `powers` 与最终 `soft_power`；`tom_outdir` 是算法必需的副作用目录，调用方显式提供且不回写机器路径收据。

## 上一步 / 下一步

- 上一步可由 [[methods/bulk-expression-preprocessing]] 或 [[methods/differential-expression]] 接入；下一步可跳转 [[methods/gene-set-enrichment]]、[[methods/survival-prognosis-analysis]] 或 [[methods/drug-sensitivity-repositioning]]。

## 知识关联检查

已核对下游方法 [[methods/gene-set-enrichment]]、[[methods/survival-prognosis-analysis]] 与 [[methods/drug-sensitivity-repositioning]] 的输入契约；本方法输出 [[interfaces/candidate-biomarker-list]] 与 [[interfaces/highlight-gene-sets]]，无未验证跨模块自动执行声明。

## 使用记录

<!-- user:start -->
<!-- user:end -->
