---
type: scenario
id: composition-flow
title: 组成与流向
picks:
- id: recipes/figureya-25sankey-update
  note: 多层分类流向桑基图
- id: recipes/figureya-196panpie
  note: 分组 × 临床分期扇形矩阵
- id: recipes/figureya-236circgroup
  note: 分型对应关系圈状热图
- id: templates/scp-flow-sankey
  note: 分组流向桑基图（L2）
- id: templates/scp-comp-ring
  note: 分组构成同心环（L2）
- id: templates/cell-prop-flow-bar
  note: 细胞比例堆叠流带（L2）
tags:
- experimental-statistics
- multi-omics
keywords:
- 组成
- 构成
- 比例
- 桑基图
- 饼图
- 流向
- 分型对应
- sankey
- pie
summary: 分类变量的构成比例、层级之间的流向与分型对应关系。
steps:
- id: proportion-quantification
  step: 1
  title: 分组构成比例汇总与堆叠/环形展示
  method_id: cell-proportion-composition
  when: 需要比较不同临床分期、处理组或组织来源下各分类/细胞亚群的构成比例时
  inputs:
  - scrna-annotated-cells
  outputs:
  - cell-proportion-stats
  interface: cell-proportion-stats
  preconditions:
  - 组成比例为闭合单纯形数据（各项之和恒为 1），单亚群比例变化会导致其余亚群被动偏移，组间统计推断须以独立生物学样本（患者/供体）而非单细胞计数作为样本量 n
  - 分类数超过 10 类时禁止使用饼图或玫瑰图，应改用堆叠条图、流带图或按主类别归并展示
  templates:
  - methods/cell-proportion-composition
  - templates/cell-prop-flow-bar
  - templates/stage-stacked-prop-bar
  - templates/scp-comp-ring
  - templates/scp-comp-pie
  next_steps:
  - enrichment-preference-test
  - multilayer-flow-mapping
- id: enrichment-preference-test
  step: 2
  title: 组织偏好（Ro/e）与样本级比例差异检验
  method_id: cell-proportion-composition
  when: 需要量化各亚群在组织/亚型中的富集偏好（Ro/e）并结合样本级箱线检验评估显著性时
  inputs:
  - cell-proportion-stats
  outputs:
  - cell-proportion-stats
  interface: cell-proportion-stats
  preconditions:
  - 基于汇总细胞数的卡方/Ro/e 易产生假阳性，必须辅以样本级比例检验（Wilcoxon/scCODA/propeller）排除单个极端样本驱动
  - 列联表期望频数 < 5 时应改用 Fisher 精确检验或合并稀疏分组
  templates:
  - methods/cell-proportion-composition
  - templates/roe-cox-heatmap
  - templates/roe-composition-tri-heatmap
  - templates/tissue-ratio-prop-combo
  - templates/cell-prop-radar
  next_steps: []
- id: multilayer-flow-mapping
  step: 3
  title: 多层分类流向与分型一致性映射（桑基图/和弦图）
  method_id: cell-proportion-composition
  when: 需要展示多套分子分型、临床分期与细胞状态之间的交叉流向与对应关系时
  inputs:
  - scrna-annotated-cells
  outputs:
  - cell-proportion-stats
  interface: render-cell-linkage
  preconditions:
  - 多层分类映射前必须确认跨层样本或细胞 ID 一一对齐，缺失标签不得静默丢弃而不说明流失比例
  templates:
  - templates/scp-flow-sankey
  - templates/scp-flow-chord
  - templates/paired-donut-slopegraph
  - templates/fy-circgroup
  next_steps: []
---

# 组成与流向

## 什么时候用

- 展示各组在分期、亚型等分类上的构成差异。
- 多层分类之间的交叉与流向。
- 不同分型方案之间的一致性。

## 首选组合

首选按常用顺序排列；`find` 命中本场景时这些条目排在前面。

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[recipes/figureya-25sankey-update|多层分类流向桑基图]] | L1 | ready · 运行 pass | 多层分类流向桑基图 |
| [[templates/scp-flow-sankey|分组流向桑基图]] | L2 | ready · 可用 | 分组流向桑基图（L2） |
| [[templates/scp-comp-ring|分组构成同心环图]] | L2 | ready · 可用 | 分组构成同心环（L2） |
| [[templates/cell-prop-flow-bar|细胞比例堆叠流带图]] | L2 | ready · 可用 | 细胞比例堆叠流带（L2） |
<!-- facts:end -->

## 注意

- 类别过多时饼图难读，考虑堆叠柱或流带图。
- 构成差异的检验（卡方、Fisher）另做并写进图注。

<!-- figureya-selection:start -->
## 样式筛选记录

2026-11-02 按作者的 FigureYa 样式筛选更新当前首选展示：原 6 项，当前展示 4 项。

被移除项退出当前首选表；原 `picks` 关系保留用于恢复和溯源，不能据历史关系重新推荐已移除样式。
<!-- figureya-selection:end -->

## 作者备注

<!-- user:start -->
<!-- user:end -->
