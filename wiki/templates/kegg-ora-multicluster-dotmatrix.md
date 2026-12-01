---
type: template
id: kegg-ora-multicluster-dotmatrix
title: 多亚群 KEGG-ORA 通路气泡矩阵图
status: draft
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

- `ora_table`（`ora-enrichment-table.csv`）：[[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]]（`cluster, pathway_id, description, count, p_value, p_adjust`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
