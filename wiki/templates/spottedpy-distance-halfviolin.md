---
type: template
id: spottedpy-distance-halfviolin
title: SpottedPy 空间热点与冷点双向半小提琴距离对比图
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: r
primary_method: spatial-transcriptomics-microenvironment
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- violin
keywords:
- spottedpy
- half-violin
- spatial-distance
- hotspot
- coldspot
- ggdist
favorite: false
---
# SpottedPy 空间热点与冷点双向半小提琴距离对比图

![[templates/spottedpy-distance-halfviolin/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/violin]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

使用原生 `ggdist::stat_halfeye` 绘制水平双向半小提琴与中位数-四分位点区间，量化比较目标通路热点到核心细胞亚群空间热点（Hotspot）与冷点（Coldspot）的最小欧氏距离并标注 Wilcoxon 检验 P 值。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 4C、Supp. Fig. S7H 与 S13B 风格。

## 不适用

需要同时对比三组参照地标的相对邻近重心时，改用 [[templates/spatial-hotspot-ternary]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，槽位 `(spatial-transcriptomics-microenvironment, violin)` 设为 `style_tier: default`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### distances（spottedpy_hotspot_distances.csv）：SpottedPy 空间最小距离表（primary_variable, comparison_variable, min_distance） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
