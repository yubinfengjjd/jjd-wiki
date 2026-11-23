---
type: template
id: multicluster-deg-manhattan
title: 多亚群差异基因曼哈顿散点图（jjVolcano风格）
status: ready
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- scatter
keywords:
- jjVolcano
- manhattan
- DEG
- FindAllMarkers
- multi-cluster
favorite: false
---
# 多亚群差异基因曼哈顿散点图（jjVolcano风格）

![[templates/multicluster-deg-manhattan/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/scatter]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

按细胞亚群横向排列差异表达基因 `avg_log2FC` 散点，高亮各亚群 Top N 代表基因并以 `ggrepel` 防重叠标注，底部以彩色区块带标识亚群。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 1J / Fig. S2C 风格。

## 不适用

仅比较两个分组的经典单火山图请改用 [[templates/bulk-de-volcano]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/differential-expression]]，占用新建槽位 `(differential-expression, scatter)` 设为 `style_tier: default`，示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### deg_table（multicluster_deg.csv）：多细胞亚群差异表达基因表（cluster, gene, avg_log2FC, p_val_adj） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
