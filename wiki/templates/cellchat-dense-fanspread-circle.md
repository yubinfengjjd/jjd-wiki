---
type: template
id: cellchat-dense-fanspread-circle
title: 高密度全 TME 定向 CellChat 分层扇形箭头零碰撞环形网络图
status: ready
layouts: []
sources:
- methods/cell-cell-communication
panels: []
language: r
primary_method: cell-cell-communication
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- network
keywords:
- cellchat
- dense-network
- fan-spread-arrowheads
- reciprocal-separation
- radial-labels
favorite: false
---
# 高密度全 TME 定向 CellChat 分层扇形箭头零碰撞环形网络图

![[templates/cellchat-dense-fanspread-circle/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/network]]
- 输入接口：[[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 20–55+ 节点高密度全微环境定向细胞通讯圆环网络（如 49 节点 VEGFA 全 TME 网络），针对高入度接收节点自动启用**分层径向退距扇形箭头防叠算法**（`fan-spread staggered-tier`）、互反双边对称法向分离与径向零碰撞外旋标签（源自 Cai et al., *npj Precision Oncology* 2026 SFig. 5D）。注意：当前实现仅绘制非自环边（`source != target`），自环边不予渲染。

## 不适用

不适用于 8–15 节点双队列并排计数/权重对比圆环（请使用同槽位默认模板 `cellchat-zero-collision-circle`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-cell-communication]]，按老板 `e1028` 决议作为 `(cell-cell-communication, network)` 槽位 `variant (gold)` 与默认 `cellchat-zero-collision-circle` 共存；绑定标准接口 [[interfaces/cellchat-lr-table]]。

## 数据要求

### lr_table（cellchat-lr-table.csv）：高密度定向 CellChat 配受体互作表 [[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| source | str | 必需 | 信号发出细胞类型（Sender） |
| target | str | 必需 | 信号接收细胞类型（Receiver） |
| ligand | str | 必需 | 配体基因或复合物名称 |
| receptor | str | 必需 | 受体基因或复合物名称 |
| pathway_name | str | 必需 | 所属信号通路名称 |
| prob | float | 必需 | 通讯互作概率或强度值 |
| pval | float | 必需 | 置换检验 P 值 |
| group | str | 可选 | 比较条件或分组（多组 CellChat 比较时必填） |

### 可覆盖的 style

- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
