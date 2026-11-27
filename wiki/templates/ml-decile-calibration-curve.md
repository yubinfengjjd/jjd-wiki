---
type: template
id: ml-decile-calibration-curve
title: 十分位校准曲线+左上框图例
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
- calibration
keywords:
- calibration
- decile
- predicted-vs-observed
- multi-model
- 铁律7
favorite: false
---
# 十分位校准曲线+左上框图例

![[templates/ml-decile-calibration-curve/preview.png]]

<!-- facts:start -->
- 来源：[[methods/ml-consensus-binary-benchmark|methods/ml-consensus-binary-benchmark]]
- 语言：r
- 标签：机器学习、multi-omics
- 图型：[[chart-types/calibration]]
- 输入接口：[[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于比较多个二分类模型预测概率与实际观察事件率的一致性（5/10 分箱校准曲线），配 45° 虚线理想对角线、方框等比画布及左上角紧凑白底黑框图例，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7G 铁律 7 标杆画风。

## 不适用

不适用于临床净获益决策分析（请使用 `rmda-dual-axis-dca`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/ml-consensus-binary-benchmark]]，填补空白槽位 `(binary-ml-benchmark, calibration)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_top5_roc_pr_dca_cal_thresh.tsv`。

## 数据要求

- `predictions` → 标准接口 [[interfaces/binary-ml-predictions]]（必需）：多模型校准分箱坐标（curve_type='calibration'）或逐样本预测概率表（按 n_bins 自动分箱）

### 可覆盖的 style

- `width`：`3.9`
- `height`：`3.9`
- `dpi`：`300`
- `title`：`"Calibration Curves (Test)"`
- `cohort`：`""`
- `palette`：`["#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2"]`
- `n_bins`：`10`
- `font_size`：`10.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
