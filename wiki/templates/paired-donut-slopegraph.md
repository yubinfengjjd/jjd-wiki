---
type: template
id: paired-donut-slopegraph
title: 顶部双甜甜圈配对组织比例斜率对比图
status: ready
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- stacked-bar-flow
- ring
keywords:
- slopegraph
- donut
- paired-tissue
- proportion
- pb-vs-synovium
favorite: false
---
# 顶部双甜甜圈配对组织比例斜率对比图

![[templates/paired-donut-slopegraph/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/stacked-bar-flow]] · [[chart-types/ring]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

在顶部以两个并排甜甜圈图直观展示两种组织/状态（如外周血 PB 与靶器官滑膜 Synovium）的细胞谱系构成，下方以配对连线斜率图精确刻画各谱系的升降幅度。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 1K 风格。

## 不适用

比较 3 个以上连续时间点或样本级统计显著性时，改用 [[templates/cell-prop-flow-bar]] 或 [[templates/stage-boxplot-jitter-sig]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-proportion-composition]]，槽位 `(cell-proportion-composition, stacked-bar-flow)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### proportions（paired_tissue_slope.csv）：两种组织/状态下各细胞谱系的比例长表（major_lineage, tissue, prop） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
