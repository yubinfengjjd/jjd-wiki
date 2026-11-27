---
type: template
id: rmda-dual-axis-dca
title: rmda双底轴临床决策曲线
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
- decision-curve
keywords:
- DCA
- decision-curve
- rmda
- cost-benefit-axis
- net-benefit
- 铁律7
favorite: false
---
# rmda双底轴临床决策曲线

![[templates/rmda-dual-axis-dca/preview.png]]

<!-- facts:start -->
- 来源：[[methods/ml-consensus-binary-benchmark|methods/ml-consensus-binary-benchmark]]
- 语言：r
- 标签：机器学习、multi-omics
- 图型：[[chart-types/decision-curve]]
- 输入接口：[[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

基于原生 `rmda::plot_decision_curve` + `rmda:::Add_CostBenefit_Axis` 渲染多模型标准化临床决策曲线（DCA），完整呈现 6 档 Cost:Benefit Ratio 次底轴，显式消费 `curve_role`（`model|treat_all|treat_none`）并自动向下延展 Y 轴覆盖负净获益尾部，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7E 铁律 7 标杆画风。

## 不适用

不适用于纯排序区分度评价（请使用 ROC/PR 模板）或校准度评价（请使用 `ml-decile-calibration-curve`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/ml-consensus-binary-benchmark]]，填补空白槽位 `(binary-ml-benchmark, decision-curve)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_top5_roc_pr_dca_cal_thresh.tsv`。

## 数据要求

- `predictions` → 标准接口 [[interfaces/binary-ml-predictions]]（必需）：多模型 DCA 净获益曲线标准表（curve_type='dca', curve_role in {model, treat_all, treat_none}, x_val, y_val）

### 可覆盖的 style

- `width`：`4.2`
- `height`：`4.1`
- `dpi`：`300`
- `title`：`""`
- `cohort`：`""`
- `palette`：`["#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2"]`
- `standardize`：`true`
- `ylim_min`：`-999`
- `font_size`：`10.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
