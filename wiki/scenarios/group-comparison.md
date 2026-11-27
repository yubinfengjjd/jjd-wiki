---
type: scenario
id: group-comparison
title: 组间比较
picks:
- id: recipes/figureya-162boxviolin
  note: 半小提琴 + 箱线 + 散点
- id: recipes/figureya-227boxdensity
  note: 箱线叠加密度（两组）
- id: recipes/figureya-173fancybar
  note: 含亚组的均值柱（mean ± se）
- id: templates/resampling-metric-box
  note: 箱线、散点与均值（L2）
- id: templates/pathway-stat-violin
  note: 分组小提琴含统计标注（L2）
tags:
- experimental-statistics
keywords:
- 组间比较
- 箱线图
- 小提琴图
- 柱状图
- 误差棒
- 密度
- boxplot
- violin
summary: 两组或多组连续指标的分布与差异展示：箱线、小提琴、密度、均值柱。
steps:
- id: distribution-diagnostic
  step: 1
  title: 分布形态诊断与原始数据点叠加展示
  method_id: set-intersection-and-group-stats
  when: 比较两组或多组连续指标前，需先观察原始散点、偏态分布、双峰与离群值形态时
  inputs: []
  outputs: []
  interface: render-grouped-values
  preconditions:
  - 必须先核实独立生物学重复样本量（n）与配对/独立设计：小样本（如每组 n < 10）严禁只画均值柱状图掩盖分布，必须叠加原始数据点
  - 须依据研究设计（配对/独立）、目标估计量（均值差 vs 中位数/秩次）与分布模型假设事前指定参数（如 t 检验/ANOVA）或非参数（如 Wilcoxon/Kruskal-Wallis）方法，严禁以正态性/方差齐性预检结果临时切换检验策略；误差棒定义（SD vs SE vs 95% CI）须明确统一
  templates:
  - methods/set-intersection-and-group-stats
  - templates/fy-boxviolin
  - templates/fy-boxdensity
  - templates/raincloud-box-combo
  next_steps:
  - hypothesis-testing-compare
  - subgroup-multi-factor
- id: hypothesis-testing-compare
  step: 2
  title: 组间假设检验与多重比较显著性标注
  method_id: set-intersection-and-group-stats
  when: 完成分布检查后，对两组或多组连续指标进行正式显著性检验与箱线/小提琴图呈报时
  inputs: []
  outputs: []
  interface: render-box-summaries
  preconditions:
  - ≥3 组两两比较须选用与检验模型匹配的事后成对检验（如非参数 Dunn 检验、参数 Tukey/Games-Howell），并明确多重检验校正方法（如 BH-FDR、Bonferroni/Holm），在图注写明检验名称、校正方式及各组样本量 n
  - 当观测值来自少数供体的重复细胞或空间 Spot 时，严禁将细胞数当作独立样本量做患者级组间显著性宣称
  templates:
  - templates/resampling-metric-box
  - templates/pathway-stat-violin
  - templates/stage-boxplot-jitter-sig
  - templates/checkpoint-group-boxplot
  next_steps: []
- id: subgroup-multi-factor
  step: 3
  title: 多亚组/泛癌分组均值与差异对比
  method_id: differential-expression
  when: 实验含多因素/亚组结构（如泛癌多癌种肿瘤 vs 正常）需分面或分组并列比较时
  inputs: []
  outputs:
  - subgroup-effect-table
  interface: subgroup-effect-table
  preconditions:
  - 多亚组/泛癌比较中遇到极小样本亚组（如正常对照 n < 3）时须显式标注样本数并跳过无效显著性检验
  templates:
  - templates/fy-fancybar
  - templates/fy-pancancer-boxplot-plus
  - templates/group-bar-jitter-sig
  next_steps: []
---

# 组间比较

## 什么时候用

- 比较两组或多组的一个连续变量，想同时展示原始点、分布与统计量。
- 实验分组含亚组，需要组间与亚组内比较。

## 首选组合

首选按常用顺序排列；`find` 命中本场景时这些条目排在前面。

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[recipes/figureya-162boxviolin|半小提琴箱线散点组合图]] | L1 | ready · 运行 pass | 半小提琴 + 箱线 + 散点 |
| [[recipes/figureya-227boxdensity|箱线图叠加密度分布图]] | L1 | ready · 运行 pass | 箱线叠加密度（两组） |
| [[templates/resampling-metric-box|箱线、散点与均值]] | L2 | ready · 可用 | 箱线、散点与均值（L2） |
| [[templates/pathway-stat-violin|分组小提琴图（含统计标注）]] | L2 | ready · 可用 | 分组小提琴含统计标注（L2） |
<!-- facts:end -->

## 注意

- 小样本优先展示原始点，不只画均值柱。
- SE 与 SD 的选择按期刊要求，改误差棒定义先问作者。

<!-- figureya-selection:start -->
## 样式筛选记录

2026-11-02 按作者的 FigureYa 样式筛选更新当前首选展示：原 5 项，当前展示 4 项。

被移除项退出当前首选表；原 `picks` 关系保留用于恢复和溯源，不能据历史关系重新推荐已移除样式。
<!-- figureya-selection:end -->

## 作者备注

<!-- user:start -->
<!-- user:end -->
