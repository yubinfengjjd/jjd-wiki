---
type: interface
slug: cellchat-signaling-role-table
title: 细胞通讯通路发出与接收角色强度长表
columns:
  pathway:
    type: str
    description: 细胞通讯信号通路名称
    required: true
  cell_type:
    type: str
    description: 细胞类型或亚群名称
    required: true
  role:
    type: str
    description: 信号角色方向（outgoing 或 incoming）
    required: true
  strength:
    type: float
    description: 上游网络中心性计算得到的非负有限信号强度（outdeg / indeg）
    required: true
  cell_type_order:
    type: int
    description: 可选细胞亚群列显示顺序（正整数，从 1 起）
    required: false
  pathway_order:
    type: int
    description: 可选信号通路行显示顺序（正整数，从 1 起）
    required: false
---
# 细胞通讯通路发出与接收角色强度长表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| pathway | str | 必需 | 细胞通讯信号通路名称 |
| cell_type | str | 必需 | 细胞类型或亚群名称 |
| role | str | 必需 | 信号角色方向（outgoing 或 incoming） |
| strength | float | 必需 | 上游网络中心性计算得到的非负有限信号强度（outdeg / indeg） |
| cell_type_order | int | 可选 | 可选细胞亚群列显示顺序（正整数，从 1 起） |
| pathway_order | int | 可选 | 可选信号通路行显示顺序（正整数，从 1 起） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/cellchat-signaling-role-heatmap|细胞通讯发出与接收信号角色双联热图]]
<!-- facts:end -->

## 含义

一行代表一个 `(pathway, cell_type, role)` 在细胞通讯网络中心性分析（如 `CellChat::netAnalysis_computeCentrality`）中的发出（`outgoing`）或接收（`incoming`）信号强度。与 `celltype-interaction-count-matrix`（`sender × receiver` 整数配对计数方阵）及 `cellchat-lr-table`（逐配受体对概率明细表）严格区分。联合键 `(pathway, cell_type, role)` 必须唯一且 `strength >= 0`。文件名固定为 `cellchat-signaling-role-table.csv`。

<!-- user:start -->
<!-- user:end -->
