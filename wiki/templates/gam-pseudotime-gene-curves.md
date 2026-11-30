---
type: template
id: gam-pseudotime-gene-curves
title: GAM 拟时序多基因平滑预测曲线分面图
status: draft
layouts: []
sources:
- methods/dynamic-feature-analysis
panels: []
language: r
primary_method: dynamic-feature-analysis
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- pseudotime
- dynamic-genes
chart_types:
- trend
keywords:
- gam
- mgcv
- pseudotime-curves
- ci-ribbon
- dynamic-feature
favorite: false
---
# GAM 拟时序多基因平滑预测曲线分面图

![[templates/gam-pseudotime-gene-curves/preview.png]]

<!-- facts:start -->
- 来源：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]
- 语言：r
- 标签：single-cell、pseudotime、dynamic-genes
- 图型：[[chart-types/trend]]
- 输入接口：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]（ready） · [[methods/rna-velocity|RNA 速度与细胞速率向量场分析]]（ready） · [[methods/trajectory-inference|拟时序与轨迹推断]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于上游 `mgcv::gam` 等动态特征回归导出的**预拟合预测曲线表**（`gene, pseudotime, fit, se, n_cells, branch_state`），自动按自由纵轴分面绘制平滑曲线与 95% 置信区间丝带（严格消费预测曲线表，严禁伪作逐细胞原始表达；填补 `(dynamic-feature-analysis, trend)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 Fig. 5I）。

## 不适用

不适用于未做上游回归拟合的原始逐细胞表达点云散点（请先在分析步骤拟合 GAM 并导出预测网格表）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/dynamic-feature-analysis]]，填补空白槽位 `(dynamic-feature-analysis, trend)` 设为首任 `default (gold)`；绑定标准接口 [[interfaces/pseudotime-trajectory-table]]（预测曲线表模式）。

## 数据要求

- `gam_curves`（`pseudotime-trajectory-table.csv`）：[[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]（预测曲线表模式：`cell_id, pseudotime, branch_state, gene, fit, se, n_cells`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
