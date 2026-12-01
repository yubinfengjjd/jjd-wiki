---
type: template
id: stacked-cox-phhatch-roe-heatmap
title: 三段纵向对齐 Cox 生存 PH 斜线与双层 Ro/e 热图
status: ready
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- roe
- cox-ph
- ph-hatch
- stacked-heatmap
- tissue-enrichment
favorite: false
---
# 三段纵向对齐 Cox 生存 PH 斜线与双层 Ro/e 热图

![[templates/stacked-cox-phhatch-roe-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/subgroup-effect-table|亚组效应量汇总表]] · [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞微环境谱系全景总结：将连续丰度多因素 Cox `log2(HR)`（含 PH 假设违背灰斜线影格与显著性星号）与多层级组织/分子亚型 `Ro/e` 格内数值热图按同一亚群列轴纵向对齐堆叠（源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2C / 4C / 5C 铁律 8 标杆画风）。

## 不适用

不适用于仅需单块 Ro/e 热图且不含生存回归轨的场景（请使用同槽位默认模板 `roe-centered-colorbar-heatmap`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-proportion-composition]]，作为 `(cell-proportion-composition, heatmap)` 槽位 `variant (gold)` 与单块默认 `roe-centered-colorbar-heatmap` 共存；绑定扩展标准接口 [[interfaces/subgroup-effect-table]]（支持 PH 违背留空与斜线影格）及 [[interfaces/cell-proportion-stats]]。

## 数据要求

### cox_effects（subgroup-effect-table.csv）：多因素连续丰度 Cox HR 及 PH 违背标志表 [[interfaces/subgroup-effect-table|亚组效应量汇总表]]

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

### roe_stats（cell-proportion-stats.csv）：多层级组织/亚型 Ro/e 偏好统计表 [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sample_id | str | 必需 | 样本编号；用于样本级独立统计与检验 |
| group | str | 必需 | 实验分组或组织来源（如 Control、Model） |
| cell_type | str | 必需 | 细胞类型或亚群名称 |
| count | int | 必需 | 该样本中该细胞类型的细胞计数 |
| proportion | float | 必需 | 该样本内该细胞类型的比例（0-1 小数，同样本之和为 1） |
| roe_value | float | 可选 | 组织或分组富集偏好比值 Ro/e（观测数/期望数） |
| p_adj | float | 可选 | 样本级组间比例差异检验校正后 P 值 |

### 可覆盖的 style

- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
