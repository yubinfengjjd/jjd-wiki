---
type: template
id: split-half-violin-raincloud-box
title: 半小提琴嵌白箱线雨云对比图
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: variant
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- violin
keywords:
- gghalves
- half-violin
- raincloud
- boxplot
- coord-cartesian
- 铁律7
favorite: false
---
# 半小提琴嵌白箱线雨云对比图

![[templates/split-half-violin-raincloud-box/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/violin]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]] · [[interfaces/slice-group-stats|切片与分面预计算统计注记表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于多亚群（`K >= 2`）按中位数排序的通路/打分雨云分布对比，以及双组窄竖箱线+半小提琴对比。基于原生 `gghalves::geom_half_violin` + 偏置窄白箱线 + 可选参考中位红虚线，严格采用 `coord_cartesian` 保证 100% 未过滤观测参与分位计算，统计注记通过可选 `slice-group-stats.csv` 独立传入（零内联统计检验）。**统计注记唯一键约束**：传入非空注记表时强制按 `(slice_id/facet, feature, group_a/group_b)` 唯一收敛至 1 行（可由 `style.stat_slice_id`、`style.stat_feature`、`style.stat_group_a`、`style.stat_group_b` 显式消歧）；存在重复键、多条歧义匹配或无匹配行一律 `stop()` 报错拦截，杜绝静默取首行与输入行序敏感。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 2H / 5B / 6E / SFig. 8B / 12K 等 17 个面板标杆工艺。

## 不适用

不适用于左右无缝拼合双条件 `mean±SD` 点须小提琴（请使用 `split-half-violin-pointrange`）或零间距纵向堆叠多算法小提琴（请使用 `stacked-zero-gap-multi-method-violin`）。

## 知识关联检查

2026-12-04：归属主方法 [[methods/gene-set-scoring]]，作为 `(gene-set-scoring, violin)` 槽位 `variant (gold)`（与 `borderless-violin-pointrange` 和仅限 2 组的 `split-half-violin-pointrange` 互补）；绑定 [[interfaces/render-grouped-values]] 与可选 [[interfaces/slice-group-stats]]；已通过单组、双组窄竖、12 组、零方差与长标签压测。

## 数据要求

### grouped_values（render-grouped-values.csv）：分组连续打分原始观测表（celltype, group, value；通过 coord_cartesian 保留 100% 未过滤观测） [[interfaces/render-grouped-values|分组细胞级数值表]]

| 列 | 类型 | 含义 |
|---|---|---|
| celltype | str | 细胞类型或类别；x 轴 |
| group | str | 比较组；用于小提琴/箱线/散点分组 |
| value | float | 细胞级或样本级数值；采样单位由课题说明 |

### stat_notes（slice-group-stats.csv）（可选表）：可选上游预计算统计注记表（按分面/全局键绑定展示文本，零内联统计检验） [[interfaces/slice-group-stats|切片与分面预计算统计注记表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| slice_id | str | 必需 | 切片或分面唯一标识（与空间表 slice_id 或分组表 celltype 一一对应） |
| feature | str | 必需 | 所检验的基因、通路或指标名称 |
| group_a | str | 必需 | 比较组 A 名称 |
| group_b | str | 必需 | 比较组 B 名称（单组全局检验可填 All） |
| p_value | float | 必需 | 上游预计算原始或校正检验 P 值（绘图模板严禁重算） |
| stat_label | str | 可选 | 可选预格式化展示文本（如 "P < 2.2e-16" 或 "Global KW P = 1.2e-05"） |
| n_a | int | 可选 | 可选比较组 A 样本/Spot 数 |
| n_b | int | 可选 | 可选比较组 B 样本/Spot 数 |

### 可覆盖的 style

- `title`：`""`
- `mode`：`"multi_raincloud"`
- `sort_by_median`：`true`
- `show_ref_median`：`true`
- `ref_line_col`：`"#B83227"`
- `palette`：`["#E69A9A", "#F4C2A1", "#F4CA64", "#B6CE82", "#94BBE0", "#C8A8D8", "#8CC9BE", "#D97C42"]`
- `ylab`：`"Signature score"`
- `font_family`：`"sans"`
- `width_in`：`6.0`
- `height_in`：`4.0`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
