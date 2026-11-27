---
type: interface
slug: subgroup-effect-table
title: 亚组效应量汇总表
columns:
  label:
    type: str
    description: 行标签；亚组标题行与亚组行按显示顺序排列，前导空格保留为缩进
  estimate:
    type: float
    description: 效应量点估计（HR/OR 等比值）；标题行留空
  lower:
    type: float
    description: 95% CI 下限；标题行留空
  upper:
    type: float
    description: 95% CI 上限；标题行留空
  n:
    type: int
    description: 该行样本数，可选
    required: false
  percent:
    type: float
    description: 该行样本占比（0–100），可选；给出时用于方块大小
    required: false
  p:
    type: str
    description: P 值文本（如交互作用 P），可选，原样显示
    required: false
---
# 亚组效应量汇总表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| label | str | 必需 | 行标签；亚组标题行与亚组行按显示顺序排列，前导空格保留为缩进 |
| estimate | float | 必需 | 效应量点估计（HR/OR 等比值）；标题行留空 |
| lower | float | 必需 | 95% CI 下限；标题行留空 |
| upper | float | 必需 | 95% CI 上限；标题行留空 |
| n | int | 可选 | 该行样本数，可选 |
| percent | float | 可选 | 该行样本占比（0–100），可选；给出时用于方块大小 |
| p | str | 可选 | P 值文本（如交互作用 P），可选，原样显示 |

- 产出方法：[[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]] · [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]] · [[methods/survival-prognosis-analysis|生存分析与临床预后建模]]
- 读取方法：无
- 使用的模板：[[templates/aligned-table-arrow-forest|表图锁行截断箭头森林图]] · [[templates/scdist-perturbation-ci-forest|单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）]] · [[templates/subgroup-hazard-forest|亚组分析森林图]]
<!-- facts:end -->

## 含义

一行是森林图的一行：亚组标题行（如 Age，效应量留空，可在 `p` 写交互 P）或亚组行（如 <=65）。行序就是显示顺序，`label` 的前导空格保留为缩进。`estimate/lower/upper` 是上游给定的比值及 95% CI，模板不重算；`percent` 为 0–100 的占比，用于方块大小。与 survival-time-event-group 的区别：这里不含个体数据。

<!-- user:start -->
<!-- user:end -->
