---
type: template
id: split-half-violin-raincloud-box
title: 半小提琴嵌白箱线雨云对比图
status: draft
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: variant
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- violin
keywords:
- gghalves
- half-violin
- raincloud
- boxplot
- coord-cartesian
- 铁律7
favorite: false
---
# 半小提琴嵌白箱线雨云对比图

![[templates/split-half-violin-raincloud-box/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/violin]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]] · [[interfaces/slice-group-stats|切片与分面预计算统计注记表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于多亚群（`K >= 2`）按中位数排序的通路/打分雨云分布对比，以及双组窄竖箱线+半小提琴对比。基于原生 `gghalves::geom_half_violin` + 偏置窄白箱线 + 可选参考中位红虚线，严格采用 `coord_cartesian` 保证 100% 未过滤观测参与分位计算，统计注记通过可选 `slice-group-stats.csv` 独立传入（零内联统计检验）。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 2H / 5B / 6E / SFig. 8B / 12K 等 17 个面板标杆工艺。

## 不适用

不适用于左右无缝拼合双条件 `mean±SD` 点须小提琴（请使用 `split-half-violin-pointrange`）或零间距纵向堆叠多算法小提琴（请使用 `stacked-zero-gap-multi-method-violin`）。

## 知识关联检查

2026-12-04：归属主方法 [[methods/gene-set-scoring]]，作为 `(gene-set-scoring, violin)` 槽位 `variant (gold)`（与 `borderless-violin-pointrange` 和仅限 2 组的 `split-half-violin-pointrange` 互补）；绑定 [[interfaces/render-grouped-values]] 与可选 [[interfaces/slice-group-stats]]；已通过单组、双组窄竖、12 组、零方差与长标签压测。

## 数据要求

1. `render-grouped-values.csv`（必填）：`celltype`, `group`, `value`；
2. `slice-group-stats.csv`（可选）：上游预计算显著性注记（零内联统检）。

## 使用记录

<!-- user:start -->
<!-- user:end -->
