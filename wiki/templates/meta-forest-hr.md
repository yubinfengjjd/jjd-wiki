---
type: template
id: meta-forest-hr
title: 多队列随机效应生存 Meta 分析森林图
status: ready
layouts: []
sources:
- methods/survival-prognosis-analysis
panels: []
language: python
primary_method: survival-prognosis-analysis
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- survival-analysis
- transcriptomics
chart_types:
- forest
keywords:
- meta-analysis
- forest-plot
- Hazard-Ratio
- DerSimonian-Laird
- I2
- PDAC
favorite: false
---
# 多队列随机效应生存 Meta 分析森林图

![[templates/meta-forest-hr/preview.png]]

<!-- facts:start -->
- 来源：[[methods/survival-prognosis-analysis|生存分析与临床预后建模]]
- 语言：python
- 标签：survival-analysis、transcriptomics
- 图型：[[chart-types/forest]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

基于多中心队列的 HR 与 95% CI，现场执行 DerSimonian-Laird 随机效应 Meta 合并，按权重绘制各队列方形效应量、置信区间、右侧数值/权重表、汇总菱形及 `I² / τ² / Q` 异质性检验指标。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 5E / Fig. S3L 风格。

## 不适用

单队列亚组森林图请使用同槽位默认模板 [[templates/subgroup-hazard-forest]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/survival-prognosis-analysis]]；在 `(survival-prognosis-analysis, forest)` 槽位设为 `style_tier: variant`，并与同槽位默认模板 [[templates/subgroup-hazard-forest]] 首标签对齐 `survival-analysis`。

## 数据要求

### cohorts（meta_cohorts_hr.csv）：多中心临床队列单变量/多变量 Cox 风险比与 95% CI 汇总表 （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"PDAC 9-Cohort LMIC Signature Meta-Analysis (Random Effects)"`
- `dpi`：`300`
- `width_in`：`7.8`
- `height_in`：`4.8`

## 使用记录

<!-- user:start -->
<!-- user:end -->
