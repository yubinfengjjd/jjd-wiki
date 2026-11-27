---
type: template
id: ml-multimodel-pr-curve
title: 多模型PR曲线+精确AUPRC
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
- PR-curve
- AUPRC
- precision-recall
- multi-model
- binary-classification
- 铁律7
favorite: false
---
# 多模型PR曲线+精确AUPRC

![[templates/ml-multimodel-pr-curve/preview.png]]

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

适用于正负样本不平衡或高召回敏感场景的多模型 Precision-Recall 曲线对比，内置精确梯形 AUPRC 计算、阳性率基线虚线、自适应 Y 轴下限与按患病率自动切换左下/右上空白角位图例，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7D 铁律 7 标杆画风。

## 不适用

不适用于纯 FPR vs TPR 灵敏度/特异度评价（请使用 `ml-multimodel-roc-panel`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/ml-consensus-binary-benchmark]]，作为 `(binary-ml-benchmark, roc)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_top5_roc_pr_dca_cal_thresh.tsv`。

## 数据要求

- `predictions` → 标准接口 [[interfaces/binary-ml-predictions]]（必需）：多模型 PR 曲线坐标（curve_type='pr'）或逐样本预测概率表（y_true, y_prob）

### 可覆盖的 style

- `width`：`3.8`
- `height`：`4.0`
- `dpi`：`300`
- `title`：`"Top-5 ML PR (Test)"`
- `cohort`：`""`
- `palette`：`["#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2", "#CC79A7"]`
- `max_models`：`8`
- `ylim_min`：`-1`
- `font_size`：`10.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
