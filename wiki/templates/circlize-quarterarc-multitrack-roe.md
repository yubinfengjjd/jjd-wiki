---
type: template
id: circlize-quarterarc-multitrack-roe
title: 共尺多轨90度circlize富集环图
status: ready
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: default
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- circos
keywords:
- circlize
- quarter-arc
- roe
- multitrack
- radial
- 铁律12
favorite: false
---
# 共尺多轨90度circlize富集环图

![[templates/circlize-quarterarc-multitrack-roe/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/circos]]
- 输入接口：[[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]（ready） · [[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于跨疾病/组织条件对比 1 至 6 个关键细胞亚群的 `R(o/e)`（或标准化活性）共尺径向环图，基于原生 `circlize` 绘制 90° 扇弧（可参数化至 180° 马蹄形）、全轨道统一 `ylim` 标尺与真实 `circlize::circos.yaxis` 径向刻度，支持单轨、多轨与缺组补零稳健渲染。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 7K / Fig. 2M 标杆工艺。

## 不适用

不适用于细胞亚群超过 8 轨或条件超过 12 组的超密矩阵（请改用 `roe-centered-colorbar-heatmap`）；亦不用于绘制配受体弦图连线（请使用 `cellchat-circos-multi`）。

## 知识关联检查

2026-12-04：归属主方法 [[methods/cell-proportion-composition]]，作为 `(cell-proportion-composition, circos)` 新槽位 `default (gold)` 模板；经 `rwiki check-dup` 确认与矩阵热图/配受体弦图零重复；绑定标准接口 [[interfaces/cell-proportion-stats]]；已通过单轨、6 轨、缺组与长标签边界压测。

## 数据要求

### proportion_stats（cell-proportion-stats.csv）：跨分组细胞亚群比例与 Ro/e 偏好统计表（按 group × cell_type 聚合绘制共尺单轨/多轨环图） [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]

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

- `title`：`""`
- `value_col`：`"roe_value"`
- `arc_span_deg`：`90`
- `shared_ylim_max`：`null`
- `track_modes`：`["line", "bar", "line"]`
- `group_palette`：`["#F0B9B3", "#6F8EC0", "#B6CE82", "#5D9E6C", "#D97C42", "#8858A8", "#9EC1DE", "#C6A8D8"]`
- `track_line_palette`：`["#C8A94E", "#5D9E6C", "#6B98C4", "#AD3B46", "#8858A8", "#D97C42"]`
- `scale_caption`：`"Common R(o/e) radial scale"`
- `font_family`：`"sans"`
- `width_in`：`4.6`
- `height_in`：`3.8`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
