---
type: template
id: multivar-lm-adjusted-forest
title: 多变量线性回归Beta与FDR森林图
status: draft
layouts: []
sources:
- methods/regression-resampling-evaluation
panels: []
language: r
primary_method: regression-resampling-evaluation
style_tier: default
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- transcriptomics
- 实验统计
chart_types:
- forest
keywords:
- forest-plot
- linear-regression
- beta
- fdr
- multivariable
- null-zero
favorite: false
---
# 多变量线性回归Beta与FDR森林图

![[templates/multivar-lm-adjusted-forest/preview.png]]

<!-- facts:start -->
- 来源：[[methods/regression-resampling-evaluation|回归模型的重采样评估与折外预测]]
- 语言：r
- 标签：transcriptomics、实验统计
- 图型：[[chart-types/forest]]
- 输入接口：[[interfaces/linear-regression-forest-table|多变量线性回归 Beta 效应量森林表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于连续型临床指标或生物标志物的多变量协变量校正线性回归（`lm`）森林图，以专用接口强制声明加性系数 `beta`、`null_value = 0.0`（彻底隔离 `OR/HR` 的 `null = 1`）、`lower <= beta <= upper` 与多重校正 `fdr`，右侧锁行零重叠对齐 `P` 与 `FDR` 读数，显著行（`FDR < fdr_cutoff`）自动高亮。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) SFig. 9A 标杆工艺。

## 不适用

不适用于比值尺度（`OR`、`HR`、`RR`，无效线 `null = 1`）的生存或 Logistic 回归森林图（请使用 `aligned-table-arrow-forest`）。

## 知识关联检查

2026-12-04：归属主方法 [[methods/regression-resampling-evaluation]]，作为 `(regression-resampling-evaluation, forest)` 新槽位 `default (gold)` 模板；经 `rwiki check-dup` 确认与 `aligned-table-arrow-forest`（生存 `OR/HR`）和 `scdist-perturbation-ci-forest`（单细胞扰动）无冲突；绑定专用接口 [[interfaces/linear-regression-forest-table]]；已通过 1 行/14 行、全负/跨零/全正 Beta、区间合法性校验与长标签压测。

## 数据要求

### forest_table（linear-regression-forest-table.csv） [[interfaces/linear-regression-forest-table|多变量线性回归 Beta 效应量森林表]]

必填列：`label`, `beta`, `lower`, `upper`, `p_value`, `fdr`；可选列：`n`, `null_value`（默认 `0.0`）。

## 使用记录

<!-- user:start -->
<!-- user:end -->
