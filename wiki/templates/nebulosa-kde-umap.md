---
type: template
id: nebulosa-kde-umap
title: 深色背景 Nebulosa 核密度加权 UMAP 图
status: draft
layouts: []
sources:
- methods/dimensionality-reduction
panels: []
language: python
primary_method: dimensionality-reduction
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- umap
keywords:
- Nebulosa
- KDE
- UMAP
- magma
- density
- single-cell
- PDAC
favorite: false
---
# 深色背景 Nebulosa 核密度加权 UMAP 图

![[templates/nebulosa-kde-umap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/dimensionality-reduction|单细胞降维分析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/umap]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/dimensionality-reduction|单细胞降维分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对方法输出语义与模板 spec.json 契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：以深色背景 magma 二维核密度（Nebulosa）呈现降维坐标上的稀疏基因/通路富集热点，作为 (dimensionality-reduction, umap) 默认模板。；前提：提供 UMAP_1、UMAP_2 与非负连续 feature_value 列。；适配：导出 nebulosa_umap_cells.csv（cell_id, UMAP_1, UMAP_2, feature_value）。
    - 关系证据：methods/dimensionality-reduction.md#输出；templates/nebulosa-kde-umap/spec.json；运行证据：templates/nebulosa-kde-umap/verify/figure.png
<!-- facts:end -->

## 适用

采用深色画布与 `magma` 色带呈现基因表达或通路得分的二维核密度加权（Nebulosa 风格）UMAP，解决单细胞稀疏 dropout 导致的点图遮挡问题。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 1F / Fig. 5B / Fig. 7E 风格。

## 不适用

不适用于离散多分类细胞簇标签展示（请改用 [[templates/scrna-celltype-umap]]）。示例数据取自真实 `GSE197177` PDAC 单细胞 1,740 个单细胞的 UMAP 坐标与 `AUCell` 通路评分。

## 知识关联检查

2026-11-22：归属主方法 [[methods/dimensionality-reduction]]，占用新建槽位 `(dimensionality-reduction, umap)` 设为 `style_tier: default`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
