---
type: template
id: nmf-metaprogram-sensitivity
title: GeneNMF 共识元程序数量（nMP）多指标敏感性趋势图
status: ready
layouts: []
sources:
- methods/molecular-subtyping-clustering
panels: []
language: r
primary_method: molecular-subtyping-clustering
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- trend
- bar
keywords:
- GeneNMF
- metaprogram
- sensitivity-analysis
- silhouette
- consensus-clustering
favorite: false
---
# GeneNMF 共识元程序数量（nMP）多指标敏感性趋势图

![[templates/nmf-metaprogram-sensitivity/preview.png]]

<!-- facts:start -->
- 来源：[[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/trend]] · [[chart-types/bar]]
- 输入接口：[[interfaces/nmf-k-sensitivity-metrics|GeneNMF 元程序数量（nMP）多指标敏感性评估表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

以 2×3 网格箱线+散点+中位数趋势折线组合展示单细胞 NMF 共识元程序数量（`nMP = 4–12`）敏感性分析结果，同步评估样本覆盖率（Sample coverage）、平均轮廓系数（Silhouette width）、元程序内余弦相似度（Within-metaprogram similarity）、共识基因数与构成子程序数，支撑稳健的 `K` 值选择。对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Supplementary Fig. 2 风格。

## 不适用

单次 NMF 因子载荷与通路富集联动请使用 `nmf-niche-dotbar-combo`。

## 知识关联检查

2026-11-27：归属主方法 [[methods/molecular-subtyping-clustering]]，占用空白新槽位 `(molecular-subtyping-clustering, trend)`，设为 `style_tier: default`；真实示例数据取自 PMC13788201 `sfig02_nmp_sensitivity.tsv`（4.0 KB，全量 72 行零裁剪）。

## 数据要求

### sensitivity（nmp_sensitivity.csv）：GeneNMF 不同共识元程序数量（nMP）下的 5 项稳定性敏感性指标长表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| nMP | int | 预设共识元程序数 K |
| sample_coverage | float | 样本覆盖率 |
| silhouette | float | 平均轮廓系数 |
| within_similarity | float | 元程序内余弦相似度均值 |
| n_consensus_genes | int | 共识基因数 |
| n_constituent_programs | int | 构成子程序数 |

### 可覆盖的 style

- `title`：`"Sensitivity Analysis of Consensus Metaprograms (nMP = 4-12)"`
- `width_in`：`12.0`
- `height_in`：`7.2`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
