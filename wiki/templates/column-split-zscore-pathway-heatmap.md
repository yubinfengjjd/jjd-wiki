---
type: template
id: column-split-zscore-pathway-heatmap
title: 多块列拆分功能基因与 PROGENy 通路 Z-score 热图
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- complexheatmap
- column-split
- zscore
- progeny
- functional-genes
favorite: false
---
# 多块列拆分功能基因与 PROGENy 通路 Z-score 热图

![[templates/column-split-zscore-pathway-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/render-group-heatmap|分组热图长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞功能基因模块（支持按 `matrix` 列自动拆分 Chemokines / MHC-I / MHC-II 等多块顶部类目标题）以及单块 PROGENy 14 通路活性 Z-score 矩阵热图（源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2D–E / 4D–E / 5D–E）。

## 不适用

不适用于需要左侧堆叠组成流带与双色阶混合轨道的复合面板（请使用 `dual-scale-pathway-comp-heatmap`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/gene-set-scoring]]，作为 `(gene-set-scoring, heatmap)` 槽位 `variant (gold)` 与 `dual-scale-pathway-comp-heatmap` 共存；绑定标准接口 [[interfaces/render-group-heatmap]]。

## 数据要求

### group_heatmap（render-group-heatmap.csv）：单块或多块列拆分功能基因/PROGENy Z-score 热图长表 [[interfaces/render-group-heatmap|分组热图长表]]

| 列 | 类型 | 含义 |
|---|---|---|
| matrix | str | 分组变量/矩阵名，如 CellType；同一 feature 可出现在多个矩阵 |
| feature | str | 基因或元数据特征标识；行键是 matrix×feature×group，同一 feature 在同一矩阵内按每个 group 出现一次，也可出现在多个矩阵 |
| group | str | 列分组/细胞类型；同一 group 在同一矩阵内按每个 feature 出现一次 |
| value | float | 聚合后的表达值，已按 exp_method 变换（如 zscore） |
| percent | float | 该组中逐细胞表达值（经原调用声明的 lib_normalize 后、聚合/zscore 前）> exp_cutoff 的细胞比例，0–1；不是对聚合 value 列取阈值 |
| matrix_order | int | 矩阵显示顺序，正整数从 1 起，可不连续 |
| group_order | int | 同一矩阵内列顺序，正整数从 1 起，可不连续 |
| feature_order | int | 行顺序，正整数从 1 起，可不连续；同一 feature 在各矩阵保持一致 |

### 可覆盖的 style

- `z_clip`：`2.5`
- `legend_title`：`"Z-score"`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
