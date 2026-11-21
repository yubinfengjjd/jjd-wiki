---
type: template
id: raincloud-box-combo
title: 叠层核密度-地毯须线-水平箱线组合图（Raincloud Combo）
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: python
primary_method: gene-set-scoring
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- transcriptomics
- single-cell
chart_types:
- density
keywords:
- raincloud
- density
- boxplot
- Kruskal-Wallis
- AUCell
- GSVA
favorite: false
---
# 叠层核密度-地毯须线-水平箱线组合图（Raincloud Combo）

![[templates/raincloud-box-combo/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：python
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/density]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

上半区叠层绘制多亚群连续核密度曲线与底部 rug 须线，下半区对齐水平箱线图并自动标注 `Kruskal-Wallis P` 值，兼顾分布峰形与分位数差异。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 1I / Fig. 2H / Fig. 5C / Fig. 5F / Fig. 5H 风格。

## 不适用

仅需多通路分面重叠密度图而不附底部箱线时，请使用同槽位默认模板 [[templates/faceted-overlap-density]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/gene-set-scoring]]；因 `(gene-set-scoring, density)` 槽位已由 [[templates/faceted-overlap-density]] 设为 `default`，本模板严格设为 `style_tier: variant` 且首标签对齐 `transcriptomics`。

## 数据要求

### scores（raincloud_group_scores.csv）：多组单细胞或样本基因集打分表 （模板内联表结构）

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 可选 | 细胞或样本 ID |
| group | str | 必需 | 亚群或临床分组标签 |
| score | float | 必需 | AUCell / GSVA / CytoTRACE2 连续得分 |

### 可覆盖的 style

- `title`：`"PDAC Malignant Subclusters · AUCell Score Distribution"`
- `xlabel`：`"AUCell Pathway Score"`
- `dpi`：`300`
- `width_in`：`6.2`
- `height_in`：`4.8`

## 使用记录

<!-- user:start -->
<!-- user:end -->
