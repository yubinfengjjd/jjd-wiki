---
type: template
id: borderless-violin-pointrange
title: 无描边纯色小提琴与内嵌点须均值标准差图（顶标注中位数）
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- violin
keywords:
- violin
- pointrange
- borderless
- median-label
- gene-set-scoring
favorite: false
---
# 无描边纯色小提琴与内嵌点须均值标准差图（顶标注中位数）

![[templates/borderless-violin-pointrange/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/violin]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞通路打分、干性潜能（CytoTRACE2）或模块活性（UCell/AUCell）的多亚群分布对比，采用无外描边纯色饱和小提琴、内嵌纯黑圆点均值与 ±SD 须线、顶部精确中位数标注与开放经典轴（兼容零方差极端组与真上标 `+`），对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 2J–K / Fig. 3J–K 铁律 7 标杆画风。

## 不适用

不适用于双条件左右对称拼合半小提琴对比（请使用 `split-half-violin-pointrange`）或需要单点抖动蜜蜂群的小样本队列比较（请使用 `beeswarm-median-iqr-brackets`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/gene-set-scoring]]，以铁律 7 `craft_tier: gold` 竞选升级 `(gene-set-scoring, violin)` 槽位默认模板（取代黑描边加白箱线旧版 `pathway-stat-violin`）；绑定标准接口 [[interfaces/render-grouped-values]]；真实小样本取自 PMC13788201 `fig02_cytotrace2.tsv`。

## 数据要求

### grouped_values（render-grouped-values.csv）：分组细胞级/样本级连续打分数值表（celltype, group, value） [[interfaces/render-grouped-values|分组细胞级数值表]]

| 列 | 类型 | 含义 |
|---|---|---|
| celltype | str | 细胞类型或类别；x 轴 |
| group | str | 比较组；用于小提琴/箱线/散点分组 |
| value | float | 细胞级或样本级数值；采样单位由课题说明 |

### 可覆盖的 style

- `title`：`""`
- `width_in`：`5.2`
- `height_in`：`4.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
