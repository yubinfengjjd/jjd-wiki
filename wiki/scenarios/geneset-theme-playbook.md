---
type: scenario
id: geneset-theme-playbook
title: 特定修饰与主题基因集挖掘决策树（Playbook）
picks:
- id: methods/gene-set-scoring
  note: Step 1-2：多算法（AUCell/UCell/ssGSEA/AddModuleScore）基因集活性打分
- id: templates/borderless-violin-pointrange
  note: 分组/亚群主题打分小提琴箱线图（L2）
- id: templates/cellchat-circos-multi
  note: 高/低活性亚群 CellChat 通讯差异
tags:
- single-cell
- transcriptomics
- multi-omics
keywords:
- 乳酸化
- PTM 修饰
- 铁死亡
- 代谢主题
- AUCell
- UCell
- ssGSEA
- irGSEA
- 高低活亚群
summary: 面向乳酸化、泛素化/乙酰化等 PTM 修饰、铁死亡及代谢主题基因集的专病挖掘决策树：从基因集定义、多算法打分到单细胞高活亚群深挖与 Bulk 分子分型闭环。
steps:
- id: theme-step-1-define
  step: 1
  title: 主题基因集收集与跨物种基因名校验
  when: 从 MSigDB、KEGG 或文献整理乳酸化/PTM/铁死亡主题基因集并核对物种符号时
  inputs: []
  outputs:
  - pathway-score-table
  templates:
  - methods/gene-set-enrichment
  next_steps:
  - theme-step-2-score
  preconditions:
  - 必须先核对物种基因符号规范（人全大写 vs 鼠首字母大写）与表达矩阵实际检出率，剔除检出率极低的无效主题基因
  - 须明确区分转录组基因集代理打分（如糖酵解/HIF-1/乳酸代谢 GMT）与蛋白翻译后修饰（PTM）或代谢通量直接实测，严禁将基因集得分表述为蛋白修饰水平实测
- id: theme-step-2-score
  step: 2
  title: 多算法基因集活性打分与交叉印证
  method_id: gene-set-scoring
  when: 用 AUCell、UCell、ssGSEA、AddModuleScore 同时计算细胞/样本活性并做一致性检验时
  inputs:
  - scrna-annotated-cells
  outputs:
  - pathway-score-table
  interface: pathway-score-table
  templates:
  - methods/gene-set-scoring
  - templates/borderless-violin-pointrange
  next_steps:
  - theme-step-3-sc-deepdive
  - theme-step-4-bulk-subtyping
  preconditions:
  - AUCell、UCell、ssGSEA 与 AddModuleScore 原始得分量纲不同，跨算法整合前必须各自标准化或使用 RRA 秩聚合，禁止直接混轴取均值
- id: theme-step-3-sc-deepdive
  step: 3
  title: 单细胞高活 vs 低活亚群划分与机制深挖
  method_id: differential-expression
  when: 锁定主题得分最高的核心细胞类型，按中位数/四分位数划分为 High vs Low 组探索通讯与轨迹时
  inputs:
  - pathway-score-table
  outputs:
  - deg-result-table
  interface: deg-result-table
  templates:
  - methods/differential-expression
  - methods/coexpression-ppi-network
  - methods/molecular-subtyping-clustering
  - templates/cellchat-circos-multi
  - methods/trajectory-inference
  next_steps:
  - theme-step-4-bulk-subtyping
  preconditions:
  - 按中位数/四分位数划分 High vs Low 亚群后须核查供体分布，防止单一供体主导高活组造成伪重复差异
  - 若在靶亚群内执行单细胞代谢共识分型（`consensus-cluster-pcoa-permanova`）须显式传 `analysis_unit="cell"`（该参数专属该共识聚类函数），自生成簇严禁输出有效 PERMANOVA P 值，仅报 PAC、排序与描述性 R²；单细胞 `hdWGCNA` metacell 同样不得冒充独立患者级统计推断
- id: theme-step-4-bulk-subtyping
  step: 4
  title: Bulk 队列主题分子分型与临床预后闭环
  method_id: shap-explanation
  when: 将单细胞高活亚群标志基因映射至 Bulk 队列做共识聚类分型、预后模型与免疫特征对比时
  inputs:
  - pathway-score-table
  outputs:
  - model-prediction-shap
  interface: model-prediction-shap
  templates:
  - methods/molecular-subtyping-clustering
  - methods/binary-ml-benchmark
  - templates/km-paired-topbox-survminer
  - methods/immune-infiltration-tme
  next_steps: []
  preconditions:
  - Bulk 共识分型与下游风险模型训练必须严格锁定训练集与外部验证集边界并先核实跨队列供体互斥，防止折外信息泄漏（严禁在训练/外部验证划分前合并执行 ComBat，输入键互斥不等于供体互斥）
  - 候选标志基因数 <= 12 时可选用 `gmm-lr-subset-benchmark` 做单层 CV 探索性子集排名（锁定 `pROC direction="<"` + 双报全量/折内 EPV + 原生 `mclust` GMM 动态选簇；OOF 仅作选优且不输出泛化 CI，估计无偏泛化性能须置入外层嵌套 CV 并核验独立供体）
---
# 特定修饰与主题基因集挖掘决策树（Playbook）

## 什么时候用

- 围绕特定生物学主题（如 **乳酸化 Lactylation**、**20 种蛋白质翻译后修饰 PTM**、**铁死亡/铜死亡**、**糖酵解/脂代谢**）开展单细胞 + Bulk 机制挖掘。
- 避免只用单一打分算法导致争议，强调多算法相互印证与“高活亚群 → 通讯/轨迹 → Bulk 分子分型”的因果链构建。

## 首选组合

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[methods/gene-set-scoring|基因集与通路签名打分]] | L2 | ready · 可用 | Step 1-2：多算法（AUCell/UCell/ssGSEA/AddModuleScore）基因集活性打分 |
| [[templates/borderless-violin-pointrange|无描边纯色小提琴与内嵌点须均值标准差图（顶标注中位数）]] | L2 | ready · 可用 | 分组/亚群主题打分小提琴箱线图（L2） |
| [[templates/cellchat-circos-multi|细胞通讯多轨环形图（配受体互作+表达热图+柱状轨）]] | L2 | ready · 可用 | 高/低活性亚群 CellChat 通讯差异 |
<!-- facts:end -->

## 步进决策树（走一步看一步）

| 阶段 | 核心问题 | 操作与判断依据 | 标准中间表 | 推荐模版与配方 |
|---|---|---|---|---|
| **Step 1** | 基因集可靠吗？ | 明确物种映射（人/鼠大小写）与基因集覆盖度 | — |  · [[methods/gene-set-enrichment]] |
| **Step 2** | 哪个细胞/分组活性最高？ | 联合 AUCell / UCell / ssGSEA 多算法打分，规避单算法偏差 | `pathway-score-table` | [[methods/gene-set-scoring]]  · [[templates/borderless-violin-pointrange]] · [[templates/borderless-violin-pointrange]] |
| **Step 3** | 高活亚群有什么生物学行为？ | 在靶细胞内划分 High/Low 组，做 DEG、拟时序与 CellChat 通讯差异 | `deg-result-table` / `cellchat-lr-table` |   · [[methods/trajectory-inference]] |
| **Step 4** | 能否区分患者临床亚型与预后？ | 提取核心修饰基因在 Bulk 做共识分型、KM 预后与免疫浸润 | `model-prediction-shap` |  · [[templates/km-paired-topbox-survminer]] ·  |

## 注意

- `AUCell`、`UCell` 与 `ssGSEA` 的原始得分量纲完全不同，绘图对比多算法时需先各自做 Z-score 标准化或统一用 RRA 综合排名，不可混在同一个未经归一化的纵轴直接取均值。
- **实操课题走线**：[[projects/2026-asthma-lactylation-scrna|哮喘单细胞与 Bulk 多队列乳酸代谢相关基因集、共识分型与机器学习诊断挖掘]]（历史跨数据集探索性比较，来源存在受试者重叠；新变体 `consensus-cluster-pcoa-permanova` 与 `gmm-lr-subset-benchmark` 仅作非独立工程回放与规范验证，不估计泛化性能）。

<!-- user:start -->
<!-- user:end -->
