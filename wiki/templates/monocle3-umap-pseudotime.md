---
type: template
id: monocle3-umap-pseudotime
title: Monocle3 UMAP 连续 PiYG 拟时序映射图
status: ready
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
- transcriptomics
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
- 标签：single-cell、transcriptomics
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

### trajectory（pseudotime-trajectory-table.csv）：UMAP 坐标与 Monocle3 拟时序长表 [[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]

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

- `width_in`：`4.6`
- `height_in`：`3.9`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
