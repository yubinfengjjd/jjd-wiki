---
type: template
id: batch-umap-ratio-patient-prop-panel
title: 批次 UMAP 与组织占比柱及患者级比例箱线组合图
status: draft
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- batch-qc
- cell-proportion
chart_types:
- boxplot
keywords:
- batch-umap
- tissue-ratio
- patient-proportion
- boxplot-jitter
- bh-stars
favorite: false
---
# 批次 UMAP 与组织占比柱及患者级比例箱线组合图

![[templates/batch-umap-ratio-patient-prop-panel/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、batch-qc、cell-proportion
- 图型：[[chart-types/boxplot]]
- 输入接口：[[interfaces/render-umap-groups|UMAP 坐标与分组表]] · [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞谱系批次融合质控与跨组织比例统计联展：左为批次着色 UMAP（`tidydr` 角标 L 轴），中为 100% 堆叠组织占比柱，右为患者级比例箱线+散点并标示 BH 显著性星号，内置双轴 `> 20 pt` 净距隔离防 `100%` 与 `0.00` 撞车（填补 `(cell-proportion-composition, boxplot)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 SFig. 2A / 4A / 5A）。

## 不适用

不适用于仅展示单变量流带堆叠条的简化组成图（请使用 `cell-prop-flow-bar`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-proportion-composition]]，填补空白槽位 `(cell-proportion-composition, boxplot)` 设为首任 `default (gold)`；绑定标准接口 [[interfaces/render-umap-groups]] 与 [[interfaces/cell-proportion-stats]]。

## 数据要求

- `umap_batches`（`render-umap-groups.csv`）：[[interfaces/render-umap-groups|UMAP 坐标与分组表]]
- `prop_stats`（`cell-proportion-stats.csv`）：[[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]

## 使用记录

<!-- user:start -->
<!-- user:end -->
