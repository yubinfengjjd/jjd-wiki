---
type: template
id: gseavis-multigrid-running-es
title: 多通路运行富集曲线网格图（GseaVis条码红蓝带）
status: ready
layouts: []
sources:
- methods/gene-set-enrichment
panels: []
language: r
primary_method: gene-set-enrichment
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- gsea-curve
keywords:
- gsea
- gseavis
- running-es
- multi-panel
- hallmark
favorite: false
---
# 多通路运行富集曲线网格图（GseaVis条码红蓝带）

![[templates/gseavis-multigrid-running-es/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-enrichment|基因集富集分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/gsea-curve]]
- 输入接口：[[interfaces/deg-result-table|差异表达标准结果表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/differential-expression|差异表达分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于展示 2–6+ 条关键 Hallmark/KEGG/自定义基因集的 GSEA 运行富集曲线网格，基于原生 `GseaVis::gseaNb(subPlot=2)` 呈现深红（正 NES）/深蓝（负 NES）运行 ES 曲线、零基线、融合条码与红蓝排序带，并自动按 NES 正负方向在空白象限排布 `NES / P / Adj.P` 避免曲线遮挡，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 3O 铁律 7 标杆画风。

## 不适用

不适用于多通路无排序基因列表的过表征 ORA 柱状/棒棒糖图（请使用富集柱状或气泡图模板）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/gene-set-enrichment]]，以铁律 7 `craft_tier: gold` 竞选升级 `(gene-set-enrichment, gsea-curve)` 槽位默认模板（取代手绘双轨 `gsea-running-enrichment`）；绑定标准接口 [[interfaces/deg-result-table]]；真实小样本取自 PMC13788201 `fig03_spp1_deg_rank.tsv` + `fig03_spp1_gsea_obj.rds`。

## 数据要求

### deg_ranked（deg-result-table.csv）：排序差异基因标准表（含可选分号分隔 pathway 列定义待绘基因集成员） [[interfaces/deg-result-table|差异表达标准结果表]]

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
- `width_in`：`6.4`
- `height_in`：`5.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
