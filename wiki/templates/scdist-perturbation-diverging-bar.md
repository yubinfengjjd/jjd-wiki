---
type: template
id: scdist-perturbation-diverging-bar
title: 双向条件扰动基因贡献水平条形图（scDist风格）
status: ready
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- bar
keywords:
- scdist
- diverging-bar
- perturbation
- gene-contribution
- bidirectional
favorite: false
---
# 双向条件扰动基因贡献水平条形图（scDist风格）

![[templates/scdist-perturbation-diverging-bar/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/bar]]
- 输入接口：[[interfaces/deg-result-table|差异表达标准结果表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/differential-expression|差异表达分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于展示两组条件对比中正负双向驱动基因的贡献值或差异倍数（如 `scDist` 基因条件差异分数或 Top 上下调基因），配零基线、双向闭合方向箭头、纯黑外框与右下内嵌图例盒，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 1H 铁律 7 标杆画风。

## 不适用

不适用于多组（>=3 组）均值柱状对比或需要展示全基因集 P 值分布的火山图（请使用火山图模板）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/differential-expression]]，作为 `(differential-expression, bar)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/deg-result-table]]；真实小样本取自 PMC13788201 `fig01_scdist_myeloid_genes.tsv`。

## 数据要求

### deg_table（deg-result-table.csv）：条件对比基因贡献/差异倍数标准表（使用 log2FC、group_case、group_ctrl） [[interfaces/deg-result-table|差异表达标准结果表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| gene | str | 必需 | 基因符号或特征名 |
| group_case | str | 必需 | 处理组或比较组名称（分子侧） |
| group_ctrl | str | 必需 | 对照组或参照组名称（分母侧） |
| cell_type | str | 可选 | 单细胞亚群名称（Bulk 转录组场景填 Bulk 或 All） |
| log2FC | float | 必需 | log2 倍数变化（group_case 相对 group_ctrl） |
| pct_1 | float | 可选 | group_case 中阳性表达细胞比例（0-1） |
| pct_2 | float | 可选 | group_ctrl 中阳性表达细胞比例（0-1） |
| p_val | float | 必需 | 原始检验 P 值 |
| padj | float | 必需 | 多重检验校正后 P 值（FDR/BH） |

### 可覆盖的 style

- `title`：`""`
- `width_in`：`4.4`
- `height_in`：`5.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
