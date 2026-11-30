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
  ph_p:
    type: float
    description: Cox 模型 Schoenfeld 比例风险假设检验 P 值，可选
    required: false
  ph_violated:
    type: str
    description: 是否违背比例风险假设（"true"/"false"，true 时允许恒定 estimate/lower/upper 留空，以灰斜线影格标示），可选
    required: false
  rmst_diff_5yr:
    type: float
    description: PH 违背时的 5 年限制平均生存时间差（RMST difference），可选
    required: false
  tt_slope:
    type: float
    description: PH 违背时的时变系数 tt() 斜率，可选
    required: false
  model_n:
    type: int
    description: 多因素生存模型实际纳入样本数，可选
    required: false
  events:
    type: int
    description: 多因素生存模型实际终点事件数，可选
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
| ph_p | float | 可选 | Cox 模型 Schoenfeld 比例风险假设检验 P 值，可选 |
| ph_violated | str | 可选 | 是否违背比例风险假设（"true"/"false"，true 时允许恒定 estimate/lower/upper 留空，以灰斜线影格标示），可选 |
| rmst_diff_5yr | float | 可选 | PH 违背时的 5 年限制平均生存时间差（RMST difference），可选 |
| tt_slope | float | 可选 | PH 违背时的时变系数 tt() 斜率，可选 |
| model_n | int | 可选 | 多因素生存模型实际纳入样本数，可选 |
| events | int | 可选 | 多因素生存模型实际终点事件数，可选 |

- 产出方法：[[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]] · [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]] · [[methods/survival-prognosis-analysis|生存分析与临床预后建模]]
- 读取方法：无
- 使用的模板：[[templates/aligned-table-arrow-forest|表图锁行截断箭头森林图]] · [[templates/scdist-perturbation-ci-forest|单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）]] · [[templates/stacked-cox-phhatch-roe-heatmap|三段纵向对齐 Cox 生存 PH 斜线与双层 Ro/e 热图]]
<!-- facts:end -->

## 含义

一行是森林图或集群生存热图的一行：亚组标题行（如 Age，效应量留空，可在 `p` 写交互 P）、亚组行（如 <=65），或细胞亚群连续丰度多因素 Cox 汇总行。行序就是显示顺序，`label` 的前导空格保留为缩进。`estimate/lower/upper` 是上游给定的比值（如 HR/OR）及 95% CI，模板不重算；热图场景所需的 `log2_hr` 可由 `log2(estimate)` 直接派生。当 `ph_violated = true`（比例风险假设违背）时，允许该行恒定风险比 `estimate/lower/upper` 留空（NA），由热图以灰斜线影格标示并在伴随说明或辅助列给出 `rmst_diff_5yr`（5 年限制平均生存时间差）或 `tt_slope`（时变斜率），同时通过 `model_n` 与 `events` 记录真实建模样本量与事件数。`percent` 为 0–100 的占比，用于方块大小。与 survival-time-event-group 的区别：这里不含个体随访数据。

<!-- user:start -->
<!-- user:end -->
