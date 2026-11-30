---
type: template
id: diffusionmap-loess-bifurcation-trajectory
title: DiffusionMap 单双联拟时序与分岔平滑轨迹图
status: draft
layouts: []
sources:
- methods/trajectory-inference
panels: []
language: r
primary_method: trajectory-inference
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- trajectory
- pseudotime
chart_types:
- scatter
keywords:
- diffusionmap
- loess
- binned-median
- bifurcation
- monocle3
favorite: false
---
# DiffusionMap 单双联拟时序与分岔平滑轨迹图

![[templates/diffusionmap-loess-bifurcation-trajectory/preview.png]]

<!-- facts:start -->
- 来源：[[methods/trajectory-inference|拟时序与轨迹推断]]
- 语言：r
- 标签：single-cell、trajectory、pseudotime
- 图型：[[chart-types/scatter]]
- 输入接口：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]（ready） · [[methods/rna-velocity|RNA 速度与细胞速率向量场分析]]（ready） · [[methods/trajectory-inference|拟时序与轨迹推断]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `destiny::DiffusionMap` 二维坐标上的单/双联分岔轨迹展示（左：亚群着色，右：`monocle3` 拟时序着色），显式支持 `estimator = "loess"`（`stats::loess` 连续平滑分岔箭头，对应 Fig. 4F/5F）与 `estimator = "binned_median"`（分箱中位虚线箭头，对应 Fig. 2F）双估计器及 `layout = "dual" | "single"` 切换。

## 不适用

不适用于 Monocle2 DDRTree 树骨架配边缘密度山脊图（请使用默认模板 `monocle2-ddrtree-pseudotime-ridges`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/trajectory-inference]]，作为 `(trajectory-inference, scatter)` 槽位 `variant (gold)` 与 `monocle2-ddrtree-pseudotime-ridges` 共存；绑定标准接口 [[interfaces/pseudotime-trajectory-table]]。

## 数据要求

- `trajectory`（`pseudotime-trajectory-table.csv`）：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]（细胞坐标模式，含 `cell_id, dim1, dim2, pseudotime, branch_state, cluster`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
