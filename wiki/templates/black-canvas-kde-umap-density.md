---
type: template
id: black-canvas-kde-umap-density
title: 纯黑底2D-KDE等高线UMAP密度网格
status: ready
layouts: []
sources:
- methods/dimensionality-reduction
panels: []
language: r
primary_method: dimensionality-reduction
style_tier: default
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- umap
- density
keywords:
- umap
- kde2d
- density
- black-canvas
- magma
- contour
- 铁律8
favorite: false
---
# 纯黑底2D-KDE等高线UMAP密度网格

![[templates/black-canvas-kde-umap-density/preview.png]]

<!-- facts:start -->
- 来源：[[methods/dimensionality-reduction|单细胞降维分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/umap]] · [[chart-types/density]]
- 输入接口：[[interfaces/render-umap-groups|UMAP 坐标与分组表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于在统一正方形视口（铁律 8A `coord_fixed(1)`）下按疾病/条件分面比较高密单细胞 UMAP 的二维核密度分布（`MASS::kde2d` + 纯黑底 Magma 连续密度面 + 可选 `cluster` 虚线轮廓），前置断言 `cell_id` 唯一并内置带宽稳健回退。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 1E / 3D / 7C 标杆工艺。

## 不适用

不适用于按单基因连续表达值着色 UMAP（请使用 `scrna-feature-umap-grid`）或离散细胞散点图（请使用 `scrna-celltype-umap` / `split-condition-umap`）。

## 知识关联检查

2026-12-04：归属主方法 [[methods/dimensionality-reduction]]，作为 `(dimensionality-reduction, umap)` 新槽位 `default (gold)` 模板；经 `rwiki check-dup` 确认与白底散点 UMAP 与空间热点图零重复；绑定标准接口 [[interfaces/render-umap-groups]]；已通过单条件/多条件、重复键拦截与长标签边界压测。

## 数据要求

### umap_groups（render-umap-groups.csv）：单细胞 UMAP 坐标与条件分组表（cell_id 唯一；可选 cluster 列叠加虚线亚群等高线） [[interfaces/render-umap-groups|UMAP 坐标与分组表]]

| 列 | 类型 | 含义 |
|---|---|---|
| cell_id | str | 细胞标识；同一图内唯一 |
| umap_1 | float | UMAP 第一维坐标 |
| umap_2 | float | UMAP 第二维坐标 |
| group | str | 分组或细胞类型；用于着色、包络和标签 |

### 可覆盖的 style

- `title`：`""`
- `density_palette`：`"magma"`
- `contour_palette`：`["#A8C8E8", "#F4C2A1", "#B6CE82", "#C8A8D8", "#F4CA64", "#D97C42"]`
- `contour_level`：`0.14`
- `kde_n`：`110`
- `ncol`：`2`
- `font_family`：`"sans"`
- `width_in`：`6.4`
- `height_in`：`5.6`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
