---
type: template
id: sctour-velocity-stream-scatter
title: RNA速率网格流场与潜空间拟时序散点图
status: draft
layouts: []
sources:
- methods/rna-velocity
panels: []
language: r
primary_method: rna-velocity
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- scatter
keywords:
- sctour
- rna-velocity
- vector-field
- stream-arrows
- pseudotime
favorite: false
---
# RNA速率网格流场与潜空间拟时序散点图

![[templates/sctour-velocity-stream-scatter/preview.png]]

<!-- facts:start -->
- 来源：[[methods/rna-velocity|RNA 速度与细胞速率向量场分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/scatter]]
- 输入接口：[[interfaces/rna-velocity-embedding-table|细胞潜空间坐标与RNA速率向量表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/rna-velocity|RNA 速度与细胞速率向量场分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `scTour`（VAE-ODE）或 `scVelo` 等单细胞 RNA 速率模型输出的同基底潜空间/UMAP 坐标与速度分量 `(vx, vy)`，经高斯核网格平滑后叠加无溢出定向流线箭头与潜空间拟时序色标（填补 `(rna-velocity, scatter)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2G）。

## 不适用

不适用于未投影到同一嵌入坐标基底的原始高维基因速率矩阵（须先在上游完成速率向量投影）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/rna-velocity]]，填补空白槽位 `(rna-velocity, scatter)` 设为首任 `default (gold)`；绑定新建标准接口 [[interfaces/rna-velocity-embedding-table]]。

## 数据要求

- `velocity`（`rna-velocity-embedding-table.csv`）：[[interfaces/rna-velocity-embedding-table|细胞潜空间坐标与RNA速率向量表]]（`cell_id, dim1, dim2, vx, vy, pseudotime, [cluster]`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
