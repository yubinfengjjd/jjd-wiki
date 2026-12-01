---
type: template
id: batch-umap-ratio-patient-prop-panel
title: 批次 UMAP 与组织占比柱及患者级比例箱线组合图
status: ready
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- boxplot
keywords:
- batch-umap
- tissue-ratio
- patient-proportion
- boxplot-jitter
- bh-stars
favorite: false
---
# 批次 UMAP 与组织占比柱及患者级比例箱线组合图

![[templates/batch-umap-ratio-patient-prop-panel/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/boxplot]]
- 输入接口：[[interfaces/render-umap-groups|UMAP 坐标与分组表]] · [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞谱系批次融合质控与跨组织比例统计联展：左为批次着色 UMAP（`tidydr` 角标 L 轴），中为 100% 堆叠组织占比柱，右为患者级比例箱线+散点并标示 BH 显著性星号，内置双轴 `> 20 pt` 净距隔离防 `100%` 与 `0.00` 撞车（填补 `(cell-proportion-composition, boxplot)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 SFig. 2A / 4A / 5A）。

## 不适用

不适用于仅展示单变量流带堆叠条的简化组成图（请使用 `cell-prop-flow-bar`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-proportion-composition]]，填补空白槽位 `(cell-proportion-composition, boxplot)` 设为首任 `default (gold)`；绑定标准接口 [[interfaces/render-umap-groups]] 与 [[interfaces/cell-proportion-stats]]。

## 数据要求

### umap_batches（render-umap-groups.csv）：单细胞 UMAP 坐标与批次来源表 [[interfaces/render-umap-groups|UMAP 坐标与分组表]]

| 列 | 类型 | 含义 |
|---|---|---|
| cell_id | str | 细胞标识；同一图内唯一 |
| umap_1 | float | UMAP 第一维坐标 |
| umap_2 | float | UMAP 第二维坐标 |
| group | str | 分组或细胞类型；用于着色、包络和标签 |

### prop_stats（cell-proportion-stats.csv）：患者级亚群比例与组织占比统计表 [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]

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
