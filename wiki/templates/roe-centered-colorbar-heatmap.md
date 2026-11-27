---
type: template
id: roe-centered-colorbar-heatmap
title: 顶居中色条 Ro/e 与有符号 Z-score 富集矩阵热图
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
- heatmap
keywords:
- roe-heatmap
- tissue-enrichment
- centered-colorbar
- z-score
- complexheatmap
favorite: false
---
# 顶居中色条 Ro/e 与有符号 Z-score 富集矩阵热图

![[templates/roe-centered-colorbar-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]] · [[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于细胞亚群跨组织/分组的 `Ro/e` 富集偏好矩阵（`mode='roe'`，以 `Ro/e=1.0` 为中性锚点、内嵌 `+`/`++++` 符号、顶部精确 0.000pt 相对热图主体居中水平色条）或有符号 `Z-score` 富集热图（`mode='zscore'`，以 `0` 为中性锚点），对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 3D / Fig. 1G / SFig. 4A 铁律 7 标杆画风。

## 不适用

不适用于需要左右行列层次聚类树的多组学表达谱热图（请使用聚类热图模板）或 Cox 生存风险比矩阵（请使用 `roe-cox-heatmap`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/cell-proportion-composition]]，以铁律 7 `craft_tier: gold` 竞选升级 `(cell-proportion-composition, heatmap)` 槽位默认模板（取代硬绑 Cox 的 `roe-cox-heatmap`）；显式双模式绑定 [[interfaces/cell-proportion-stats]]（`mode='roe'`）与 [[interfaces/pathway-score-table]]（`mode='zscore'`）；真实小样本取自 PMC13788201 `fig03_myeloid_roe.tsv` 与 `sfig04_rctd_cluster_zscore.tsv`。

## 数据要求

### roe_stats（cell-proportion-stats.csv）（可选表）：mode='roe' 默认输入：样本/组织×细胞亚群 Ro/e 偏好统计表（严格校验 roe_value >= 0） [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sample_id | str | 必需 | 样本编号；用于样本级独立统计与检验 |
| group | str | 必需 | 实验分组或组织来源（如 Control、Model） |
| cell_type | str | 必需 | 细胞类型或亚群名称 |
| count | int | 必需 | 该样本中该细胞类型的细胞计数 |
| proportion | float | 必需 | 该样本内该细胞类型的比例（0-1 小数，同样本之和为 1） |
| roe_value | float | 可选 | 组织或分组富集偏好比值 Ro/e（观测数/期望数） |
| p_adj | float | 可选 | 样本级组间比例差异检验校正后 P 值 |

### zscore_matrix（pathway-score-table.csv）（可选表）：mode='zscore' 可选输入：有符号 Z-score 富集矩阵长表（如 RCTD 空间簇 Z-score） [[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| entity_id | str | 必需 | 细胞条形码（单细胞）或样本 ID（Bulk） |
| group | str | 必需 | 实验分组或临床表型 |
| cell_type | str | 可选 | 细胞类型或亚群名称（Bulk 场景可填 Bulk） |
| pathway | str | 必需 | 通路、GO/KEGG 条目或主题基因集名称（如 Lactylation） |
| score_aucell | float | 可选 | AUCell 算法计算的活动度得分 |
| score_ucell | float | 可选 | UCell 秩次打分结果 |
| score_ssgsea | float | 可选 | ssGSEA 富集得分 |
| padj | float | 可选 | 富集检验或组间打分差异校正后 P 值 |

### 可覆盖的 style

- `title`：`""`
- `mode`：`"roe"`
- `highlight_rows`：`[]`
- `width_in`：`4.0`
- `height_in`：`5.2`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
