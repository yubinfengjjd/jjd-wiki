---
type: template
id: outlier-free-classic-grouped-boxplot
title: 无外框去离群点经典轴多特征分组箱线图（纯画布）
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
- boxplot
keywords:
- grouped-boxplot
- outlier-free
- classic-axes
- immune-functions
- pure-canvas
favorite: false
---
# 无外框去离群点经典轴多特征分组箱线图（纯画布）

![[templates/outlier-free-classic-grouped-boxplot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/boxplot]]
- 输入接口：[[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/gene-set-enrichment|基因集富集分析]]（ready） · [[methods/gene-set-scoring|基因集与通路签名打分]]（ready） · [[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]]（ready） · [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 6–15+ 个功能通路或免疫特征跨 3–5 个细胞亚群的多特征并列分组箱线图，采用开放 `theme_classic` 轴线、淡灰横向网格与细竖分隔线，显式隐藏离群点（`outlier.shape=NA`）并基于 Tukey 须线范围自动定标纵轴防止极端离群值压缩箱体，严格铁律 7 纯画布（不含伪重复星号），对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 3N 铁律 7 标杆画风。

## 不适用

不适用于需要逐点展示每个样本的小样本队列箱线/蜜蜂群图（请使用 `beeswarm-median-iqr-brackets`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/gene-set-scoring]]，填补空白槽位 `(gene-set-scoring, boxplot)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/pathway-score-table]]；真实小样本取自 PMC13788201 `fig03_immune_functions.tsv`。

## 数据要求

### pathway_scores（pathway-score-table.csv）：多特征/功能通路（pathway）× 多亚群（cell_type/group）得分长表 [[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]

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
- `width_in`：`7.8`
- `height_in`：`4.8`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
