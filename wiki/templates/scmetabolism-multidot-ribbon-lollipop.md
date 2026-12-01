---
type: template
id: scmetabolism-multidot-ribbon-lollipop
title: 多亚群代谢通路活性横向灰带多点棒棒糖图
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- lollipop
keywords:
- scmetabolism
- aucell
- limma
- score-diff
- ribbon-lollipop
favorite: false
---
# 多亚群代谢通路活性横向灰带多点棒棒糖图

![[templates/scmetabolism-multidot-ribbon-lollipop/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/lollipop]]
- 输入接口：[[interfaces/pathway-diff-table|多亚群通路活性差异统计表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/differential-expression|差异表达分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `scMetabolism (AUCell)` + `limma` 多亚群代谢通路活性差异可视化：横轴严格绘制自然对数 `−ln(P.Value)`，由 BH 校正 `p_adjust < 0.05` 筛选显著气泡，点径明确映射 `limma` 通路打分差 `score_diff`（绝不混称单基因表达 `logFC`），自动折行长通路名防纵轴撞车（填补 `(gene-set-scoring, lollipop)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 Fig. 4K / 5K / SFig. 2E）。

## 不适用

不适用于离散 DEG 列表的超几何 KEGG ORA 富集分析（请使用 `kegg-ora-faceted-burgundy-bars` 或 `kegg-ora-multicluster-dotmatrix`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/gene-set-scoring]]，填补空白槽位 `(gene-set-scoring, lollipop)` 设为首任 `default (gold)`；绑定新建标准接口 [[interfaces/pathway-diff-table]]。

## 数据要求

### pathway_diff（pathway-diff-table.csv）：scMetabolism+limma 多亚群通路差异统计表 [[interfaces/pathway-diff-table|多亚群通路活性差异统计表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cluster | str | 必需 | 比较的目标细胞亚群或分组名称 |
| pathway | str | 必需 | 代谢或信号通路名称（如 KEGG 代谢通路） |
| contrast | str | 必需 | 显式统计对照关系（如 one_vs_rest 或 Tumor_vs_Normal） |
| score_diff | float | 必需 | 上游线性模型（如 limma）估计的通路打分差值（非通用基因表达 logFC） |
| p_value | float | 必需 | 通路活性差异原始双侧检验 P 值（用于计算 -ln(P.Value) 或排序） |
| p_adjust | float | 必需 | 多重检验校正后 P 值（BH/FDR，用于显著通路与气泡筛选） |
| effect_unit | str | 可选 | 效应量物理单位声明（如 AUCell_score_diff、VISION_score_diff 或 ssGSEA_score_diff），可选 |

### 可覆盖的 style

- `padj_cutoff`：`0.05`
- `wrap_width`：`34`
- `width_in`：`5.6`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
