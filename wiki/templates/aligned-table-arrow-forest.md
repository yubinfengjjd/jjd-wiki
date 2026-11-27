---
type: template
id: aligned-table-arrow-forest
title: 表图锁行截断箭头森林图
status: draft
layouts: []
sources:
- methods/survival-prognosis-analysis
panels: []
language: r
primary_method: survival-prognosis-analysis
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- transcriptomics
- multi-omics
chart_types:
- forest
keywords:
- forest-plot
- OR
- HR
- truncation-arrow
- table-aligned
- subgroup
- 铁律7
favorite: false
---
# 表图锁行截断箭头森林图

![[templates/aligned-table-arrow-forest/preview.png]]

<!-- facts:start -->
- 来源：[[methods/survival-prognosis-analysis|生存分析与临床预后建模]]
- 语言：r
- 标签：transcriptomics、multi-omics
- 图型：[[chart-types/forest]]
- 输入接口：[[interfaces/subgroup-effect-table|亚组效应量汇总表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]]（ready） · [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（ready） · [[methods/survival-prognosis-analysis|生存分析与临床预后建模]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单/多因素 Logistic OR 或 Cox HR 回归及临床亚组效应量森林图，采用 62:38 紧凑锁行表+图布局，显著行（P<0.05）自动通栏加粗并标暗红圆点，超出 x_cap 极宽置信区间自动绘制粗黑右截断箭头防止压缩其余区间，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 5I/J 铁律 7 标杆画风。

## 不适用

不适用于只需单列点须展示而不需左侧 P 值与效应量数值表的细胞亚群扰动森林图（请使用 `scdist-perturbation-ci-forest`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/survival-prognosis-analysis]]，作为 `(survival-prognosis-analysis, forest)` 槽位铁律 7 `variant (gold)`（完整保留既有 Cox HR 默认模板）；绑定标准接口 [[interfaces/subgroup-effect-table]]；真实小样本取自 PMC13788201 `fig05_logistic_or_forest.tsv`。

## 数据要求

- `effect_table` → 标准接口 [[interfaces/subgroup-effect-table]]（必需）：临床变量效应量（OR/HR/RR）、95% 置信区间与显著性 P 值汇总表（label, estimate, lower, upper, [n, percent, p]）

### 可覆盖的 style

- `width`：`7.4`
- `height`：`4.3`
- `dpi`：`300`
- `effect_label`：`"OR"`
- `forest_title`：`"Odds Ratio (60-mo OS)"`
- `null_value`：`1.0`
- `x_cap`：`25.0`
- `sig_color`：`"#BC3C29"`
- `ns_color`：`"#0072B5"`
- `font_size`：`12.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
