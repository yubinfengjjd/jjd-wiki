---
type: template
id: kde-contour-cluster-umap
title: 深色 Magma 2D 核密度与分簇虚线等值轮廓 UMAP
status: ready
layouts: []
sources:
- methods/dimensionality-reduction
panels: []
language: r
primary_method: dimensionality-reduction
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- umap
keywords:
- kde
- umap
- magma
- contour
- density
- arthritis
favorite: false
---
# 深色 Magma 2D 核密度与分簇虚线等值轮廓 UMAP

![[templates/kde-contour-cluster-umap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/dimensionality-reduction|单细胞降维分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/umap]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

在深色 Magma 2D 核密度热图背景上叠加按细胞亚群着色的平滑虚线 KDE 等值轮廓，分面对比不同疾病状态下的局部细胞富集热点。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 1E、Fig. 3D 与 Fig. 7C 风格。

## 不适用

需要直接展示每个单细胞离散点或基因连续表达时，改用 [[templates/scrna-celltype-umap]] 或 [[templates/nebulosa-white-kde-umap]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/dimensionality-reduction]]，槽位 `(dimensionality-reduction, umap)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### cells（kde_umap_cells.csv）：单细胞 UMAP 坐标、分组条件与细胞亚群表（condition, cluster, UMAP_1, UMAP_2） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
