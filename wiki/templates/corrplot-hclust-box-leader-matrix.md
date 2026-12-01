---
type: template
id: corrplot-hclust-box-leader-matrix
title: 全对称 corrplot 层次聚类黑框与右侧引线相关矩阵图
status: ready
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- corrplot
- hclust
- addrect
- leader-labels
- ecotype
favorite: false
---
# 全对称 corrplot 层次聚类黑框与右侧引线相关矩阵图

![[templates/corrplot-hclust-box-leader-matrix/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/render-correlation-heatmap|相似度矩阵长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于肿瘤微环境跨队列细胞丰度相关性与共生态模块（Ecotype）识别，直接调用原生 `corrplot::corrplot(type="full", order="hclust", addrect=k)` 绘制全对称相关矩阵与对角聚簇黑框，并在右侧绘制等距零碰撞虚线引出标签（源自 Cai et al., *npj Precision Oncology* 2026 Fig. 3A，同时激活现网空接口 `render-correlation-heatmap`）。

## 不适用

不适用于非对称行×列矩形表达热图或 Ro/e 组织偏好矩阵（请使用 `roe-centered-colorbar-heatmap`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-proportion-composition]]，挂接已注册图型 `heatmap` 作为 `(cell-proportion-composition, heatmap)` 槽位 `variant (gold)` 与 Ro/e 默认共存；绑定标准接口 [[interfaces/render-correlation-heatmap]]。

## 数据要求

### corr_matrix（render-correlation-heatmap.csv）：对称相关矩阵长表 [[interfaces/render-correlation-heatmap|相似度矩阵长表]]

| 列 | 类型 | 含义 |
|---|---|---|
| row | str | 行标签（查询细胞/组）；与 column 组成完整矩阵 |
| column | str | 列标签（参考细胞/组）；与 row 组成完整矩阵 |
| similarity | float | 已计算的相似度；模板不重算 |
| row_group | str | 行分组注释；每个 row 一个值 |
| column_group | str | 列分组注释；每个 column 一个值 |
| row_order | int | 行顺序；从 1 起 |
| column_order | int | 列顺序；从 1 起 |

### 可覆盖的 style

- `addrect`：`null`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
