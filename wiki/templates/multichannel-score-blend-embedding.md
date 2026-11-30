---
type: template
id: multichannel-score-blend-embedding
title: 多通道极性得分混溶降维散点与紧凑纵色条图
status: draft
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
- gene-set
- embedding
chart_types:
- scatter
keywords:
- multichannel
- bivariate-overlay
- diffusionmap
- module-score
- compact-colorbar
favorite: false
---
# 多通道极性得分混溶降维散点与紧凑纵色条图

![[templates/multichannel-score-blend-embedding/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、gene-set、embedding
- 图型：[[chart-types/scatter]]
- 输入接口：[[interfaces/render-umap-feature-long|UMAP 坐标与特征长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于在 DiffusionMap / UMAP 上同时叠加 2–4 个互补功能极性得分（如 Stalk-like vs Tip-like、mCAF/iCAF/ifnCAF/lpCAF），右侧自动排布符合铁律 8B 的紧凑纤细纵色条（总高严格受限于可见点云高度 `<= 0.85×`；填补 `(gene-set-scoring, scatter)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2I / 4H / 5H）。

## 不适用

不适用于分面独立单基因表达网格（请使用 `scrna-feature-umap-grid` 或 `feature-umap-contrast-grid`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/gene-set-scoring]]，填补空白槽位 `(gene-set-scoring, scatter)` 设为首任 `default (gold)`；绑定标准接口 [[interfaces/render-umap-feature-long]]。

## 数据要求

- `feature_scores`（`render-umap-feature-long.csv`）：[[interfaces/render-umap-feature-long|UMAP 坐标与特征长表]]（含 2–4 个 `feature` 通道）

## 使用记录

<!-- user:start -->
<!-- user:end -->
