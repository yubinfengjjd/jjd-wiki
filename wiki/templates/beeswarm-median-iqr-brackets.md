---
type: template
id: beeswarm-median-iqr-brackets
title: 蜂群散点+中位IQR与P括号
status: ready
layouts: []
sources:
- methods/immune-infiltration-tme
panels: []
language: r
primary_method: immune-infiltration-tme
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- transcriptomics
- single-cell
chart_types:
- beeswarm
keywords:
- beeswarm
- quasirandom
- median
- IQR
- Wilcoxon
- immune-infiltration
- 铁律7
favorite: false
---
# 蜂群散点+中位IQR与P括号

![[templates/beeswarm-median-iqr-brackets/preview.png]]

<!-- facts:start -->
- 来源：[[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]]
- 语言：r
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/beeswarm]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 Bulk 或单细胞队列按临床/组织分组（如 GTEx / ANT / pN0 / pN1）比较细胞浸润丰度或特征得分，采用 ggbeeswarm 蜂群散点叠加纯黑粗中位线、IQR 四分位须线及顶部自动堆叠 Wilcoxon 精确 P 值括号，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 5A/B/D/E 铁律 7 黄金标杆画风。

## 不适用

不适用于超大样本量（>10,000 点）或需同时跨多通路对比的多特征箱线矩阵（请使用 `outlier-free-classic-grouped-boxplot`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/immune-infiltration-tme]]，填补空白槽位 `(immune-infiltration-tme, beeswarm)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/render-grouped-values]]；真实小样本取自 PMC13788201 `fig05_tcga_gtex_abundance.tsv`。

## 数据要求

### grouped_values（render-grouped-values.csv）：分组样本签名丰度或免疫浸润得分长表（celltype, group, value） [[interfaces/render-grouped-values|分组细胞级数值表]]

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
- `ylab`：`"SPP1+ TAM Abundance"`
- `feature`：`""`
- `palette`：`["#7093B6", "#48698A", "#A8CF87", "#D67A6E", "#8C6BB1", "#E69F00", "#56B4E9", "#009E73"]`
- `show_n`：`true`
- `max_brackets`：`3`
- `font_size`：`11.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
