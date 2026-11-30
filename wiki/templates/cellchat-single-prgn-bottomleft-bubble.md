---
type: template
id: cellchat-single-prgn-bottomleft-bubble
title: 单队列 PRGn 黑描边 CellChat 气泡图（左下双列同源尺寸）
status: draft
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
- cellchat
- communication
chart_types:
- bubble
keywords:
- cellchat
- prgn-bubble
- bottom-left-legend
- size-parity
- superscript
favorite: false
---
# 单队列 PRGn 黑描边 CellChat 气泡图（左下双列同源尺寸）

![[templates/cellchat-single-prgn-bottomleft-bubble/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：r
- 标签：single-cell、cellchat、communication
- 图型：[[chart-types/bubble]]
- 输入接口：[[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单队列 Sender→Target × 配受体对通讯概率矩阵：采用 PRGn 黑描边气泡（`shape=21, stroke=0.55`）、支持 `CD8⁺/CD4⁺` 真矢量上标与红色行高亮、铁律 8B 四维左下角空白区双列纵排图例（`leg_order="prob_left"|"cbar_left"` 可切），并在运行时强制断言数据区与图例 `prob` 圆点尺寸误差 `< 1e-6`（源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2K / 5J / 6C / 6F / SFig. 6D）。

## 不适用

不适用于跨双队列并排高亮对比气泡图（请使用同槽位默认模板 `cellchat-dual-cohort-highlight-bubble`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-cell-communication]]，作为 `(cell-cell-communication, bubble)` 槽位 `variant (gold)` 与双队列默认 `cellchat-dual-cohort-highlight-bubble` 共存；绑定标准接口 [[interfaces/cellchat-lr-table]]。

## 数据要求

- `lr_table`（`cellchat-lr-table.csv`）：[[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]（`source, target, ligand, receptor, pathway_name, prob, pval`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
