---
type: template
id: tf-activity-corr-combo
title: 多亚群转录因子活性折线+通路相关性双行热图组合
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
- single-cell
- transcriptomics
chart_types:
- heatmap
- trend
keywords:
- regulon
- dorothea
- transcription-factor
- correlation
- combo-heatmap
favorite: false
---
# 多亚群转录因子活性折线+通路相关性双行热图组合

![[templates/tf-activity-corr-combo/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]] · [[chart-types/trend]]
- 输入接口：未声明 · 未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

上方以多亚群彩色折线刻画 Top 转录因子（DoRothEA/VIPER 或 SCENIC）的标准化活性分布，下方严格对齐多行蓝色 Spearman 相关性热图带，联动揭示核心调控子与目标免疫/代谢通路的相关强度。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 3G 风格。

## 不适用

仅需展示二维通路 Z-score 矩阵而无连续相关带时，改用 [[templates/pathway-zscore-heatmap]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/gene-set-scoring]]，槽位 `(gene-set-scoring, heatmap)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### tf_activity（tf_mean_by_subtype.csv）：细胞亚群 x Top 转录因子标准化活性宽表（subtype, TF1, TF2, ...） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

### tf_corr（tf_pathway_correlations.csv）：转录因子与目标通路的 Spearman 相关系数表（tf, cor_tcell, cor_acute） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
