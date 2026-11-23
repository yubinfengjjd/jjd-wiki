---
type: template
id: spectral-density-ridgeline
title: 彩虹光谱渐变密度山脊图+参考中位虚线（ggridges）
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- transcriptomics
- single-cell
chart_types:
- density
- ridge
keywords:
- ggridges
- ridgeline
- spectral
- aucell
- cross-tissue
favorite: false
---
# 彩虹光谱渐变密度山脊图+参考中位虚线（ggridges）

![[templates/spectral-density-ridgeline/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/density]] · [[chart-types/ridge]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

使用原生 `ggridges::geom_density_ridges_gradient` 按局部细胞密度或得分值施加彩虹光谱（Spectral）渐变填充，并叠加目标参照亚群的红色中位竖直虚线与 Kruskal-Wallis P 值，直观展示跨组织特征投射的峰位右移。对应 Wang et al. (*J. Transl. Med.*, 2026) Supp. Fig. S6D 风格。

## 不适用

仅比较 2–3 组且需同屏叠加箱线图与散点抖动时，改用 [[templates/raincloud-box-combo]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/gene-set-scoring]]，槽位 `(gene-set-scoring, density)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### scores（aucell_ridgeline_scores.csv）：各细胞亚群 AUCell 特征打分表（subtype, score） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
