---
type: template
id: nmf-niche-dotbar-combo
title: 空间 NMF 微生态因子点阵与通路富集联动图
status: draft
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: python
primary_method: spatial-transcriptomics-microenvironment
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- dotplot
keywords:
- NMF
- spatial-niche
- dotplot
- enrichment
- Visium
- PDAC
favorite: false
---
# 空间 NMF 微生态因子点阵与通路富集联动图

![[templates/nmf-niche-dotbar-combo/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/dotplot]]
- 输入接口：未声明 · 未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

左侧以点大小+行 Z-score 色阶展示空间非负矩阵分解（`RcppML::nmf`）识别的细胞类型×空间生态因子载荷矩阵，右侧联动呈现核心微生态的通路富集水平条图。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 3I / Fig. 3J 风格。

## 不适用

纯单细胞基因表达均值气泡图请使用 [[templates/marker-bubble-dotplot]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，占用新建槽位 `(spatial-transcriptomics-microenvironment, dotplot)` 设为 `style_tier: default`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
