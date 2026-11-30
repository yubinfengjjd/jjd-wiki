---
type: template
id: monocle3-umap-pseudotime
title: Monocle3 UMAP 连续 PiYG 拟时序映射图
status: draft
layouts: []
sources:
- methods/trajectory-inference
panels: []
language: r
primary_method: trajectory-inference
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- trajectory
- umap
chart_types:
- umap
keywords:
- monocle3
- pseudotime
- umap
- piyg
- tidydr
favorite: false
---
# Monocle3 UMAP 连续 PiYG 拟时序映射图

![[templates/monocle3-umap-pseudotime/preview.png]]

<!-- facts:start -->
- 来源：[[methods/trajectory-inference|拟时序与轨迹推断]]
- 语言：r
- 标签：single-cell、trajectory、umap
- 图型：[[chart-types/umap]]
- 输入接口：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]（ready） · [[methods/rna-velocity|RNA 速度与细胞速率向量场分析]]（ready） · [[methods/trajectory-inference|拟时序与轨迹推断]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `monocle3`（或兼容 `SCP` 坐标表）UMAP 空间连续拟时序可视化，采用高对比绿-白-洋红（PiYG）色标与 `tidydr` 角标 L 轴，并自动将未连通分支的 `Inf`/`NA` 孤立细胞底层灰显防误导（填补 `(trajectory-inference, umap)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2H / 4G / 5G）。

## 不适用

不适用于多基因表达 UMAP 网格（请使用 `scrna-feature-umap-grid`）或 DDRTree 分支山脊图（请使用 `monocle2-ddrtree-pseudotime-ridges`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/trajectory-inference]]，填补空白槽位 `(trajectory-inference, umap)` 设为首任 `default (gold)`；绑定标准接口 [[interfaces/pseudotime-trajectory-table]]。

## 数据要求

- `trajectory`（`pseudotime-trajectory-table.csv`）：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]（含 `cell_id, dim1, dim2, pseudotime, branch_state`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
