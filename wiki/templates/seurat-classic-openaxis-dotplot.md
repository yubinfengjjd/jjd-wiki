---
type: template
id: seurat-classic-openaxis-dotplot
title: 经典开放 L 轴 Seurat 标志基因气泡点图
status: draft
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- marker-genes
- dotplot
chart_types:
- dotplot
keywords:
- seurat-dotplot
- open-axis
- classic-frame
- canonical-markers
favorite: false
---
# 经典开放 L 轴 Seurat 标志基因气泡点图

![[templates/seurat-classic-openaxis-dotplot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell、marker-genes、dotplot
- 图型：[[chart-types/dotplot]]
- 输入接口：[[interfaces/render-dotplot-long|细胞类型 × 基因点图表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞主群或亚群标志基因验证的经典单框开放 L 轴 `Seurat::DotPlot(scale=TRUE)` 风格点图，遵循铁律 6 不强加多框分面外框，自动适配斜体基因名与长亚群名（源自 Cai et al., *npj Precision Oncology* 2026 SFig. 1B / 2B / 4B / 5B）。

## 不适用

不适用于需按谱系大类拆分为独立多框分面并配顶部谱系色条的场景（请使用同槽位默认模板 `seurat-faceted-multibox-dotplot`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-type-annotation]]，作为 `(cell-type-annotation, dotplot)` 槽位 `variant (gold)` 与分面多框默认 `seurat-faceted-multibox-dotplot` 共存；绑定标准接口 [[interfaces/render-dotplot-long]]。

## 数据要求

- `dotplot_long`（`render-dotplot-long.csv`）：[[interfaces/render-dotplot-long|细胞类型 × 基因点图表]]（`group, feature, avg_expr, pct_expr`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
