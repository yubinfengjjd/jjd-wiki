---
type: template
id: cellchat-zero-collision-circle
title: 细胞通讯零碰撞定向圆环网络图（计数与权重双模式）
status: draft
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
- network
keywords:
- cellchat
- circle-network
- zero-collision
- interaction-count
- interaction-weight
favorite: false
---
# 细胞通讯零碰撞定向圆环网络图（计数与权重双模式）

![[templates/cellchat-zero-collision-circle/preview.png]]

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

适用于细胞通讯网络全局结构对比，显式支持两种单格模式：① `mode='count'` 多队列并排定向计数对比圆环；② `mode='weight'` 单队列加权枢纽圆环（小权重自动标示 `×10⁻²`）；全部节点标签按极角外推径向排布实现与箭头/节点的零碰撞，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 4A–B 铁律 7 标杆画风。

## 不适用

不适用于展示外轨表达热图+多轨环形弦图（请使用 `(cell-cell-communication, chord)` 默认模板 `cellchat-circos-multi`）或具体配受体对明细（请使用 `cellchat-dual-cohort-highlight-bubble`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/cell-cell-communication]]，填补空白槽位 `(cell-cell-communication, network)` 设为 `style_tier: default` (`craft_tier: gold`)，不触碰 `chord` 槽旧默认 `cellchat-circos-multi`；绑定标准接口 [[interfaces/cellchat-lr-table]]；真实小样本取自 PMC13788201 `fig04_cellchat_net_counts.tsv` + `fig04_cellchat_net_weights.tsv`。

## 数据要求

- `lr_table` → 标准接口 [[interfaces/cellchat-lr-table]]（必需）：细胞通讯配受体互作标准表（支持多 group 计数对比环与单队列权重枢纽环双模式）

### 可覆盖的 style

- `title`：`""`
- `mode`：`"count"`
- `width_in`：`6.8`
- `height_in`：`3.8`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
