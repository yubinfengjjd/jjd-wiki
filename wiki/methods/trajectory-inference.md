---
type: method
id: trajectory-inference
title: 拟时序与轨迹推断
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
favorite: false
method_kind: analysis
purposes:
- 轨迹与动态分析
summary: 在低维嵌入或潜空间推断单细胞分化轨迹、分支拟时序与发育潜能：涵盖 Slingshot、Monocle2/3、destiny DiffusionMap
  扩散拟时序（DPT）、CytoTRACE2 干性/发育潜能评分，以及 scTour PyTorch VAE + Neural ODE 无根拟时序与细胞速率向量场（8
  套已验证 R/Python 实现）。
data_contract:
  input: 共同前提是表达矩阵/counts、细胞元数据、稳定低维嵌入、分组/状态标签和明确的根或起点。Slingshot 入口接受 Seurat 对象；Monocle2/3
    分析核心直接接受表达矩阵 + 元数据（Monocle3 还要求已有的、细胞顺序一致的 UMAP/嵌入），Seurat 适配入口接受 Seurat。cluster/State
    是轨迹状态，不是细胞类型断言。
  output: 共同语义是每细胞 pseudotime/State 与轨迹对象，但各实现返回结构不同：Slingshot 写 Seurat metadata（Lineage/BranchID）和
    tools 曲线；Monocle2/3 core 返回 CDS、State、Pseudotime 和嵌入，Seurat 适配入口再写回 metadata。不能用一张标准表冒充所有实现。
implementations:
- id: cytotrace2-potency
  title: 原生 CytoTRACE2 单细胞发育潜能（干性）评分
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/cytotrace2_potency.R:run_cytotrace2_potency
  dependencies:
  - CytoTRACE2
  verification: verification/cytotrace2-potency.json
- id: cytotrace2-potency-python
  title: 原生 Python CytoTRACE2 全基因发育潜能评分（cytotrace2_py）
  impl_tier: variant
  language: Python
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/cytotrace2_potency_python.py:run_cytotrace2_potency_python
  dependencies:
  - cytotrace2_py
  - torch
  - numpy
  - pandas
  verification: verification/cytotrace2-potency-python.json
- id: destiny-diffusionmap
  title: 原生 destiny DiffusionMap 流形与扩散拟时序（DPT）
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/destiny_diffusionmap.R:run_destiny_diffusionmap
  dependencies:
  - destiny
  - stats
  verification: verification/destiny-diffusionmap.json
- id: sctour-vae-ode
  title: 原生 scTour 深度生成模型（VAE+ODE）无根轨迹与向量场推断
  impl_tier: variant
  language: Python
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/sctour_vae_ode.py:run_sctour_vae_ode
  dependencies:
  - sctour
  - torch
  - scanpy
  - anndata
  verification: verification/sctour-vae-ode.json
- id: monocle2-ddrtree-trajectory
  title: 原生 Monocle 2（DDRTree）客观定根分支拟时序与 CellDataSet 直通
  impl_tier: default
  language: R
  modality: scRNA-seq
  source_paper: pmc13788201
  entrypoint: code/monocle2_ddrtree_trajectory.R:run_monocle2_ddrtree_trajectory
  dependencies:
  - monocle
  - DDRTree
  - VGAM
  - Biobase
  - BiocGenerics
  - igraph
  - Matrix
  verification: verification/monocle2-ddrtree-trajectory.json
- id: monocle3-principal-graph
  title: Monocle3 主图学习与显式定根
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-cai-brca-stromal
  entrypoint: code/monocle3_principal_graph.R:run_monocle3_principal_graph
  dependencies:
  - monocle3
  - Matrix
  - SingleCellExperiment
  - igraph
  verification: verification/monocle3-principal-graph.json
- id: slingshot-principal-curves
  title: 原生 Slingshot MST 最小生成树与同步主曲线拟时序推断
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-wang-arthritis-cnbp
  entrypoint: code/slingshot_principal_curves.R:run_slingshot_principal_curves
  dependencies:
  - slingshot
  - SingleCellExperiment
  - stats
  verification: verification/slingshot-principal-curves.json
keywords:
- Slingshot
- pseudotime
- lineage
- Monocle
- PAGA
- 轨迹
- SCP
- CytoTRACE2
- destiny
- sctour
- torch
- scanpy
- 细胞速率
- 细胞速度
- 向量场
- 发育潜能
- 干性
- DiffusionMap
- DPT
- VECTOR
- VAE
- Neural ODE
- 拟时序
- 分化轨迹
figure_relations:
- figure: templates/scrna-celltype-umap
  compatibility: adaptable
  reason: 轨迹分组/lineage 标签可作为 UMAP 着色变量；现有模板不画 lineage 曲线。
  prerequisites:
  - UMAP 坐标与 group 来自同一对象；cell_id 一致。
  - group 为 cluster/lineage 分组；group_levels 由课题给出。
  adaptation: 导出 render-umap-groups.csv（group=cluster/lineage）；曲线需另建模板。
  evidence:
  - methods/trajectory-inference.md#输出
  - templates/scrna-celltype-umap/spec.json
  - templates/scrna-celltype-umap/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
- figure: templates/scrna-feature-umap-grid
  compatibility: adaptable
  reason: pseudotime 可作为 feature 长表画在 UMAP 上；模板不拟合轨迹。
  prerequisites:
  - 值与 UMAP 坐标来自同一细胞集合；cell_id 一致。
  - value 的含义/单位明确；无 NA。
  adaptation: 导出 render-umap-feature-long.csv（feature=pseudotime, value=Lineage1）。
  evidence:
  - methods/trajectory-inference.md#输出
  - templates/scrna-feature-umap-grid/spec.json
  - templates/scrna-feature-umap-grid/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
next_steps:
- direction: 方向 1：拟时序动态特征基因识别与热图
  when: 沿推断 pseudotime 拟合 GAM 平滑曲线，筛选分支分化关键动态表达基因时
  analysis_templates:
  - methods/dynamic-feature-analysis
  intermediate_interface: pseudotime-trajectory-table
  viz_templates:
  - templates/dual-scale-pathway-comp-heatmap
  - templates/scrna-feature-umap-grid
  - templates/monocle2-ddrtree-pseudotime-ridges
- direction: 方向 2：RNA 速率方向性交叉验证
  when: 拥有 spliced/unspliced 计数层，需要独立检验拟时序起止方向合理性时
  analysis_templates:
  - methods/rna-velocity
  intermediate_interface: pseudotime-trajectory-table
  viz_templates:
  - templates/scrna-celltype-umap
- direction: 方向 3：分支关键基因进入候选标志物与临床预后筛选
  when: 提取特定终末或分支转换状态的核心基因进入生存建模或机器学习特征筛选时
  analysis_templates:
  - methods/survival-prognosis-analysis
  - methods/shap-explanation
  intermediate_interface: candidate-biomarker-list
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/borderless-violin-pointrange
- direction: 方向 4：分化终末亚群与微环境细胞通讯互作演化
  when: 对比轨迹起点与终末分化状态亚群对外信号发送/接收网络的切换时
  analysis_templates:
  - methods/cell-cell-communication
  intermediate_interface: cellchat-lr-table
  viz_templates:
  - templates/cellchat-circos-multi
data_domains:
- single-cell
---
# 拟时序与轨迹推断

<!-- facts:start -->
- 来源：https://github.com/zhanghao-njmu/scp（b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0）
- 许可证：GPL-3
- 引用：SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)
- 标签：单细胞分析
- 分析用途：轨迹与动态分析
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/diffusionmap-loess-bifurcation-trajectory|DiffusionMap 单双联拟时序与分岔平滑轨迹图]]（ready） · [[templates/gam-pseudotime-gene-curves|GAM 拟时序多基因平滑预测曲线分面图]]（ready） · [[templates/monocle2-ddrtree-pseudotime-ridges|DDRTree 拟时序分支轨迹与亚群密度山脊组合图]]（ready） · [[templates/monocle3-umap-pseudotime|Monocle3 UMAP 连续 PiYG 拟时序映射图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]（ready）
- 代码模板：[methods/trajectory-inference/code/cytotrace2_potency.R](/files/wiki/methods/trajectory-inference/code/cytotrace2_potency.R) · [methods/trajectory-inference/code/cytotrace2_potency_python.py](/files/wiki/methods/trajectory-inference/code/cytotrace2_potency_python.py) · [methods/trajectory-inference/code/destiny_diffusionmap.R](/files/wiki/methods/trajectory-inference/code/destiny_diffusionmap.R) · [methods/trajectory-inference/code/monocle2_ddrtree_trajectory.R](/files/wiki/methods/trajectory-inference/code/monocle2_ddrtree_trajectory.R) · [methods/trajectory-inference/code/monocle3_principal_graph.R](/files/wiki/methods/trajectory-inference/code/monocle3_principal_graph.R) · [methods/trajectory-inference/code/sctour_vae_ode.py](/files/wiki/methods/trajectory-inference/code/sctour_vae_ode.py) · [methods/trajectory-inference/code/slingshot_principal_curves.R](/files/wiki/methods/trajectory-inference/code/slingshot_principal_curves.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：拟时序动态特征基因识别与热图**（触发条件：沿推断 pseudotime 拟合 GAM 平滑曲线，筛选分支分化关键动态表达基因时；中间表：pseudotime-trajectory-table；分析模版：methods/dynamic-feature-analysis；可视化模版：templates/dual-scale-pathway-comp-heatmap、templates/scrna-feature-umap-grid、templates/monocle2-ddrtree-pseudotime-ridges）
  - **方向 2：RNA 速率方向性交叉验证**（触发条件：拥有 spliced/unspliced 计数层，需要独立检验拟时序起止方向合理性时；中间表：pseudotime-trajectory-table；分析模版：methods/rna-velocity；可视化模版：templates/scrna-celltype-umap）
  - **方向 3：分支关键基因进入候选标志物与临床预后筛选**（触发条件：提取特定终末或分支转换状态的核心基因进入生存建模或机器学习特征筛选时；中间表：candidate-biomarker-list；分析模版：methods/survival-prognosis-analysis、methods/shap-explanation；可视化模版：templates/km-paired-topbox-survminer、templates/borderless-violin-pointrange）
  - **方向 4：分化终末亚群与微环境细胞通讯互作演化**（触发条件：对比轨迹起点与终末分化状态亚群对外信号发送/接收网络的切换时；中间表：cellchat-lr-table；分析模版：methods/cell-cell-communication；可视化模版：templates/cellchat-circos-multi）

- 方法配图关系（语义审查）：
  - [[templates/scrna-celltype-umap|单细胞细胞类型 UMAP（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：轨迹分组/lineage 标签可作为 UMAP 着色变量；现有模板不画 lineage 曲线。；前提：UMAP 坐标与 group 来自同一对象；cell_id 一致。；group 为 cluster/lineage 分组；group_levels 由课题给出。；适配：导出 render-umap-groups.csv（group=cluster/lineage）；曲线需另建模板。
    - 关系证据：methods/trajectory-inference.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[templates/scrna-feature-umap-grid|标志基因表达 UMAP 网格（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：pseudotime 可作为 feature 长表画在 UMAP 上；模板不拟合轨迹。；前提：值与 UMAP 坐标来自同一细胞集合；cell_id 一致。；value 的含义/单位明确；无 NA。；适配：导出 render-umap-feature-long.csv（feature=pseudotime, value=Lineage1）。
    - 关系证据：methods/trajectory-inference.md#输出；templates/scrna-feature-umap-grid/spec.json；templates/scrna-feature-umap-grid/verify/verify.json；运行证据：无
<!-- facts:end -->

## 用途

在细胞群之间建立有序轨迹，给每个细胞一个 lineage 上的 pseudotime 和分支标签，用于描述分化、激活或损伤修复等连续过程。输出是模型推断的顺序，不是采样时间。

## 原理与选择

Slingshot 在嵌入空间对 cluster 建最小生成树，再拟合 lineage 曲线；Monocle2/3、PAGA、Palantir、WOT 等是其他实现，假设和输入不同。SCP `RunSlingshot` 封装 slingshot，需指定 `group.by`、`reduction`、`dims` 和可选起点/终点。轨迹方向依赖起点和 cluster 结构，换嵌入/分辨率可能改变结论。



## 来源与实现选择

| 策略 / 实现 | 原始来源 | 输入与目标 | 本库状态 |
|---|---|---|---|
| SCP `RunSlingshot` | ；`SCP-local/R/SCP-analysis.R` | 嵌入 + cluster + 起点/终点；lineage/pseudotime | 已封装并 verified（80 细胞，CellType 分组） |
| Monocle2 / Monocle3 / PAGA / Palantir / WOT | 同上 | 不同轨迹模型与输入 | Monocle2/3 已从固定源码提取核心与 Seurat 适配入口，本机缺包 `not_run`；PAGA/Palantir/WOT 未实现。不能与 Slingshot 互换 |
| Diffusion Map + Slingshot 组合参考 | ；`code/04_trajectory_pseudotime.R` | 降维流形 + 拟时序 + 模块得分 | 已在工作流中跑通并对接可切换模板 |
| 青光眼课题 | `source/` 中未发现独立轨迹脚本 | — | 不声称有独立课题实现 |
## 适用

- 有连续过程假设、相对稳定的嵌入和 cluster，且 cluster 能覆盖轨迹上的状态。
- 起点/终点有生物学依据或明确说明是探索性选择。
- 用于生成 pseudotime 供动态特征分析，而不是单独证明分化方向。

## 不适用

- 离散细胞类型、没有连续过程假设，或 cluster 主要由批次/技术因素驱动。
- 把 pseudotime 当真实时间、把 lineage 当因果谱系；没有谱系追踪时不能证明祖先关系。
- 只选一个起点/嵌入报告结果，不做敏感性分析。

## 输入

Slingshot 入口：Seurat 对象、`group.by` cluster 列、`reduction`（如 UMAP/PCA）、`dims`、可选 `start`/`end`。Monocle2/3 分析核心：表达矩阵/counts + 细胞元数据；Monocle2 还要 features 和最终 `root_state`，Monocle3 还要已有的、与细胞顺序一致的 UMAP/嵌入、`use_partition` 和 `root_pr_nodes`/`root_cells`；Seurat 适配入口在课题中从 Seurat 提取这些输入。每个细胞一行 pseudotime；cluster/State、嵌入和根必须同源。

## 怎么做

1. 先确定轨迹假设和 cluster 分辨率；检查嵌入是否被批次主导。
2. 指定起点/终点（或有依据地探索），运行 Slingshot；保留 lineage 曲线和 BranchID。
3. 检查 pseudotime 与关键 marker 的单调性、lineage 是否覆盖预期状态；换嵌入/分辨率做敏感性分析。
4. 轨迹结果再交给动态特征分析；不要用 pseudotime 反向证明 cluster 注释正确。
5. Monocle2/3 已提取分析核心和 Seurat 适配入口；绘图函数未注册为分析实现，不计入 verified/推荐门槛。本机缺 `monocle`/`monocle3`，保持精确 `not_run`。PAGA 等分支未实现。不能因 Slingshot 通过就声称支持其他轨迹模型。

## 代码

本目录是所选分支的最小调用闭包：复制 `code/`（以及 `runtime.json` 列出的资源）即可在课题环境运行，不再需要完整 `SCP-local`。`bundle` 参数仅为兼容旧调用而接受，函数不会读取；必要/可选依赖、复制清单和独立性证据见 `runtime.json` 与 `verification/*-portability.json`。

入口 `methods/trajectory-inference/code/analysis.R:run_trajectory_inference(srt, bundle = NULL, parameters)`，封装 SCP `RunSlingshot`。2026-10-23 在 `pancreas_sub` 80 细胞、CellType 分组、UMAP 1:2 上实际调用；封装与上游 `Lineage1`、`BranchID` 一致。scope 仅软件调用，起点和 cluster 结构是示例，不代表真实轨迹。

Monocle2/Monocle3 已从固定版本 SCP 原函数 `RunMonocle2`/`RunMonocle3` 拆分并提取，未新写轨迹算法：`code/monocle2_core.R`/`monocle3_core.R` 是分析核心（counts/表达矩阵 + 元数据，不依赖 Seurat 或绘图），`code/monocle2.R`/`monocle3.R` 是 Seurat 适配入口（提取 counts/嵌入、写回 State/Pseudotime）。核心保留原来的两步排序：第一次按原版无根状态参数（`root_state=NULL`）做初步排序并产生 State，第二次才用调用者显式给出的 `root_state` 做最终定根；最终根不得通过 `select.list` 或静默猜测。初步排序的随机性/seed 保留，不能把初步图当作作者最终生物学根选择。Monocle3 核心要求已有的、与细胞顺序一致的 UMAP/嵌入，不自行补降维。绘图不注册为本页分析实现；需要时在课题中使用 Monocle 官方绘图或已有技术资料，不把绘图通过当作轨迹分析通过。本机缺 `monocle`/`monocle3`，独立复制后的新进程在包检查处准确 `not_run`；PAGA 等未入库分支仍未运行。

## 输出

Slingshot：Seurat metadata 增加 `Lineage1`（pseudotime）和 `BranchID`，`result@tools` 保存曲线。Monocle2/3 core：返回 `cds`、`State`、`Pseudotime` 和嵌入；Seurat 适配入口再写回 `Monocle2/3_State`、`Monocle2/3_Pseudotime` 等 metadata 和 tools。可导出 `cell_id, pseudotime, branch/state, umap_1, umap_2` 供模板；不同实现的列名和对象不同，本页不强制 CSV，也不把 CDS 输出冒充标准表。

## 知识关联检查

2026-10-23 检查了 UMAP 分组、特征 UMAP 和分组小提琴模板。cluster/lineage 可着色 UMAP，pseudotime 可作 feature 或分组分布；均为 adaptable。2026-11-19 更新：已补充专用轨迹模板 （default，含 Diffusion Map/Slingshot 轨迹箭头与多模块叠色）与 （variant，分支动态基因曲线网格），均登记为 adaptable。动态特征分析见 [[methods/dynamic-feature-analysis]]。

复用分组小提琴模板时，当前 spec 要求同时提供 [[interfaces/render-grouped-values]] 与 [[interfaces/render-group-summaries]]。摘要表的均值、SD、p 标签及标注位置须由课题上游明确提供，并核对同源数据、分组及推断层级；本方法不自动生成这些统计或补值。缺少合法摘要时，当前模板不能直接调用；关系仍为 adaptable，未验证真实课题分析到绘图。


### scop 候选来源（未运行）

另有 ：`RunSlingshot`、`RunMonocle2`、`RunMonocle3`、`RunPAGA`、`RunPalantir`、`RunCellRank`、`RunWOT`。拟时序、命运概率、RNA 速度和 WOT 的真实时间输运分别记录；不按 README 章节标题将它们视为同一种算法。 本机尚未执行，不继承本页 SCP/其他实现的验证；未修改本页实现或统计逻辑。

## 使用记录

2026-10-23：在隔离 R 环境用 `pancreas_sub` 80 细胞实际运行 Slingshot 并与上游比较；未做真实轨迹方向论证。

## 本机组学课题来源增量（2026-11-02）

SCP RunMonocle2 与原生 monocle 的新来源配置；不是已验证 Slingshot 分支的复用证据。 来源清单见 [[methods/uc-ptm-source-catalog]]、[[methods/asthma-lactylation-source-catalog]]；具体实现与原始路径对照见 [[methods/local-omics-analysis-guide]]，图形调用见 [[methods/local-omics-visualization-guide]]。本段只补知识与来源，不更改现有实现、运行/独立性收据、状态或作者确认。

<!-- user:start -->
<!-- user:end -->

\n


## 乳腺癌基质复刻方法与复用边界

Monocle3 从带细胞 ID 的表达矩阵、UMAP 和可解释的起始群学习主图，保留原生 CDS。用来源谱系提供 `branch_state`，测得 `umap_1/2` 映射 `dim1/2`。


## 泛关节炎 CNBP 复刻方法与复用边界（`slingshot-principal-curves`）

`code/slingshot_principal_curves.R:run_slingshot_principal_curves` 封装原生 `slingshot::slingshot`（最小生成树 MST + 同步主曲线），与 Monocle2/3、CytoTRACE2 在同一轨迹家族互补；强制显式提供连续谱系内 `start_clus` 并回传 `PseudotimeOrdering` 原生 `.rds` 对象（遵循铁律 5 计算-绘图直通），默认 `approx_points = 150L`。


## Python 全基因 CytoTRACE2 跨语言变体（`cytotrace2-potency-python`）

`code/cytotrace2_potency_python.py:run_cytotrace2_potency_python` 封装原生 Python `cytotrace2_py` 引擎，保留全基因输入（零基因截断）、显式校验物种（`human` / `mouse`）与可选细胞注释键对齐，单线程确定性推理并输出完整 `params_used` 收据，与 R 端 `cytotrace2-potency` 形成同模型跨语言互补。
