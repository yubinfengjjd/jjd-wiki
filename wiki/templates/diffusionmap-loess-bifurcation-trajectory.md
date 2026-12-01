---
type: template
id: diffusionmap-loess-bifurcation-trajectory
title: DiffusionMap 单双联拟时序与分岔平滑轨迹图
status: ready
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
- transcriptomics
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
- 标签：single-cell、transcriptomics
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

### trajectory（pseudotime-trajectory-table.csv）：DiffusionMap 二维坐标、亚群、分支与拟时序表 [[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 必需 | 细胞标识或代表节点 ID |
| pseudotime | float | 必需 | 标准化拟时序值（起点为 0） |
| branch_state | str | 必需 | 细胞所处轨迹状态或分支编号 |
| gene | str | 可选 | 沿拟时序动态变化的基因名（细胞元数据模式下可留空） |
| cluster | str | 可选 | 动态表达模式聚类编号 |
| qval | float | 可选 | 拟时序动态表达或 BEAM 分支检验 q 值 |
| peak_time | float | 可选 | 基因表达峰值对应的拟时序位置 |
| fit | float | 可选 | 预测曲线表模式（如 mgcv::gam）沿拟时序的拟合表达值，非逐细胞原始表达 |
| se | float | 可选 | 预测曲线表模式沿拟时序拟合值的标准误（用于绘制 95% CI 丝带） |
| n_cells | int | 可选 | 预测曲线表模式中参与拟合该基因/分支的细胞总数 |
| dim1 | float | 可选 | 2D 嵌入坐标第 1 轴（如 DC_1 / UMAP_1），用于轨迹散点或拟时序映射 |
| dim2 | float | 可选 | 2D 嵌入坐标第 2 轴（如 DC_2 / UMAP_2），用于轨迹散点或拟时序映射 |

### 可覆盖的 style

- `estimator`：`"loess"`
- `layout`：`"dual"`
- `loess_span`：`0.85`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
