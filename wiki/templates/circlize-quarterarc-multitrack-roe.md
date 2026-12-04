---
type: template
id: circlize-quarterarc-multitrack-roe
title: 共尺多轨90度circlize富集环图
status: draft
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

### proportion_stats（cell-proportion-stats.csv） [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]

必填列：`sample_id`, `group`, `cell_type`, `count`, `proportion`，可选 `roe_value`（默认绘图指标，可经 `style.value_col` 切换）。

## 使用记录

<!-- user:start -->
<!-- user:end -->
