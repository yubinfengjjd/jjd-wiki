---
type: scenario
id: correlation
title: 相关性分析
picks:
- id: recipes/figureya-92immune-gene-update
  note: 基因 × 免疫浸润相关点图与散点
- id: recipes/figureya-228linkcor
  note: 相关热图 + 连线蝴蝶图
- id: recipes/figureya-76corrgram
  note: 多变量相关矩阵散点热图
- id: recipes/figureya-37correlationv2-update
  note: 圆形布局基因相关连线
- id: recipes/figureya-143survcor-update
  note: 相关散点叠加最佳截断四象限（重）
- id: templates/pred-density-scatter
  note: 密度散点与边缘分布（L2）
tags:
- transcriptomics
- experimental-statistics
keywords:
- 相关性
- correlation
- 相关热图
- 免疫浸润
- 共表达
- corrgram
- 散点
summary: 变量两两相关、基因与免疫浸润/通路的相关，以及相关结果的热图、连线、散点展示。
steps:
- id: pairwise-correlation-screen
  step: 1
  title: 连续变量双变量与相关矩阵检验
  method_id: set-intersection-and-group-stats
  when: 需要计算少量连续变量两两相关性、展示相关矩阵或比较分组相关系数差异时
  inputs: []
  outputs: []
  interface: render-correlation-heatmap
  preconditions:
  - 必须先检查散点线性度与离群点：非正态、偏态或含离群点时改用秩相关 Spearman 而非线性 Pearson，禁止为凑显著性随意切换方法
  - 确认观测单位相互独立（严禁将同一供体的重复细胞/技术重复直接拼入相关性计算虚增自由度），多对比较须执行 FDR/BH 校正
  templates:
  - methods/set-intersection-and-group-stats
  - templates/fy-corrgram
  - templates/fy-twovarcor
  - templates/pred-density-scatter
  - templates/marginal-hist-scatter
  next_steps:
  - immune-pathway-correlation
  - coexpression-network-build
- id: immune-pathway-correlation
  step: 2
  title: 基因与免疫浸润/通路活性相关评估
  method_id: immune-infiltration-tme
  when: 需要评估靶基因或风险评分与多种免疫细胞浸润丰度、检查点及通路得分的关联时
  inputs:
  - bulk-de-table
  outputs:
  - pathway-score-table
  interface: pathway-score-table
  preconditions:
  - 免疫浸润评分常受肿瘤纯度（tumor purity）混杂，解读靶基因-免疫相关时应同步检查纯度校正结果
  - 相关性仅提示伴随关系，结论中不得直接表述为因果调控
  templates:
  - methods/immune-infiltration-tme
  - templates/fy-immune-gene
  - templates/clustered-corr-boxes
  - templates/complexheatmap-split-corr
  - templates/mosaic-marginal-corr-grid
  next_steps: []
- id: coexpression-network-build
  step: 3
  title: 共表达网络（WGCNA）与枢纽模块连线分析
  method_id: coexpression-ppi-network
  when: 需要从多基因相关结构中识别共表达模块、枢纽基因及模块-性状关联连线时
  inputs: []
  outputs:
  - candidate-biomarker-list
  - highlight-gene-sets
  interface: candidate-biomarker-list
  preconditions:
  - WGCNA/共表达网络构建需足够独立样本量（推荐 >= 15–20 例），并先过滤低方差基因与离群样本
  - 跨队列合并建网前必须核验批次效应，防止将平台差异伪装为高相关共表达模块
  templates:
  - methods/coexpression-ppi-network
  - templates/fy-linkcor
  - templates/coexpr-hub-radial-network
  - templates/coexpr-sphere-network
  next_steps: []
---

# 相关性分析

## 什么时候用

- 少量连续变量的相关矩阵。
- 一个基因与多个免疫细胞、通路或基因的相关。
- 相关与生存截断结合解读。

## 首选组合

首选按常用顺序排列；`find` 命中本场景时这些条目排在前面。

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[recipes/figureya-37correlationv2-update|圆形布局基因相关连线图]] | L1 | ready · 运行 pass | 圆形布局基因相关连线 |
| [[templates/pred-density-scatter|密度散点与边缘分布]] | L2 | ready · 可用 | 密度散点与边缘分布（L2） |
<!-- facts:end -->

## 注意

- Pearson / Spearman 的选择沿用上游；换方法属于改统计逻辑，先问作者。
- 相关不代表因果；多重比较校正方式要在图注写清。

<!-- figureya-selection:start -->
## 样式筛选记录

2026-11-02 按作者的 FigureYa 样式筛选更新当前首选展示：原 6 项，当前展示 2 项。

被移除项退出当前首选表；原 `picks` 关系保留用于恢复和溯源，不能据历史关系重新推荐已移除样式。
<!-- figureya-selection:end -->

## 作者备注

<!-- user:start -->
<!-- user:end -->
