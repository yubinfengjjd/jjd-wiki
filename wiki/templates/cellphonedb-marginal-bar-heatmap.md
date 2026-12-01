---
type: template
id: cellphonedb-marginal-bar-heatmap
title: 细胞通讯成对互作计数热图与边缘总计柱图
status: ready
layouts: []
sources:
- methods/cell-cell-communication
panels: []
language: r
primary_method: cell-cell-communication
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- cellphonedb
- interaction-count
- marginal-barplot
- complexheatmap
- lineage-split
favorite: false
---
# 细胞通讯成对互作计数热图与边缘总计柱图

![[templates/cellphonedb-marginal-bar-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/celltype-interaction-count-matrix|细胞类型成对互作计数矩阵长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 CellPhoneDB v5 / CellChat 细胞类型成对显著互作计数矩阵总览，借助 `ComplexHeatmap` 原生叠加顶部与右侧边缘总互作计数柱图（`anno_barplot`，超千自动切换 `×10³`）及底部谱系分块标注（填补 `(cell-cell-communication, heatmap)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 Fig. 4I / 6B）。

## 不适用

不适用于单对配受体明细气泡图（请使用 `cellchat-single-prgn-bottomleft-bubble`）或圆形定向网络图（请使用 `cellchat-zero-collision-circle` / `cellchat-dense-fanspread-circle`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-cell-communication]]，填补空白槽位 `(cell-cell-communication, heatmap)` 设为首任 `default (gold)`；绑定新建标准接口 [[interfaces/celltype-interaction-count-matrix]]。

## 数据要求

### interaction_counts（celltype-interaction-count-matrix.csv）：成对细胞类型显著互作计数矩阵长表 [[interfaces/celltype-interaction-count-matrix|细胞类型成对互作计数矩阵长表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sender | str | 必需 | 信号发出或行方向细胞亚群名称 |
| receiver | str | 必需 | 信号接收或列方向细胞亚群名称 |
| interaction_count | int | 必需 | 该细胞对之间显著配受体互作对总数（非负整数，口径由 count_definition 明示） |
| sender_lineage | str | 可选 | 发送细胞所属大类/谱系分组（用于行分组或括号注释），可选 |
| receiver_lineage | str | 可选 | 接收细胞所属大类/谱系分组（用于列分组或底部括号注释），可选 |
| count_definition | str | 可选 | 显著互作计数统计口径声明（如 CellPhoneDB_v5_p0.05 或 CellChat_fullDB_p0.05），可选 |

### 可覆盖的 style

- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
