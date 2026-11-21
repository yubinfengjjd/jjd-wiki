---
type: template
id: spatial-lr-coloc-dual
title: 空间配受体四态共定位与连续互作评分双联图
status: ready
layouts: []
sources:
- methods/cell-cell-communication
panels: []
language: python
primary_method: cell-cell-communication
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- spatial-map
keywords:
- SEMA3A
- NRP1
- spatial-colocalization
- ligand-receptor
- Visium
- CellChat
favorite: false
---
# 空间配受体四态共定位与连续互作评分双联图

![[templates/spatial-lr-coloc-dual/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/spatial-map]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

双联呈现单张 Visium 切片上的关键配受体对空间验证：左图按 `Both / Ligand+ / Receptor+ / Neither` 四态高亮共定位热点，右图以 `inferno` 连续色阶展示配受体空间互作得分。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 5J 风格。

## 不适用

仅展示无空间坐标的单细胞配受体通讯矩阵时，请使用 [[templates/lr-bubble-matrix]] 或 [[templates/cellchat-signaling-ring]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/cell-cell-communication]]，占用新建槽位 `(cell-cell-communication, spatial-map)` 设为 `style_tier: default`。

## 数据要求

### spots（spatial_lr_coloc_spots.csv）：Visium 切片 spot 坐标、配受体四态分类与连续空间互作强度表 （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `left_title`：`"GSM8452857 · SEMA3A / NRP1 Co-localization"`
- `right_title`：`"Spatial SEMA3A–NRP1 Score"`
- `cmap`：`"inferno"`
- `spot_size`：`22.0`
- `dpi`：`300`
- `width_in`：`8.4`
- `height_in`：`4.4`

## 使用记录

<!-- user:start -->
<!-- user:end -->
