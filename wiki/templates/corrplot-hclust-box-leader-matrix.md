---
type: template
id: corrplot-hclust-box-leader-matrix
title: 全对称 corrplot 层次聚类黑框与右侧引线相关矩阵图
status: draft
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

- `corr_matrix`（`render-correlation-heatmap.csv`）：[[interfaces/render-correlation-heatmap|相似度矩阵长表]]（对称方阵 `row, column, similarity`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
