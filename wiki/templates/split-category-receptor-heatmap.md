---
type: template
id: split-category-receptor-heatmap
title: ggh4x 彩色功能分类顶条+白缝分块受体热图
status: ready
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- ggh4x
- receptor-heatmap
- nk-subtype
- split-columns
- category-strip
favorite: false
---
# ggh4x 彩色功能分类顶条+白缝分块受体热图

![[templates/split-category-receptor-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

基于原生 `ggh4x::facet_grid2` 与 `strip_themed` 按受体功能模块（如 Immature、Mature、Activating、Coreceptor、Inhibitory）对热图列进行显式白缝分块与彩色分类顶条标注，清晰解析 NK 或 T 细胞精细表型谱。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 7J 与 Supp. Fig. S11K 风格。

## 不适用

无明确功能分组列、需做双向层级聚类树状图时，改用 [[templates/pheatmap-grouped-bordered]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-type-annotation]]，槽位 `(cell-type-annotation, heatmap)` 设为 `style_tier: default`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### receptors（nk_receptor_heatmap.csv）：NK 亚群 x 功能分类受体基因 Z-score 表达长表（nk_subtype, gene, category, z_score） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
