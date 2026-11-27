---
type: template
id: scdist-perturbation-ci-forest
title: 单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）
status: ready
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- forest
keywords:
- scdist
- forest-plot
- confidence-interval
- perturbation-distance
- cell-subtypes
favorite: false
---
# 单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）

![[templates/scdist-perturbation-ci-forest/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/forest]]
- 输入接口：[[interfaces/subgroup-effect-table|亚组效应量汇总表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]]（ready） · [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（ready） · [[methods/survival-prognosis-analysis|生存分析与临床预后建模]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于展示多细胞亚群在两组条件间的转录组扰动距离（如 `scDist` `Dist.`）或效应量点估计及 95% 置信区间，采用虚线横向导引线、大号饱和黑描边圆点、右侧纯黑斜体显著性标注与可选焦点行暗红高亮，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 3E 铁律 7 标杆画风。

## 不适用

不适用于需要左侧并排多列临床特征表与超界截断箭头的 Cox/Logistic 回归森林图（请使用 `subgroup-hazard-forest` 或 `aligned-table-arrow-forest`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/differential-expression]]，填补空白槽位 `(differential-expression, forest)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/subgroup-effect-table]]；真实小样本取自 PMC13788201 `fig03_myeloid_scdist.tsv`。

## 数据要求

### effect_table（subgroup-effect-table.csv）：细胞亚群扰动距离点估计、95% 置信区间与显著性标签汇总表 [[interfaces/subgroup-effect-table|亚组效应量汇总表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| label | str | 必需 | 行标签；亚组标题行与亚组行按显示顺序排列，前导空格保留为缩进 |
| estimate | float | 必需 | 效应量点估计（HR/OR 等比值）；标题行留空 |
| lower | float | 必需 | 95% CI 下限；标题行留空 |
| upper | float | 必需 | 95% CI 上限；标题行留空 |
| n | int | 可选 | 该行样本数，可选 |
| percent | float | 可选 | 该行样本占比（0–100），可选；给出时用于方块大小 |
| p | str | 可选 | P 值文本（如交互作用 P），可选，原样显示 |

### 可覆盖的 style

- `title`：`""`
- `highlight_rows`：`[]`
- `width_in`：`3.8`
- `height_in`：`5.2`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
