---
type: template
id: column-split-zscore-pathway-heatmap
title: 多块列拆分功能基因与 PROGENy 通路 Z-score 热图
status: draft
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- pathway
- transcriptomics
chart_types:
- heatmap
keywords:
- complexheatmap
- column-split
- zscore
- progeny
- functional-genes
favorite: false
---
# 多块列拆分功能基因与 PROGENy 通路 Z-score 热图

![[templates/column-split-zscore-pathway-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、pathway、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/render-group-heatmap|分组热图长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞功能基因模块（支持按 `matrix` 列自动拆分 Chemokines / MHC-I / MHC-II 等多块顶部类目标题）以及单块 PROGENy 14 通路活性 Z-score 矩阵热图（源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2D–E / 4D–E / 5D–E）。

## 不适用

不适用于需要左侧堆叠组成流带与双色阶混合轨道的复合面板（请使用 `dual-scale-pathway-comp-heatmap`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/gene-set-scoring]]，作为 `(gene-set-scoring, heatmap)` 槽位 `variant (gold)` 与 `dual-scale-pathway-comp-heatmap` 共存；绑定标准接口 [[interfaces/render-group-heatmap]]。

## 数据要求

- `group_heatmap`（`render-group-heatmap.csv`）：[[interfaces/render-group-heatmap|分组热图长表]]（`matrix, feature, group, value, percent, matrix_order, group_order, feature_order`；单块 PROGENy 时 `matrix` 填统一值即可）

## 使用记录

<!-- user:start -->
<!-- user:end -->
