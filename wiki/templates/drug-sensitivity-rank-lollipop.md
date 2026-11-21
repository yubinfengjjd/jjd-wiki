---
type: template
id: drug-sensitivity-rank-lollipop
title: 单细胞药物敏感性差异双向棒棒糖图（Beyondcell）
status: draft
layouts: []
sources:
- methods/drug-sensitivity-repositioning
panels: []
language: python
primary_method: drug-sensitivity-repositioning
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- lollipop
keywords:
- beyondcell
- drug-repurposing
- sensitivity
- lollipop
- PDAC
- LMIC
favorite: false
---
# 单细胞药物敏感性差异双向棒棒糖图（Beyondcell）

![[templates/drug-sensitivity-rank-lollipop/preview.png]]

<!-- facts:start -->
- 来源：[[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/lollipop]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

以双向发散棒棒糖图呈现单细胞 `beyondcell` 药物敏感性差异分析结果：右侧红色代表目标亚群（如 LMIC）相对敏感候选药物，左侧蓝色代表潜在耐药药物，圆点面积映射 `-log10(P)` 显著性。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 7F / Fig. S8D 风格。

## 不适用

通路功能富集打分棒棒糖图请使用 [[templates/metabolism-lollipop-dotplot]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/drug-sensitivity-repositioning]]，占用新建槽位 `(drug-sensitivity-repositioning, lollipop)` 设为 `style_tier: default`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
