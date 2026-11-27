---
type: template
id: cancersea-multitrack-oncoplot
title: 多轨对齐 TCGA 突变瀑布图+CancerSEA ssGSEA 热图+临床色带
status: ready
layouts: []
sources:
- methods/genomic-epigenomic-landscape
panels: []
language: r
primary_method: genomic-epigenomic-landscape
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- multi-omics
- transcriptomics
chart_types:
- oncoprint
- heatmap
keywords:
- oncoplot
- TCGA
- CancerSEA
- ssGSEA
- clinical-tracks
- multi-track
favorite: false
---
# 多轨对齐 TCGA 突变瀑布图+CancerSEA ssGSEA 热图+临床色带

![[templates/cancersea-multitrack-oncoplot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/genomic-epigenomic-landscape|基因组突变、CNV 与表观遗传图谱]]
- 语言：r
- 标签：multi-omics、transcriptomics
- 图型：[[chart-types/oncoprint]] · [[chart-types/heatmap]]
- 输入接口：[[interfaces/render-group-heatmap|分组热图长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

以目标微环境/免疫浸润得分对全体队列患者升序排列，垂直像素级锁定 6 大轨道：① Top 10 突变基因瀑布图（含名义 Fisher 精确检验星号与突变率）；② 14 条 CancerSEA 通路全实测范围无截断 ssGSEA Z-score 热图（含 BH-FDR 星号）；③ 年龄、突变数与排序得分 3 条连续轨道；④ 8 条临床与生存注释色带及底部 23 类完整色块图例。对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Supplementary Fig. 6 风格。

## 不适用

DepMap CRISPR 双标度横向热图请使用同槽位默认模板 `depmap-dual-scale-heatmap`；单纯体细胞突变瀑布图请使用 `fy-oncoprintv2`。

## 知识关联检查

2026-11-27：归属主方法 [[methods/genomic-epigenomic-landscape]]，作为 `(genomic-epigenomic-landscape, heatmap)` 槽位（默认模板 `depmap-dual-scale-heatmap`）的 `npj Precision Oncology (2026)` 画风变体（`style_tier: variant`，继承 `tags[0]: multi-omics`，副图型 `oncoprint`）；真实示例数据取自 PMC13788201 `sfig06_tcga_oncoplot_cancersea.tsv`（215.5 KB）与 `sfig06_pathway_fdr.tsv`（1.5 KB），全部 505 例 TCGA-THCA 患者零裁剪。

## 数据要求

### oncoplot_cancersea（tcga_oncoplot_cancersea.csv）：患者级突变类型（mut_*）、14 条 CancerSEA ssGSEA 得分（csea_*）、连续变量与临床分期注释宽表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| patient_id | str | 患者唯一编号 |
| SPP1_TAM_score | float | 排序与分组用目标浸润评分 |
| SPP1_TAM_group_median | str | 中位数高低分组（Low/High） |

### pathway_fdr（pathway_fdr.csv）：14 条 CancerSEA 通路组间比较 BH-FDR 与显著性星号表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| pathway | str | CancerSEA 通路名（对应 csea_<pathway> 列） |
| asterisk | str | BH-FDR 显著性星号 |

### 可覆盖的 style

- `title`：`"TCGA-THCA Genetic Alterations & CancerSEA Pathway Activation (n = 505, ordered by SPP1+ TAM)"`
- `width_in`：`13.2`
- `height_in`：`8.0`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
