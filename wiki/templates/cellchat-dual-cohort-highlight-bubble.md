---
type: template
id: cellchat-dual-cohort-highlight-bubble
title: 跨双队列配受体通讯概率对比气泡图（支持双色标高亮）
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
- bubble
keywords:
- cellchat
- ligand-receptor
- dual-cohort
- highlight-bubble
- diverging-sequential
favorite: false
---
# 跨双队列配受体通讯概率对比气泡图（支持双色标高亮）

![[templates/cellchat-dual-cohort-highlight-bubble/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/bubble]]
- 输入接口：[[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于跨双队列/多条件（如 `Tumor(LN+)` vs `Tumor(LN−)`）对比具体配受体对的通讯概率与显著性层级，横向翻转排布长配受体复合物名，支持 `palette='diverging'`（蓝白红）与 `palette='sequential'`（绿青深蓝）双色标，并可通过 `highlight_regex` 以暗红粗体高亮核心通路对（如 `SPP1-CD44`），对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 4C–D 铁律 7 标杆画风。

## 不适用

不适用于单队列多发送者→单接收者的纵向气泡对照网格（请使用同槽位 `cellchat-bubble-highlight-grid`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/cell-cell-communication]]，作为 `(cell-cell-communication, bubble)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/cellchat-lr-table]]；真实小样本取自 PMC13788201 `fig04_cellchat_lr_spp1_to_tm4sf1.tsv`。

## 数据要求

### lr_table（cellchat-lr-table.csv）：多条件/队列配受体通讯概率与 P 值标准表（source, target, ligand, receptor, prob, pval, group） [[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]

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
- `palette`：`"diverging"`
- `highlight_regex`：`"^SPP1\\s*-"`
- `width_in`：`8.4`
- `height_in`：`3.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
