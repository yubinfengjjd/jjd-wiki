---
type: template
id: ml-multimodel-roc-panel
title: 多模型ROC+下三角阶梯AUC
status: draft
layouts: []
sources:
- methods/ml-consensus-binary-benchmark
panels: []
language: r
primary_method: ml-consensus-binary-benchmark
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- 机器学习
- multi-omics
chart_types:
- roc
keywords:
- ROC
- multi-model
- AUROC
- staircase-legend
- binary-classification
- 铁律7
favorite: false
---
# 多模型ROC+下三角阶梯AUC

![[templates/ml-multimodel-roc-panel/preview.png]]

<!-- facts:start -->
- 来源：[[methods/ml-consensus-binary-benchmark|methods/ml-consensus-binary-benchmark]]
- 语言：r
- 标签：机器学习、multi-omics
- 图型：[[chart-types/roc]]
- 输入接口：[[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于同一验证集上横向对比 2–8 个二分类机器学习模型的 ROC 曲线，自动按文本长度从短到长阶梯排布右下三角区同色粗体 AUROC 行，杜绝文字碰对角线或曲线，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7C 铁律 7 标杆画风。

## 不适用

不适用于带单模型 Bootstrap 阴影带的详细展示（请使用 `ml-single-roc-bootstrap-ci`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/ml-consensus-binary-benchmark]]，作为 `(binary-ml-benchmark, roc)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_top5_roc_pr_dca_cal_thresh.tsv`。

## 数据要求

- `predictions` → 标准接口 [[interfaces/binary-ml-predictions]]（必需）：多模型 ROC 曲线坐标（curve_type='roc'）或逐样本预测概率表（y_true, y_prob）

### 可覆盖的 style

- `width`：`3.8`
- `height`：`4.0`
- `dpi`：`300`
- `title`：`"Top-5 ML ROC (Test)"`
- `cohort`：`""`
- `palette`：`["#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2", "#CC79A7"]`
- `max_models`：`8`
- `font_size`：`10.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
