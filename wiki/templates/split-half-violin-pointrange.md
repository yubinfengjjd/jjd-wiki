---
type: template
id: split-half-violin-pointrange
title: 左右真拼合半小提琴与偏置点须双条件对比图（纯画布）
status: ready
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
- transcriptomics
chart_types:
- violin
keywords:
- split-violin
- half-violin
- gghalves
- pointrange
- two-condition
favorite: false
---
# 左右真拼合半小提琴与偏置点须双条件对比图（纯画布）

![[templates/split-half-violin-pointrange/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/violin]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于在多个通路/特征上直观并置比较两组条件（如 `LN−` vs `LN+`、`Control` vs `Treatment`）的分布形态，基于原生 `gghalves::geom_half_violin()` 无缝左右拼合半小提琴、偏置黑点 `mean±SD` 须线与顶部精确 `Δ` 中位数差值标注，严格遵循铁律 7 纯画布（不含伪重复括号），对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 3L 铁律 7 标杆画风。

## 不适用

不适用于超过 2 个比较条件的分组比较（请使用 `borderless-violin-pointrange` 或 `outlier-free-classic-grouped-boxplot`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/gene-set-scoring]]，作为 `(gene-set-scoring, violin)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/render-grouped-values]]；真实小样本取自 PMC13788201 `fig03_macro_m1_m2_hypoxia.tsv`。

## 数据要求

### grouped_values（render-grouped-values.csv）：多特征（celltype）× 严格 2 条件（group）连续打分数值表 [[interfaces/render-grouped-values|分组细胞级数值表]]

| 列 | 类型 | 含义 |
|---|---|---|
| celltype | str | 细胞类型或类别；x 轴 |
| group | str | 比较组；用于小提琴/箱线/散点分组 |
| value | float | 细胞级或样本级数值；采样单位由课题说明 |

### 可覆盖的 style

- `title`：`""`
- `width_in`：`4.4`
- `height_in`：`4.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
