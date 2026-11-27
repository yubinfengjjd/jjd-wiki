---
type: template
id: monocle2-ddrtree-pseudotime-ridges
title: DDRTree 拟时序分支轨迹与亚群密度山脊组合图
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
- scatter
keywords:
- monocle2
- ddrtree
- pseudotime
- density-ridges
- trajectory
favorite: false
---
# DDRTree 拟时序分支轨迹与亚群密度山脊组合图

![[templates/monocle2-ddrtree-pseudotime-ridges/preview.png]]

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

适用于单细胞树状分支拟时序演化展示（Monocle2 DDRTree 或等价二维分支轨迹），上部采用 `tidydr` 短 L 轴绘制拟时序渐变散点、MST 黑色主干与编号分支节点，下部严格对齐 `ggridges` 各亚群拟时序密度山脊图，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 2L 铁律 7 标杆画风。

## 不适用

不适用于需要展示沿拟时序动态基因热图或 RNA 速率向量场的场景（请使用动态热图或速率场模板）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/trajectory-inference]]，以铁律 7 `craft_tier: gold` 竞选升级 `(trajectory-inference, scatter)` 槽位默认模板（取代无分支骨架与山脊的 `diffusion-trajectory-overlay`）；绑定标准接口 [[interfaces/pseudotime-trajectory-table]]；真实小样本取自 PMC13788201 `fig02_monocle2_epi_coords.tsv`。

## 数据要求

### trajectory（pseudotime-trajectory-table.csv）：拟时序细胞坐标、分支状态与亚群长表（cell_id, pseudotime, branch_state, [cluster], [comp_1, comp_2]） [[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 必需 | 细胞标识或代表节点 ID |
| pseudotime | float | 必需 | 标准化拟时序值（起点为 0） |
| branch_state | str | 必需 | 细胞所处轨迹状态或分支编号 |
| gene | str | 可选 | 沿拟时序动态变化的基因名（细胞元数据模式下可留空） |
| cluster | str | 可选 | 动态表达模式聚类编号 |
| qval | float | 可选 | 拟时序动态表达或 BEAM 分支检验 q 值 |
| peak_time | float | 可选 | 基因表达峰值对应的拟时序位置 |

### 可覆盖的 style

- `title`：`""`
- `width_in`：`4.8`
- `height_in`：`5.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
