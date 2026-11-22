---
type: template
id: nebulosa-white-kde-umap
title: 白底无框 Nebulosa 核密度 UMAP 图（药敏/基因富集）
status: ready
layouts: []
sources:
- methods/dimensionality-reduction
panels: []
language: python
primary_method: dimensionality-reduction
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- umap
keywords:
- Nebulosa
- plot_density
- white-canvas
- beyondcell
- magma
- UMAP
favorite: false
---
# 白底无框 Nebulosa 核密度 UMAP 图（药敏/基因富集）

![[templates/nebulosa-white-kde-umap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/dimensionality-reduction|单细胞降维分析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/umap]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/dimensionality-reduction|单细胞降维分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：白底无框 Nebulosa::plot_density 风格连续 magma 密度流形图，可切换为 variant 核密度 UMAP。；前提：提供 UMAP 坐标与非负连续特征值。；适配：导出 nebulosa_white_cells.csv。
    - 关系证据：methods/dimensionality-reduction.md#输出；templates/nebulosa-white-kde-umap/spec.json；运行证据：templates/nebulosa-white-kde-umap/verify/figure.png
<!-- facts:end -->

## 适用

严格复刻 R `Nebulosa::plot_density() + Seurat::NoAxes()` 的纯白底无边框连续 `magma` 密度流形图，适合多药敏/多基因高密网格并排展示。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 7E 风格。

## 不适用

需要暗黑背景荧光感展示全图谱标志物时请使用同槽位默认模板 [[templates/nebulosa-kde-umap]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/dimensionality-reduction]]；在 `(dimensionality-reduction, umap)` 槽位设为 `style_tier: variant`，首标签对齐 `single-cell`。

## 数据要求

### cells（nebulosa_white_cells.csv）：单细胞 UMAP 坐标与非负药物敏感性/基因权重表 （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"MOCETINOSTAT · White-Canvas Nebulosa Density"`
- `cmap`：`"magma"`
- `bw_method`：`0.26`
- `dpi`：`300`
- `width_in`：`5.4`
- `height_in`：`4.8`

## 使用记录

<!-- user:start -->
<!-- user:end -->
