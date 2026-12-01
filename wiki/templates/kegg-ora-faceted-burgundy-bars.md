---
type: template
id: kegg-ora-faceted-burgundy-bars
title: 多亚群分面酒红水平 KEGG-ORA 富集条图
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
- bar
keywords:
- kegg-ora
- clusterprofiler
- faceted-barplot
- burgundy
- gene-count
favorite: false
---
# 多亚群分面酒红水平 KEGG-ORA 富集条图

![[templates/kegg-ora-faceted-burgundy-bars/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-enrichment|基因集富集分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/bar]]
- 输入接口：[[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/gene-set-enrichment|基因集富集分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `clusterProfiler::enrichKEGG` / `enrichGO` 多亚群过表征富集（ORA）结果展示，按亚群自适应分面排布深酒红水平 `−log10(p.adjust)` 条图并在条右端标注精确命中基因数 `Count`（内置右侧 24% 留白防数字截断与长通路智能截断；填补 `(gene-set-enrichment, bar)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 SFig. 4D / 5C）。

## 不适用

不适用于排序全基因列表的 GSEA 奔跑曲线（请使用 `gseavis-multigrid-running-es`）或跨亚群共现矩阵气泡图（请使用 `kegg-ora-multicluster-dotmatrix`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/gene-set-enrichment]]，填补空白槽位 `(gene-set-enrichment, bar)` 设为首任 `default (gold)`；绑定新建标准接口 [[interfaces/ora-enrichment-table]]。

## 数据要求

- `ora_table`（`ora-enrichment-table.csv`）：[[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]]（`cluster, pathway_id, description, count, p_value, p_adjust`）

## 使用记录

<!-- user:start -->
<!-- user:end -->
