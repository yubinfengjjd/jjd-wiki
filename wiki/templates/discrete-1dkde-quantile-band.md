---
type: template
id: discrete-1dkde-quantile-band
title: 离散分列1D-KDE分位带图
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- density
keywords:
- 1D-KDE
- quantile-band
- AUCell
- gene-set-scoring
- discrete-density
- 铁律7
favorite: false
---
# 离散分列1D-KDE分位带图

![[templates/discrete-1dkde-quantile-band/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/density]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于展示 3–8 个离散细胞亚群的 AUCell/UCell 基因集得分分布，严格对每个亚群独立计算纵向 1D 核密度热列（零跨类横向插值），叠加 0%/25%/50%/75%/100% 虚线分位带、绯红实线均值折线与右侧自动防碰撞引线标签，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 2O 铁律 7 标杆画风。

## 不适用

不适用于样本量极小（每组 n<10）的分布展示（请使用 `beeswarm-median-iqr-brackets`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/gene-set-scoring]]，作为 `(gene-set-scoring, density)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/render-grouped-values]]；真实小样本取自 PMC13788201 `fig02_metastasis_aucell.tsv`。

## 数据要求

### grouped_values（render-grouped-values.csv）：多亚群单细胞基因集打分长表（celltype, group, value） [[interfaces/render-grouped-values|分组细胞级数值表]]

| 列 | 类型 | 含义 |
|---|---|---|
| celltype | str | 细胞类型或类别；x 轴 |
| group | str | 比较组；用于小提琴/箱线/散点分组 |
| value | float | 细胞级或样本级数值；采样单位由课题说明 |

### 可覆盖的 style

- `width`：`5.0`
- `height`：`4.2`
- `dpi`：`300`
- `title`：`"AUCell's Distribution"`
- `ylab`：`"CancerSEA_Metastasis"`
- `feature`：`""`
- `highlight_group`：`"TM4SF1+ Malig"`
- `font_size`：`9.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
