---
type: template
id: ggtern-gradient-spatial-ternary
title: 三色渐变背景空间比例三元图
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: r
primary_method: spatial-transcriptomics-microenvironment
style_tier: default
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- ternary
keywords:
- ternary
- ggtern
- spatial
- visium
- barycentric-gradient
- 铁律11
favorite: false
---
# 三色渐变背景空间比例三元图

![[templates/ggtern-gradient-spatial-ternary/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/ternary]]
- 输入接口：[[interfaces/spatial-ternary-table|空间转录组三元组成表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于展示空间转录组多切片 Spot 在三个非负生态位/细胞/通路极点上的相对占比分布，基于原生 `ggtern::ggtern()` 构建可配置三色重心渐变底纹（第 11 维表面背景层）、白色网格置顶与多切片共享底图例，前置强断言 `(slice_id, spot_id)` 唯一且三轴总和严格大于 0。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 4B 标杆工艺，所有配色与字体均可经 `style.json` 解耦覆写。

## 不适用

不适用于含负值或非三元组成（超过 3 个轴）的连续得分展示；也不直接消费未透视的 `(x, y, feature, value)` 空间长表（须上游先导出唯一 Spot 键的三元宽表 `spatial-ternary-table.csv`）。

## 知识关联检查

2026-12-04：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，作为 `(spatial-transcriptomics-microenvironment, ternary)` 新槽位 `default (gold)` 模板；经 `rwiki check-dup` 确认全库零三元图冲突；绑定专用接口 [[interfaces/spatial-ternary-table]]；示例数据取自 `2026-wang-arthritis-cnbp` 冻结空间数据并已通过单切片/多切片、长标签、重复键与零总量边界压测。

## 数据要求

### ternary_table（spatial-ternary-table.csv）：空间切片 Spot 级三元非负组成与分组表（(slice_id, spot_id) 联合键唯一且三轴和 > 0） [[interfaces/spatial-ternary-table|空间转录组三元组成表]]

| 列 | 类型 | 含义 |
|---|---|---|
| slice_id | str | 空间转录组组织切片唯一标识 |
| spot_id | str | 切片内 Spot 条形码标识；(slice_id, spot_id) 联合键必须唯一 |
| axis_a | float | 三元第一顶点非负数值（如通路/细胞类型 A 权重或得分，>=0） |
| axis_b | float | 三元第二顶点非负数值（如通路/细胞类型 B 权重或得分，>=0） |
| axis_c | float | 三元第三顶点非负数值（如通路/细胞类型 C 权重或得分，>=0） |
| group | str | Spot 级离散分组标签（用于散点着色与图例） |

### 可覆盖的 style

- `title`：`""`
- `axis_labels`：`["Axis A", "Axis B", "Axis C"]`
- `vertex_colors`：`["#E8A885", "#BCD9A6", "#BCD9A6"]`
- `center_color`：`"#FFFFFC"`
- `palette`：`["#EDAC8B", "#A6D49F", "#9BC7E6", "#C8A8D8", "#F4CA64", "#D97C42"]`
- `bg_grid_n`：`24`
- `point_size`：`1.3`
- `point_alpha`：`0.85`
- `font_family`：`"sans"`
- `ncol`：`2`
- `width_in`：`8.4`
- `height_in`：`4.2`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
