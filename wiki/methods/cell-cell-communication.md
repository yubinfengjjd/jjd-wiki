---
type: method
id: cell-cell-communication
title: 细胞通讯与配受体网络分析
status: ready
tags:
- single-cell
- transcriptomics
data_domains:
- single-cell
- spatial-omics
inputs:
- scrna-annotated-cells
outputs:
- cellchat-lr-table
- celltype-gene-expression
- celltype-interaction-count-matrix
render_bridges: []
source:
  kind: written
license: none
cite:
- Jin S, et al. Inference and analysis of cell-cell communication using CellChat.
  Nature Communications, 2021.
- 'Efremova M, et al. CellPhoneDB: inferring cell-cell communication from combined
  expression of multi-subunit ligand-receptor complexes. Nature Protocols, 2020.'
- 'Browaeys R, et al. NicheNet: modeling intercellular communication by linking ligands
  to target genes. Nature Methods, 2020.'
favorite: false
method_kind: analysis
purposes:
- 细胞通讯与微环境
summary: 基于已注释单细胞或空间转录组推断细胞亚群间配体-受体互作概率、信号通路层级强度及发送/接收角色；已封装原生 R CellChat 2.2 通讯网络与
  Python CellPhoneDB 风格置换检验互作推断（3 套已验证 R/Python 实现）。
data_contract:
  input: 已注释的单细胞 Seurat/AnnData 或空间转录组对象（scrna-annotated-cells），含标准化表达矩阵与明确的 cell_type
    分组；或标准配受体通讯表（source, target, ligand, receptor, pathway_name, prob, pval）。
  output: cellchat-lr-table（source, target, ligand, receptor, pathway_name, prob,
    pval, group）与 celltype-gene-expression（gene, cell_type, expression, role）。
implementations:
- id: cellchat-lr-inference
  title: CellChat 配受体通讯概率聚合、通路排序与 Sender-Receiver 互作矩阵构建
  impl_tier: default
  language: R
  modality: scRNA-seq
  source_paper: 2026-cai-stromal-tme
  entrypoint: code/cellchat_lr_inference.R:run_cellchat_lr_inference
  dependencies:
  - stats
  - utils
  verification: verification/cellchat-lr-inference.json
- id: cellchat-seurat-inference
  title: 原生 CellChat v2 单细胞配受体通讯概率端到端推断
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/cellchat_seurat_inference.R:run_cellchat_inference
  dependencies:
  - CellChat
  - Matrix
  verification: verification/cellchat-seurat-inference.json
- id: cellphonedb-perm-lr
  title: CellPhoneDB 风格置换检验配受体通讯显著性推断
  impl_tier: variant
  language: Python
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/cellphonedb_perm_lr.py:run_cellphonedb_perm_lr
  dependencies:
  - numpy
  - pandas
  verification: verification/cellphonedb-perm-lr.json
- id: cellphonedb-v5-full-perm
  title: CellPhoneDB v5 原生统计置换
  impl_tier: variant
  language: Python
  modality: scRNA-seq
  source_paper: 2026-cai-brca-stromal
  entrypoint: code/cellphonedb_v5_full_perm.py:run_cellphonedb_v5_full_perm
  dependencies:
  - cellphonedb
  - pandas
  verification: verification/cellphonedb-v5-full-perm.json
keywords:
- CellChat
- CellPhoneDB
- NicheNet
- ligand-receptor
- cell-cell communication
- paracrine signaling
- 细胞通讯
- 配受体网络
- 配受体
- 细胞间通讯
- SEMA3
- 置换检验
figure_relations:
- figure: templates/cellchat-circos-multi
  compatibility: direct
  reason: 方法输出的 cellchat-lr-table 与 celltype-gene-expression 直接对应多轨环形图模板接口契约；模板仅负责多轨渲染，不重算通讯概率或置换检验。
  prerequisites:
  - source、target 与 cell_type 标签跨表一致；建议按 prob 与 pval 筛选核心显著通路后控制基因总数。
  - 多条件比较须显式保留 group 列，不能将未分层的合并强度直接等同于组间统计差异。
  adaptation: ''
  evidence:
  - methods/cell-cell-communication.md#输出
  - templates/cellchat-circos-multi/spec.json
  - templates/cellchat-circos-multi/verify/verify.json
  - interfaces/cellchat-lr-table.md
  - interfaces/celltype-gene-expression.md
  verification:
    state: not_run
    scope: 仅核对 cellchat-lr-table 与 celltype-gene-expression 接口契约及模板 spec.json，尚未执行真实分析→出图端到端联调。
    evidence: []
next_steps:
- direction: 方向 1：细胞通讯多轨环形图与配受体弦图可视化
  when: 已筛选显著配受体通路并整理各亚群配受体标准化表达，准备展示整体通讯网络与表达热图轨时
  analysis_templates:
  - templates/cellchat-circos-multi
  intermediate_interface: cellchat-lr-table
  viz_templates:
  - templates/cellchat-circos-multi
  - templates/cellchat-zero-collision-circle
- direction: 方向 2：接收方亚群下游差异表达与通路响应验证
  when: 识别出关键配受体信号轴后，检验接收方细胞亚群内下游靶基因或通路是否发生同步差异改变时
  analysis_templates:
  - methods/differential-expression
  - methods/gene-set-enrichment
  intermediate_interface: deg-result-table
  viz_templates:
  - templates/libra-deltapct-volcano
  - templates/seurat-faceted-multibox-dotplot
- direction: 方向 3：关键信号轴与拟时序或 Bulk 免疫微环境/预后验证
  when: 追踪通讯信号沿细胞分化轨迹的动态变化，或将核心配受体基因投射到 Bulk 临床队列评估免疫浸润与生存预后时
  analysis_templates:
  - methods/trajectory-inference
  - methods/immune-infiltration-tme
  - methods/survival-prognosis-analysis
  intermediate_interface: candidate-biomarker-list
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
---
# 细胞通讯与配受体网络分析

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Jin S, et al. Inference and analysis of cell-cell communication using CellChat. Nature Communications, 2021.；Efremova M, et al. CellPhoneDB: inferring cell-cell communication from combined expression of multi-subunit ligand-receptor complexes. Nature Protocols, 2020.；Browaeys R, et al. NicheNet: modeling intercellular communication by linking ligands to target genes. Nature Methods, 2020.
- 标签：single-cell、transcriptomics
- 分析用途：细胞通讯与微环境
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/cellchat-lr-table|细胞通讯配受体互作表]] · [[interfaces/celltype-gene-expression|细胞类型×基因平均表达表]] · [[interfaces/celltype-interaction-count-matrix|细胞类型成对互作计数矩阵长表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/cellchat-circos-multi|细胞通讯多轨环形图（配受体互作+表达热图+柱状轨）]]（ready） · [[templates/cellchat-dense-fanspread-circle|高密度全 TME 定向 CellChat 分层扇形箭头零碰撞环形网络图]]（ready） · [[templates/cellchat-dual-cohort-highlight-bubble|跨双队列配受体通讯概率对比气泡图（支持双色标高亮）]]（ready） · [[templates/cellchat-single-prgn-bottomleft-bubble|单队列 PRGn 黑描边 CellChat 气泡图（左下双列同源尺寸）]]（ready） · [[templates/cellchat-zero-collision-circle|细胞通讯零碰撞定向圆环网络图（计数与权重双模式）]]（ready） · [[templates/cellphonedb-marginal-bar-heatmap|细胞通讯成对互作计数热图与边缘总计柱图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/cell-cell-communication/code/cellchat_lr_inference.R](/files/wiki/methods/cell-cell-communication/code/cellchat_lr_inference.R) · [methods/cell-cell-communication/code/cellchat_seurat_inference.R](/files/wiki/methods/cell-cell-communication/code/cellchat_seurat_inference.R) · [methods/cell-cell-communication/code/cellphonedb_perm_lr.py](/files/wiki/methods/cell-cell-communication/code/cellphonedb_perm_lr.py) · [methods/cell-cell-communication/code/cellphonedb_v5_full_perm.py](/files/wiki/methods/cell-cell-communication/code/cellphonedb_v5_full_perm.py)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：细胞通讯多轨环形图与配受体弦图可视化**（触发条件：已筛选显著配受体通路并整理各亚群配受体标准化表达，准备展示整体通讯网络与表达热图轨时；中间表：cellchat-lr-table；分析模版：templates/cellchat-circos-multi；可视化模版：templates/cellchat-circos-multi、templates/cellchat-zero-collision-circle）
  - **方向 2：接收方亚群下游差异表达与通路响应验证**（触发条件：识别出关键配受体信号轴后，检验接收方细胞亚群内下游靶基因或通路是否发生同步差异改变时；中间表：deg-result-table；分析模版：methods/differential-expression、methods/gene-set-enrichment；可视化模版：templates/libra-deltapct-volcano、templates/seurat-faceted-multibox-dotplot）
  - **方向 3：关键信号轴与拟时序或 Bulk 免疫微环境/预后验证**（触发条件：追踪通讯信号沿细胞分化轨迹的动态变化，或将核心配受体基因投射到 Bulk 临床队列评估免疫浸润与生存预后时；中间表：candidate-biomarker-list；分析模版：methods/trajectory-inference、methods/immune-infiltration-tme、methods/survival-prognosis-analysis；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）

- 方法配图关系（语义审查）：
  - [[templates/cellchat-circos-multi|细胞通讯多轨环形图（配受体互作+表达热图+柱状轨）]]（ready）：直接可接（direct）；调用验证：not_run；范围：仅核对 cellchat-lr-table 与 celltype-gene-expression 接口契约及模板 spec.json，尚未执行真实分析→出图端到端联调。
    - 依据：方法输出的 cellchat-lr-table 与 celltype-gene-expression 直接对应多轨环形图模板接口契约；模板仅负责多轨渲染，不重算通讯概率或置换检验。；前提：source、target 与 cell_type 标签跨表一致；建议按 prob 与 pval 筛选核心显著通路后控制基因总数。；多条件比较须显式保留 group 列，不能将未分层的合并强度直接等同于组间统计差异。；适配：无格式适配声明
    - 关系证据：methods/cell-cell-communication.md#输出；templates/cellchat-circos-multi/spec.json；templates/cellchat-circos-multi/verify/verify.json；interfaces/cellchat-lr-table.md；interfaces/celltype-gene-expression.md；运行证据：无
<!-- facts:end -->

## 用途

基于已注释的单细胞转录组（scRNA-seq）或空间转录组数据，结合先验配体-受体（L-R）复合物及辅助因子数据库，推断细胞亚群之间的旁分泌、自分泌与接触式信号通讯强度，并识别疾病与对照组之间发生重塑的核心信号通路。

## 适用

- 已完成质量控制、批次校正与细胞类型注释的单细胞或空间转录组表达矩阵，且目标亚群细胞数量充足。
- 物种、基因符号（Human / Mouse）与所选配受体数据库（如 CellChatDB、CellPhoneDB）严格匹配。
- 比较不同生理或病理条件（如疾病 vs 对照）时，各条件均具备对应细胞亚群或已明确缺失亚群的处理规则。

## 不适用

- 未完成稳定细胞注释或仅含极少细胞（如单亚群 <10 细胞）时强行估算通讯概率。
- 把 mRNA 水平的共表达互作推断直接等同于物理蛋白结合、空间真实邻接或因果调控证据（尤须结合空间坐标或功能实验验证）。
- 混用不同物种基因标识或将细胞级置换检验 p 值误当患者样本级独立显著性结论。

## 输入

读取标准输入接口 [[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]（或空间转录组等价注释对象），需包含标准化表达矩阵（log-normalized counts）、明确的 `cell_type` 分组列及实验条件 `group`（多组比较时）。

## 怎么做

1. **统一物种与数据库**：根据研究物种加载对应 CellChatDB / CellPhoneDB 数据库，筛选表达矩阵中可匹配的配受体及辅助亚基基因。
2. **识别过表达配受体与互作概率**：按亚群计算配体、受体的平均/截尾表达量及过表达检验，进而估算每对发送者（`source`）→ 接收者（`target`）的互作概率 `prob` 与置换检验 `pval`。
3. **聚合通路层级与多组比较**：将配受体对汇总至 `pathway_name` 层级；若有多个 `group`（如 Normal vs Disease），须先保持细胞类型词表对齐再分别推断并对比差异通路。
4. **导出标准结果表**：整理显著互作记录为 `cellchat-lr-table`，并计算配受体基因在各细胞类型中的 Z-score 标准化平均表达表 `celltype-gene-expression`，供多轨环形图或其他下游分析消费。

## 代码

本目录已封装独立可运行的 R 实现（已通过 `verify-method` 实跑 Cai 2026 真实 CellChat 配受体切片并附 SHA256 收据，依赖声明见 `runtime.json`）：

- `cellchat-lr-inference`（`default`, R, scRNA-seq）：`code/cellchat_lr_inference.R:run_cellchat_lr_inference`，对显著配受体通讯边按信号通路聚合排序，构建有向 Sender-Receiver 互作计数/概率矩阵与细胞亚群收发枢纽强度表。

配套源码配方亦可参考 ，导出 CSV 后可接入 [[templates/cellchat-circos-multi|细胞通讯多轨环形图]]、 与 。

## 输出

- [[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]：含 `source`、`target`、`ligand`、`receptor`、`pathway_name`、`prob`、`pval` 及可选 `group` 列。
- [[interfaces/celltype-gene-expression|细胞类型×基因平均表达表]]：含 `gene`、`cell_type`、`expression`（如跨细胞类型的 Z-score 标准化表达）及可选 `role`（`ligand` / `receptor`）。

## 知识关联检查

已核对上游注释方法 [[methods/cell-type-annotation]] 与下游多轨可视化模板 [[templates/cellchat-circos-multi]]：模板 `spec.json` 声明读取 `cellchat-lr-table`（必需）与 `celltype-gene-expression`（可选），与本方法 `outputs` 完全对齐，故登记为 `direct`（当前 `verification.state: not_run`，尚未执行真实课题端到端分析→出图联调）。与  的区别在于后者仅展示二维计数流向而非配受体基因级网络。

## 使用记录

<!-- user:start -->
<!-- user:end -->


## 乳腺癌基质复刻方法与复用边界

CellPhoneDB v5 使用官方数据库和带细胞标签的表达矩阵，保留 p 值、均值和显著均值三张原表。互作计数按细胞群对输出，映射 `source → sender`、`target → receiver`、`count → interaction_count`。CellChat 生产默认使用 `db_categories="all", return_object=TRUE`（全库 3,233 对并返回含 `@netP` 的原生 S4）；旧 3 类子库与无对象列表返回须显式传入。`nboot`、过表达阈值、最小细胞数和 `comm_type` 都记录在 `params_used`，非法通讯均值估计量立即报错。配体均值与表达比例使用表达层数据。
