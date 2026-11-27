---
type: template
id: grouped-spearman-lm-scatter
title: 分组Spearman回归散点图
status: ready
layouts: []
sources:
- methods/immune-infiltration-tme
panels: []
language: r
primary_method: immune-infiltration-tme
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- transcriptomics
- single-cell
chart_types:
- scatter
keywords:
- scatter
- Spearman
- linear-regression
- co-abundance
- immune-infiltration
- 铁律7
favorite: false
---
# 分组Spearman回归散点图

![[templates/grouped-spearman-lm-scatter/preview.png]]

<!-- facts:start -->
- 来源：[[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]]
- 语言：r
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/scatter]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于展示两个细胞亚群/通路特征跨临床分组的共丰度相关性，采用分组颜色+形状双编码散点、黑色线性拟合回归线与 95% CI 灰带，内置按正负相关性自动寻空角的 4 行 Spearman R/P/N 标注块与对角线白框图例，彻底实现 0 点字遮挡，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 5C/F 铁律 7 标杆画风。

## 不适用

不适用于需同时展示 20+ 特征两两相关性矩阵的场景（请使用相关热图或气泡相关矩阵模板）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/immune-infiltration-tme]]，经老板批准以铁律 7 `craft_tier: gold` 竞选升级 `(immune-infiltration-tme, scatter)` 槽位默认模板（取代 `fy-immune-gene`）；绑定标准接口 [[interfaces/render-grouped-values]]；真实小样本取自 PMC13788201 `fig05_tcga_gtex_abundance.tsv`。

## 数据要求

### grouped_values（render-grouped-values.csv）：两配对特征按样本/分组的共丰度长表（sample_id, celltype, group, value）或宽表（含 x_value 列） [[interfaces/render-grouped-values|分组细胞级数值表]]

| 列 | 类型 | 含义 |
|---|---|---|
| celltype | str | 细胞类型或类别；x 轴 |
| group | str | 比较组；用于小提琴/箱线/散点分组 |
| value | float | 细胞级或样本级数值；采样单位由课题说明 |

### 可覆盖的 style

- `width`：`4.2`
- `height`：`4.4`
- `dpi`：`300`
- `title`：`"TCGA-THCA + GTEx"`
- `xlab`：`"TM4SF1+ Malig Abundance"`
- `ylab`：`"SPP1+ TAM Abundance"`
- `x_feature`：`""`
- `y_feature`：`""`
- `palette`：`["#7093B6", "#48698A", "#A8CF87", "#D67A6E", "#8C6BB1", "#E69F00", "#56B4E9", "#009E73"]`
- `font_size`：`11.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
