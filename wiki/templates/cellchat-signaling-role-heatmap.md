---
type: template
id: cellchat-signaling-role-heatmap
title: 细胞通讯发出与接收信号角色双联热图
status: draft
layouts: []
sources:
- methods/cell-cell-communication
panels: []
language: r
primary_method: cell-cell-communication
style_tier: variant
craft_tier: gold
journal_style: Standard
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- cellchat
- signaling-role
- network-centrality
- outgoing
- incoming
favorite: false
---
# 细胞通讯发出与接收信号角色双联热图

![[templates/cellchat-signaling-role-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/cellchat-signaling-role-table|细胞通讯通路发出与接收角色强度长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `CellChat::netAnalysis_computeCentrality` 已完成的通路 × 细胞亚群网络中心性结果，并排展示 `Outgoing signaling patterns` 与 `Incoming signaling patterns`。每块热图按行最大值归一化到 `[0, 1]`，零值保留为纯白；顶部为各细胞亚群总发出/总接收强度彩色柱，右侧为通路总强度灰柱，底部细胞色带与列名一一对应。适合比较信号通路在不同细胞亚群中的发送者与接收者角色结构。

## 不适用

不适用于 `sender × receiver` 细胞配对互作计数或权重方阵（应使用 [[templates/cellphonedb-marginal-bar-heatmap|CellPhoneDB 边际条形互作热图]] 等同族模板），也不适用于逐配受体对概率明细表。输入必须是已经完成网络中心性计算的强度表；本模板不读取 `.rds`、不重建 CellChat 对象、不重新推断通讯概率。

## 知识关联检查

2026-12-14：归属主方法 [[methods/cell-cell-communication]]，绑定标准接口 [[interfaces/cellchat-signaling-role-table|细胞通讯通路发出与接收角色强度长表]]；填补 `pathway × cell_type` 双联角色热图槽位，与既有 sender×receiver 整数计数矩阵模板在输入拓扑和视觉语义上均不重复。实现直接复刻原生 `ComplexHeatmap` 双热图层次、`BuGn` 渐变、`CellChat::scPalette` 色序与零值白色语义，并将原生右柱 `-1/log(x)` 失真替换为真实线性 `rowSums` 总强度。

## 数据要求

### signaling_roles（cellchat-signaling-role-table.csv）：通路 × 细胞亚群 outgoing/incoming 强度长表 [[interfaces/cellchat-signaling-role-table|细胞通讯通路发出与接收角色强度长表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| pathway | str | 必需 | 细胞通讯信号通路名称 |
| cell_type | str | 必需 | 细胞类型或亚群名称 |
| role | str | 必需 | `outgoing` 或 `incoming` |
| strength | float | 必需 | 上游网络中心性非负有限信号强度 |
| cell_type_order | int | 可选 | 细胞亚群列显示顺序 |
| pathway_order | int | 可选 | 通路行显示顺序 |

`(pathway, cell_type, role)` 联合键必须唯一。未显式给定 `pathway_order` 时，模板按 outgoing 与 incoming 总通讯强度之和降序排列共享行轴；行内最大值为零时整行安全留白。

### 可覆盖的 style

- `width_in`：`null`（未设置时按细胞亚群数与通路名长度自适应）
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

`example/cellchat-signaling-role-table.csv` 含 270 行（15 个信号通路 × 9 个细胞亚群 × outgoing/incoming 两角色），由 Pack A 中 10x Genomics pbmc3k（CC BY 4.0；仅用聚合推断统计）经 CellChat 2.2.0.9001 网络中心性结果整理。CellChatDB.human 作为 GPL-3 软件内资源使用，未把配受体数据库本身复制进示例；冻结 outgoing 矩阵 SHA-256 `5e2d264dcffa8ce0f7cc5e8092a78963070d3a21f6ed7b83c6617d9f43508d23`，incoming 矩阵 SHA-256 `0177032d781b0ce9cccb132e7d219ee96970d5b2ae3782331dff9f5022477f03`。本示例 CSV SHA-256 `975b22276cdd4f403c2d9c47c32b83a72d98241616bf15c716e643e399530108`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
