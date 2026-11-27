---
type: template
id: cellchat-zero-collision-circle
title: 细胞通讯零碰撞定向圆环网络图（计数与权重双模式）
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

### lr_table（cellchat-lr-table.csv）：细胞通讯配受体互作标准表（支持多 group 计数对比环与单队列权重枢纽环双模式） [[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]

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

- `title`：`""`
- `mode`：`"count"`
- `width_in`：`6.8`
- `height_in`：`3.8`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
