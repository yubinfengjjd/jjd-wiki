---
type: template
id: kegg-ora-multicluster-dotmatrix
title: 多亚群 KEGG-ORA 通路气泡矩阵图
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
- bubble
keywords:
- kegg-ora
- comparecluster
- dotmatrix
- clusterprofiler
- count-padj
favorite: false
---
# 多亚群 KEGG-ORA 通路气泡矩阵图

![[templates/kegg-ora-multicluster-dotmatrix/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-enrichment|基因集富集分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/bubble]]
- 输入接口：[[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/gene-set-enrichment|基因集富集分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `clusterProfiler::compareCluster` 或逐亚群 `enrichKEGG` ORA 富集结果跨亚群横向对照，以点径编码 `Count`、色标编码 `−log10(p.adjust)` 并按优势亚群阶梯排布通路、自动折行 60+ 字符长通路名（填补 `(gene-set-enrichment, bubble)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 SFig. 2D）。

## 不适用

不适用于每个亚群独立分面条图（请使用 `kegg-ora-faceted-burgundy-bars`）或双向多算法 RRA 打分气泡图（请使用 `irgsea-bidirectional-rra-bubble`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/gene-set-enrichment]]，填补空白槽位 `(gene-set-enrichment, bubble)` 设为首任 `default (gold)`；绑定新建标准接口 [[interfaces/ora-enrichment-table]]。

## 数据要求

### ora_table（ora-enrichment-table.csv）：多亚群 KEGG/GO ORA 富集矩阵表 [[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cluster | str | 必需 | 细胞亚群、模块或基因集合名称 |
| pathway_id | str | 必需 | 通路数据库唯一编号（如 hsa04512、GO:0001525） |
| description | str | 必需 | 富集通路完整可读名称 |
| count | int | 必需 | 命中该通路的显著前景基因个数（正整数） |
| p_value | float | 必需 | 超几何/Fisher 过表征检验原始 P 值 |
| p_adjust | float | 必需 | 多重检验校正后 P 值（BH/FDR，范围由 adjust_scope 明示） |
| gene_ratio | str | 可选 | 前景命中比例（如 12/85 或浮点比值），可选 |
| bg_ratio | str | 可选 | 背景基因集比例（如 110/8000），可选 |
| universe_definition | str | 可选 | 背景基因集（Universe）定义声明（如 expressed_genes_n18420 或 org.Hs.eg.db_KEGG_all），可选 |
| adjust_scope | str | 可选 | 多重检验校正作用域声明（如 per_cluster_BH 或 global_BH），可选 |

### 可覆盖的 style

- `wrap_width`：`40`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
