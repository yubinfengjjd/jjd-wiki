---
type: template
id: stacked-cox-phhatch-roe-heatmap
title: 三段纵向对齐 Cox 生存 PH 斜线与双层 Ro/e 热图
status: draft
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- survival
- transcriptomics
chart_types:
- heatmap
keywords:
- roe
- cox-ph
- ph-hatch
- stacked-heatmap
- tissue-enrichment
favorite: false
---
# 三段纵向对齐 Cox 生存 PH 斜线与双层 Ro/e 热图

![[templates/stacked-cox-phhatch-roe-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、survival、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/subgroup-effect-table|亚组效应量汇总表]] · [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞微环境谱系全景总结：将连续丰度多因素 Cox `log2(HR)`（含 PH 假设违背灰斜线影格与显著性星号）与多层级组织/分子亚型 `Ro/e` 格内数值热图按同一亚群列轴纵向对齐堆叠（源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2C / 4C / 5C 铁律 8 标杆画风）。

## 不适用

不适用于仅需单块 Ro/e 热图且不含生存回归轨的场景（请使用同槽位默认模板 `roe-centered-colorbar-heatmap`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-proportion-composition]]，作为 `(cell-proportion-composition, heatmap)` 槽位 `variant (gold)` 与单块默认 `roe-centered-colorbar-heatmap` 共存；绑定扩展标准接口 [[interfaces/subgroup-effect-table]]（支持 PH 违背留空与斜线影格）及 [[interfaces/cell-proportion-stats]]。

## 数据要求

- `cox_effects`（`subgroup-effect-table.csv`）：[[interfaces/subgroup-effect-table|亚组效应量汇总表]]（`label, estimate, lower, upper, p, ph_p, ph_violated, rmst_diff_5yr, model_n, events`）
- `roe_stats`（`cell-proportion-stats.csv`）：[[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]（支持可选 `tier` 列或 `Tier::Group` 命名自动拆分多段 Ro/e）

## 使用记录

<!-- user:start -->
<!-- user:end -->
