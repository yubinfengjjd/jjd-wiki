---
type: template
id: condition-contour-density-umap
title: 多条件半透明填充等值线密度 UMAP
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
- contour
- density
- umap
- multi-condition
- overlay
- arthritis
favorite: false
---
# 多条件半透明填充等值线密度 UMAP

![[templates/condition-contour-density-umap/preview.png]]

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

在同一 UMAP 坐标系内以半透明多层 2D 填充等值线叠加展示多个疾病条件的空间分布偏移，凸显不同病种在核心亚群处的密度重叠与偏置。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 1H 与 Supp. Fig. S10G 风格。

## 不适用

条件数超过 6 组导致等值线严重混叠时，改用 [[templates/kde-contour-cluster-umap]] 或 [[templates/split-condition-umap]] 分面呈现。

## 知识关联检查

2026-11-23：归属主方法 [[methods/dimensionality-reduction]]，槽位 `(dimensionality-reduction, umap)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### cells（condition_contour_umap.csv）：多疾病条件单细胞 UMAP 坐标表（condition, UMAP_1, UMAP_2） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
