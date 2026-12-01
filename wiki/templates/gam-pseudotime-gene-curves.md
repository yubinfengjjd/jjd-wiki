---
type: template
id: gam-pseudotime-gene-curves
title: GAM 拟时序多基因平滑预测曲线分面图
status: ready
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
- transcriptomics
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
- 标签：single-cell、transcriptomics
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

### gam_curves（pseudotime-trajectory-table.csv）：上游 mgcv::gam 导出的预拟合预测曲线与标准误网格表（非逐细胞原始表达） [[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]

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

- `ncol`：`2`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
