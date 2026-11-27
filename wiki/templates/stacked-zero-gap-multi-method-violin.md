---
type: template
id: stacked-zero-gap-multi-method-violin
title: 零间距多算法纵向堆叠纯色小提琴图（VlnPlot堆叠风格）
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
- violin
keywords:
- stacked-violin
- zero-gap
- multi-method
- sensitivity
- gene-set-scoring
favorite: false
---
# 零间距多算法纵向堆叠纯色小提琴图（VlnPlot堆叠风格）

![[templates/stacked-zero-gap-multi-method-violin/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/violin]]
- 输入接口：[[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/gene-set-enrichment|基因集富集分析]]（ready） · [[methods/gene-set-scoring|基因集与通路签名打分]]（ready） · [[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]]（ready） · [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于跨 3–7 种不同量纲基因集打分算法（如 `AUCell`/`UCell`/`singscore`/`ssGSEA`/`AddModuleScore`）的多亚群稳健性一致性验证，采用 `panel.spacing=0pt` 零垂直间距堆叠纯黑框小提琴、独立 `free_y` 内部防碰撞刻度与右侧横向粗体算法标签，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) SFig. 5A 铁律 7 标杆画风。

## 不适用

不适用于单算法单指标亚群分布比较（请使用 `borderless-violin-pointrange`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/gene-set-scoring]]，作为 `(gene-set-scoring, violin)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/pathway-score-table]]；真实小样本取自 PMC13788201 `sfig05_metastasis_5methods.tsv`。

## 数据要求

### multi_method_scores（pathway-score-table.csv）：多打分算法（pathway）× 多细胞亚群（cell_type）不同量纲活性得分长表 [[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| entity_id | str | 必需 | 细胞条形码（单细胞）或样本 ID（Bulk） |
| group | str | 必需 | 实验分组或临床表型 |
| cell_type | str | 可选 | 细胞类型或亚群名称（Bulk 场景可填 Bulk） |
| pathway | str | 必需 | 通路、GO/KEGG 条目或主题基因集名称（如 Lactylation） |
| score_aucell | float | 可选 | AUCell 算法计算的活动度得分 |
| score_ucell | float | 可选 | UCell 秩次打分结果 |
| score_ssgsea | float | 可选 | ssGSEA 富集得分 |
| padj | float | 可选 | 富集检验或组间打分差异校正后 P 值 |

### 可覆盖的 style

- `title`：`""`
- `width_in`：`7.6`
- `height_in`：`5.6`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
