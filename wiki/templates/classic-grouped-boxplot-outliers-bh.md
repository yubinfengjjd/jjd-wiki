---
type: template
id: classic-grouped-boxplot-outliers-bh
title: 经典开放轴留离群点与预计算 BH 星号分组箱线图
status: draft
layouts: []
sources:
- methods/immune-infiltration-tme
panels: []
language: r
primary_method: immune-infiltration-tme
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- immune-checkpoint
- boxplot
- tme
chart_types:
- boxplot
keywords:
- grouped-boxplot
- outliers-retained
- bh-stars
- classic-axis
- checkpoint
favorite: false
---
# 经典开放轴留离群点与预计算 BH 星号分组箱线图

![[templates/classic-grouped-boxplot-outliers-bh/preview.png]]

<!-- facts:start -->
- 来源：[[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]]
- 语言：r
- 标签：immune-checkpoint、boxplot、tme
- 图型：[[chart-types/boxplot]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于免疫检查点基因或肿瘤微环境免疫浸润特征的多特征 2×N 经典开放 L 轴分组箱线图，严格遵守铁律 6 保留真实黑色离群点（不以 `outlier.shape=NA` 抹除），消费同源预计算 BH 校正 `q_value` 并强制校验与绘图样本分组集合完全一致（源自 Cai et al., *npj Precision Oncology* 2026 Fig. 3C）。

## 不适用

不适用于原刊要求隐藏离群点且纯画布无星号的箱线图（请使用 `outlier-free-classic-grouped-boxplot`）或极小样本蜂群图（请使用 `beeswarm-median-iqr-brackets`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/immune-infiltration-tme]]，作为 `(immune-infiltration-tme, boxplot)` 槽位 `variant (gold)` 入库；绑定标准接口 [[interfaces/render-grouped-values]]（支持预计算 `q_value` 列或同目录 `bh_stats.csv`）。

## 数据要求

- `grouped_values`（`render-grouped-values.csv`）：[[interfaces/render-grouped-values|分组细胞级数值表]]（含 `feature, group, value` 及可选预计算 `q_value`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
