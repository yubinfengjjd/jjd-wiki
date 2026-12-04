---
type: template
id: functional-grouped-physical-cell-heatmap
title: 物理锁格功能分组基因表达热图
status: draft
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: default
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- complexheatmap
- physical-cell
- feature-group
- column-split
- zscore
- 铁律12
favorite: false
---
# 物理锁格功能分组基因表达热图

![[templates/functional-grouped-physical-cell-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于按功能类目（`feature_group`）分组展示聚合 `group × feature` 基因表达矩阵，基于原生 `ComplexHeatmap::Heatmap` 按第 12 维规则显式锁定物理单格宽高（`cell_width_mm` × `cell_height_mm`，杜绝极少行矩阵被拉伸为宽面条），并以 `style.value_mode` 严格区分预计算数值直接展示（`precomputed`）与显式标准化（`row_zscore`/`col_zscore`），底部热图主体居中色条（`align_heatmap_legend = "heatmap_center"`）。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 7J 标杆工艺。

## 不适用

不适用于逐细胞热图（请使用 `render-feature-heatmap`）或含百分比气泡表达矩阵（请使用 `seurat-faceted-multibox-dotplot`）。

## 知识关联检查

2026-12-04：归属主分析方法 [[methods/cell-type-annotation]]，作为 `(cell-type-annotation, heatmap)` 新槽位 `default (gold)` 模板；经 `rwiki check-dup` 确认零重复；绑定聚合矩阵接口 [[interfaces/group-feature-matrix]]；已通过单功能组、多功能组、`row_zscore` 与长基因名边界压测。

## 数据要求

### feature_matrix（group-feature-matrix.csv） [[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]

必填列：`group`, `feature`, `value`（`(group, feature)` 唯一）；可选列：`feature_group`（顶部功能分组色块）, `group_order`, `feature_order`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
