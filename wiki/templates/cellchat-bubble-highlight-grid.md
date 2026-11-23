---
type: template
id: cellchat-bubble-highlight-grid
title: CellChat 网格线+暗红高亮关键配受体通讯气泡图
status: ready
layouts: []
sources:
- methods/cell-cell-communication
panels: []
language: r
primary_method: cell-cell-communication
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- bubble
keywords:
- cellchat
- bubble
- ligand-receptor
- highlight
- ggtext
- grid
favorite: false
---
# CellChat 网格线+暗红高亮关键配受体通讯气泡图

![[templates/cellchat-bubble-highlight-grid/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/bubble]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

在带清晰内部浅灰网格与黑色外框的 CellChat 配受体通讯气泡图中，通过 `ggtext` 自动将重点研究的配受体对（如 ANXA1–FPR3、TNFSF14–TNFRSF14）及核心细胞通讯行标为加粗暗红色。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 7O 风格。

## 不适用

无需特殊通路或通讯对红字强调的常规矩阵气泡图，可使用默认模板 [[templates/lr-bubble-matrix]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-cell-communication]]，槽位 `(cell-cell-communication, bubble)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### lr_pairs（cellchat_lr_bubble.csv）：CellChat 显著配体-受体通讯表（source, target, interaction_name_2, prob, pval） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
