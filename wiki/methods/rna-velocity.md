---
type: method
id: rna-velocity
title: RNA 速度与细胞速率向量场分析
status: ready
tags:
- 单细胞分析
inputs:
- scrna-annotated-cells
outputs:
- pseudotime-trajectory-table
source:
  kind: repo
  url: https://github.com/zhanghao-njmu/scp
  commit: b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0
license: GPL-3
cite:
- 'SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)'
- 'VECTOR: Zhang et al., Nature Communications 2020 (https://github.com/jumphone/Vector)'
- 'scTour: Li, Genome Biology 2023 (https://github.com/LiQian-XC/sctour)'
- Li et al., J Transl Med 2026 (PMC13508459)
favorite: false
method_kind: analysis
purposes:
- 轨迹与动态分析
summary: 推断单细胞转录动态方向与细胞速率向量场：支持基于 spliced/unspliced 剪接动力学的 scVelo，以及无需内含子计数的 VECTOR（PCA
  分位数极化 + UMAP 网格方向流场）和 scTour（PyTorch VAE + Neural ODE 潜空间细胞速率向量场），后者两套原生实现已在真实 PDAC
  切片实跑验证。
data_contract:
  input: 含 spliced/unspliced layers 的 Seurat/AnnData 对象（scVelo），或常规单细胞成熟 mRNA 表达矩阵与降维坐标（VECTOR
    / scTour）。
  output: 每细胞或网格节点的速率向量（dx/dy 或 vf_1/vf_2）、速度幅值、latent time / VECTOR pseudotime 与发育起点（summit）表。
implementations:
- id: scp-scvelo
  title: SCP RunSCVELO 分支（剪接动力学）
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: SCP
  entrypoint: code/analysis.R:run_rna_velocity
  dependencies:
  - reticulate
  - Seurat
  - SeuratObject
  - Matrix
  - rlang
  - SCP
  - scanpy
  - numpy
  - scvelo
  - matplotlib
  verification: verification/scp-scvelo-standalone.json
- id: vector-umap-flow
  title: VECTOR 无剪接 PCA 分位数极化与 UMAP 网格细胞速率向量场
  impl_tier: default
  language: R
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/vector_umap_flow.R:run_vector_umap_flow
  dependencies:
  - igraph
  - stringr
  - stats
  verification: verification/vector-umap-flow.json
- id: sctour-velocity-field
  title: 原生 scTour PyTorch VAE + Neural ODE 无剪接潜空间细胞速率向量场
  impl_tier: variant
  language: Python
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/sctour_velocity_field.py:run_sctour_velocity_field
  dependencies:
  - sctour
  - torch
  - scanpy
  - anndata
  verification: verification/sctour-velocity-field.json
keywords:
- RNA velocity
- RNA速度
- RNA速率
- 细胞速率
- 细胞速度
- 转录流速
- 向量场
- 细胞分化方向
- scVelo
- VECTOR
- scTour
- Neural ODE
- VAE
- spliced
- unspliced
- latent time
- SCP
figure_relations:
- figure: templates/vector-flow-umap
  compatibility: adaptable
  reason: VECTOR 与 scTour 输出的网格/细胞坐标 (x, y) 及方向向量 (dx, dy) 与潜时间/潜能评分可直接对接 UMAP 方向向量流场图模板。
  prerequisites:
  - 细胞坐标与方向向量来自同一降维嵌入（UMAP 或潜空间）且无 NA。
  - 网格密度与箭头缩放参数已在下游可视化前显式记录。
  adaptation: 将 vector_grid_flow.csv（x, y, dx, dy, vector_score）或 scTour 向量场映射为模板所需标准输入表。
  evidence:
  - methods/rna-velocity.md#输出
  - templates/vector-flow-umap/spec.json
  - templates/vector-flow-umap/verify/verify.json
  verification:
    state: not_run
    scope: 2026-11-22 核对 VECTOR/scTour 向量场输出与 vector-flow-umap 模板接口语义匹配；方法本身已独立通过实跑验证。
    evidence: []
next_steps:
- direction: 方向 1：结合拟时序（Slingshot / Monocle / CytoTRACE2）提取分支动态基因
  when: 依据细胞速率向量场锁定发育起点（summit）后，正式构建拟时序轨迹并拟合动态基因时
  analysis_templates:
  - methods/trajectory-inference
  - methods/dynamic-feature-analysis
  intermediate_interface: pseudotime-trajectory-table
  viz_templates:
  - templates/vector-flow-umap
  - templates/scrna-celltype-umap
data_domains:
- single-cell
---
# RNA 速度分析

<!-- facts:start -->
- 来源：https://github.com/zhanghao-njmu/scp（b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0）
- 许可证：GPL-3
- 引用：SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)；VECTOR: Zhang et al., Nature Communications 2020 (https://github.com/jumphone/Vector)；scTour: Li, Genome Biology 2023 (https://github.com/LiQian-XC/sctour)；Li et al., J Transl Med 2026 (PMC13508459)
- 标签：单细胞分析
- 分析用途：轨迹与动态分析
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/monocle2-ddrtree-pseudotime-ridges|DDRTree 拟时序分支轨迹与亚群密度山脊组合图]]（draft）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]（ready）
- 代码模板：[methods/rna-velocity/code/analysis.R](/files/wiki/methods/rna-velocity/code/analysis.R) · [methods/rna-velocity/code/data/palette_list.rda](/files/wiki/methods/rna-velocity/code/data/palette_list.rda) · [methods/rna-velocity/code/sctour_velocity_field.py](/files/wiki/methods/rna-velocity/code/sctour_velocity_field.py) · [methods/rna-velocity/code/vector_umap_flow.R](/files/wiki/methods/rna-velocity/code/vector_umap_flow.R) · [methods/rna-velocity/code/velocity_native.R](/files/wiki/methods/rna-velocity/code/velocity_native.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：结合拟时序（Slingshot / Monocle / CytoTRACE2）提取分支动态基因**（触发条件：依据细胞速率向量场锁定发育起点（summit）后，正式构建拟时序轨迹并拟合动态基因时；中间表：pseudotime-trajectory-table；分析模版：methods/trajectory-inference、methods/dynamic-feature-analysis；可视化模版：templates/vector-flow-umap、templates/scrna-celltype-umap）

- 方法配图关系（语义审查）：
  - [[templates/vector-flow-umap|VECTOR 发育向量场与分化潜能 UMAP 图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对 VECTOR/scTour 向量场输出与 vector-flow-umap 模板接口语义匹配；方法本身已独立通过实跑验证。
    - 依据：VECTOR 与 scTour 输出的网格/细胞坐标 (x, y) 及方向向量 (dx, dy) 与潜时间/潜能评分可直接对接 UMAP 方向向量流场图模板。；前提：细胞坐标与方向向量来自同一降维嵌入（UMAP 或潜空间）且无 NA。；网格密度与箭头缩放参数已在下游可视化前显式记录。；适配：将 vector_grid_flow.csv（x, y, dx, dy, vector_score）或 scTour 向量场映射为模板所需标准输入表。
    - 关系证据：methods/rna-velocity.md#输出；templates/vector-flow-umap/spec.json；templates/vector-flow-umap/verify/verify.json；运行证据：无
<!-- facts:end -->

## 用途

从剪接（spliced）和未剪接（unspliced）计数估计每个细胞的转录速率方向，在嵌入上显示速度箭头、latent time 或驱动基因。用于提出方向性假设，不是直接观测细胞命运。

## 原理与选择

scVelo 等模型假设剪接动力学可解释未剪接/剪接比例；steady-state、stochastic、dynamical 等模式对数据和先验要求不同。SCP `RunSCVELO` 通过 reticulate 调 Python scVelo，需要 spliced/unspliced layers、速度基因和合适的降维。本页只封装该分支；本机没有 reticulate 可用的 Python 后端和 scvelo/scanpy/numpy，函数未运行。



## 来源与实现选择

| 策略 / 实现 | 原始来源 | 输入与目标 | 本库状态 |
|---|---|---|---|
| **VECTOR** (`vector-umap-flow`, R default) | Feng Zhang (`jumphone/Vector` v0.0.4)；Li et al., JTM 2026 (PMC13508459, Fig 4B) | 常规单细胞表达矩阵 + 2D 嵌入（无需 spliced/unspliced）；PCA 分位数极化、网格邻接图、自动发育起点 summit 与方向流场箭头 | **已通过真实 PDAC 切片验证 (`passed`)** |
| **scTour** (`sctour-velocity-field`, Python variant) | Li, Genome Biology 2023 (`sctour`)；Li et al., JTM 2026 (PMC13508459, Fig 4D/S3D) | 常规单细胞表达矩阵（无需内含子层）；PyTorch VAE + Neural ODE 潜空间细胞速率向量场与 latent time | **已通过真实 PDAC 切片验证 (`passed`)** |
| SCP `RunSCVELO` (`scp-scvelo`, R variant) | [[methods/scp-trajectory-velocity]]；`SCP-local/R/SCP-analysis.R` | spliced/unspliced + 降维；剪接动力学速度/潜时间 | 已封装（隔离 NumPy 1.23.5 环境完成真实推断，全量 SCP 等价 `not_run`） |
| 青光眼课题 | `source/` 中未发现独立 velocity 脚本 | — | 不声称有独立课题实现 |
## 适用

- 有真实的 spliced/unspliced 计数（例如 velocyto、STARsolo 等产出），且与表达矩阵同一细胞。
- 数据深度足够、速度基因可识别；有明确的嵌入和细胞群。
- 用于方向性探索，并用独立时间点/谱系信息验证。

## 不适用

- 只有成熟 mRNA counts、没有 intron/unspliced 信息；或不同样本/平台的层定义不一致。
- 把速度箭头当作因果方向、真实时间或细胞命运决定。
- 数据稀疏、速度基因很少时，强行解释箭头。

## 输入

Seurat 对象的 `spliced`/`unspliced` assay/layers，或 AnnData；需显式 `assay_X`、`assay_layers`、`group_by` 和降维。每个细胞一行速度/潜时间结果（运行成功时）。

## 怎么做

1. 核对 spliced/unspliced 的来源、参考基因组和细胞条码一致性；确认不是把 total counts 复制成两层。
2. 在课题 Python 环境准备 scVelo/scanpy，设置 `RETICULATE_PYTHON`；知识库不安装。
3. 按 scVelo 流程做过滤、moments、速度基因和速度图；记录模式、kNN、PC 数。
4. 检查速度与已知 marker/时间点的一致性，做参数敏感性分析；没有验证时只报告探索性方向。
5. 若只有 R 环境，不要用其他算法的输出冒充 RNA velocity。

## 代码

本目录是所选分支的最小调用闭包：复制 `code/`（以及 `runtime.json` 列出的资源）即可在课题环境运行，不再需要完整 `SCP-local`。`bundle` 参数仅为兼容旧调用而接受，函数不会读取；必要/可选依赖、复制清单和独立性证据见 `runtime.json` 与 `verification/*-portability.json`。

入口 `methods/rna-velocity/code/analysis.R:run_rna_velocity(srt, bundle = NULL, parameters)`，封装 SCP `RunSCVELO`。本机执行时在 `check_Python("scvelo")` 处停止，精确错误为 `Set RETICULATE_PYTHON to an existing project interpreter; installation disabled`；未设置后端、未安装 scvelo/scanpy/numpy，函数保留为 `not_run`。

该分支不能由其他家族的通过结果批准；即使以后设置 Python 后端，也需重新运行并写独立收据。

## 输出

运行成功时由 scVelo 生成速度图、latent time、velocity confidence 和驱动基因表；当前没有输出。不得用普通 UMAP 分组图冒充速度图。

## 知识关联检查

2026-11-22 已补充语义直接匹配的 [[templates/vector-flow-umap|UMAP 发育流向量场图（VECTOR 风格）]] 模板，可直接承载 `vector-umap-flow` 与 `sctour-velocity-field` 产出的方向箭头与潜时间/极化评分；普通分组 UMAP 仍不用于冒充速度向量场。


### scop 候选来源（未运行）

另有 [[methods/scop-analysis-guide|scop 0.9.2 候选来源]]：`RunSCVELO`、`RunCell2fate`。需要相应 spliced/unspliced 或动力学输入；命运概率不等于速度向量。Python 后端另验。 本机尚未执行，不继承本页 SCP/其他实现的验证；未修改本页实现或统计逻辑。

## 使用记录

- 2026-10-23：核对 SCP RunSCVELO 与本机 reticulate/Python 依赖；保留 `not_run`。
- 2026-11-22：纳入 Li et al., JTM 2026（PMC13508459）两套无需 spliced/unspliced 内含子层的细胞速率向量场原生实现：`vector-umap-flow`（R，VECTOR PCA-QP + igraph 网格方向流场）与 `sctour-velocity-field`（Python，scTour PyTorch VAE + Neural ODE 潜空间细胞速率向量场），均在真实 GSE197177 PDAC 恶性上皮切片实跑验证通过，并关联 `templates/vector-flow-umap`。

<!-- user:start -->
<!-- user:end -->
