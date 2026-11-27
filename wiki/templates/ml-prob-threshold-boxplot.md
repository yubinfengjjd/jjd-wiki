---
type: template
id: ml-prob-threshold-boxplot
title: 预测概率空心箱线+冻结阈值
status: draft
layouts: []
sources:
- methods/ml-consensus-binary-benchmark
panels: []
language: r
primary_method: ml-consensus-binary-benchmark
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- 机器学习
- multi-omics
chart_types:
- boxplot
keywords:
- probability-boxplot
- frozen-threshold
- Wilcoxon
- binary-classification
- 铁律7
favorite: false
---
# 预测概率空心箱线+冻结阈值

![[templates/ml-prob-threshold-boxplot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/ml-consensus-binary-benchmark|methods/ml-consensus-binary-benchmark]]
- 语言：r
- 标签：机器学习、multi-omics
- 图型：[[chart-types/boxplot]]
- 输入接口：[[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于直观检视二分类模型在训练/内测/外部独立队列上两类样本的预测概率分离度与跨队列阈值漂移，采用无上右框开放轴空心彩色箱线+散点、水平虚线冻结阈值及顶部纯黑 Wilcoxon P 值括号，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7H/K/N 铁律 7 标杆画风。

## 不适用

不适用于 3 组及以上多分类丰度比较（请使用 `beeswarm-median-iqr-brackets`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/ml-consensus-binary-benchmark]]，填补空白槽位 `(binary-ml-benchmark, boxplot)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_best_model_preds_cm.tsv`。

## 数据要求

- `predictions` → 标准接口 [[interfaces/binary-ml-predictions]]（必需）：单模型逐样本真实二分类标签、预测概率与冻结判定阈值标准表（cohort, model_id, y_true, y_prob, [threshold]）

### 可覆盖的 style

- `width`：`3.2`
- `height`：`3.6`
- `dpi`：`300`
- `title`：`"TCGA (Training)"`
- `cohort`：`""`
- `model_id`：`""`
- `neg_label`：`"pN0"`
- `pos_label`：`"pN1"`
- `palette`：`["#4A81B0", "#D86843"]`
- `font_size`：`10.6`

## 使用记录

<!-- user:start -->
<!-- user:end -->
