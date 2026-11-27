---
type: template
id: km-paired-topbox-survminer
title: 双栏顶框分层KM生存曲线
status: ready
layouts: []
sources:
- methods/survival-prognosis-analysis
panels: []
language: r
primary_method: survival-prognosis-analysis
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- transcriptomics
- multi-omics
chart_types:
- km-curve
keywords:
- Kaplan-Meier
- survminer
- stratified-survival
- top-strip-box
- log-rank
- 铁律7
favorite: false
---
# 双栏顶框分层KM生存曲线

![[templates/km-paired-topbox-survminer/preview.png]]

<!-- facts:start -->
- 来源：[[methods/survival-prognosis-analysis|生存分析与临床预后建模]]
- 语言：r
- 标签：transcriptomics、multi-omics
- 图型：[[chart-types/km-curve]]
- 输入接口：[[interfaces/survival-time-event-group|个体随访生存表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

基于原生 `survminer::ggsurvplot` + `survival::survfit` 驱动单层或多层并排（如 pN0 vs pN1 或多临床分期）Kaplan-Meier 生存曲线，配有经典白底纯黑框粗斜体顶栏、等字号内嵌线段图例、log-rank 斜体 P 值标注及陡降曲线自动右上角避让逻辑，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 5G/H 铁律 7 标杆画风。

## 不适用

不适用于必须在底部附带大篇幅多行 Risk Table 数字矩阵的宽幅单栏生存图（请使用带 Risk Table 变体模板）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/survival-prognosis-analysis]]，经老板批准以铁律 7 `craft_tier: gold` 竞选升级 `(survival-prognosis-analysis, km-curve)` 槽位默认模板（取代 `km-survival-curve`）；绑定标准接口 [[interfaces/survival-time-event-group]]；真实小样本取自 PMC13788201 `fig05_survival_data.tsv`。

## 数据要求

### survival_table（survival-time-event-group.csv）：临床生存时间、结局事件、高低分组及可选分层面（stratum）标准表（time, event, group, [stratum]） [[interfaces/survival-time-event-group|个体随访生存表]]

| 列 | 类型 | 含义 |
|---|---|---|
| time | float | 随访时间（单位由作者给定，如月），≥0 |
| event | int | 结局事件：1 = 发生（死亡/复发），0 = 删失 |
| group | str | 分组标签；因子顺序由 style.levels 显式给出，否则按出现顺序 |

### 可覆盖的 style

- `width`：`5.6`
- `height`：`4.1`
- `dpi`：`300`
- `xlab`：`"Time (months)"`
- `ylab`：`"OS"`
- `stratum_title`：`"Overall"`
- `palette`：`["#CC2E2B", "#1D70B8", "#2CA02C", "#9467BD"]`
- `censor_size`：`3.8`
- `font_size`：`11.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
