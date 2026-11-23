---
type: template
id: permutation-null-hist-vline
title: 1,000 次空间标签置换零分布直方图+观测值红虚线
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: r
primary_method: spatial-transcriptomics-microenvironment
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- density
keywords:
- permutation
- null-distribution
- histogram
- spatial-colocalization
- pvalue
favorite: false
---
# 1,000 次空间标签置换零分布直方图+观测值红虚线

![[templates/permutation-null-hist-vline/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/density]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

将空间转录组配受体共定位的 1,000 次随机标签置换零分布绘制为分面直方图，叠加实测差值的红色加粗竖直虚线及经验单侧 P 值，严格检验空间共表达的非随机显著性。对应 Wang et al. (*J. Transl. Med.*, 2026) Supp. Fig. S13C 风格。

## 不适用

比较连续多组分布而非单一置换检验统计量时，改用 [[templates/faceted-overlap-density]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，槽位 `(spatial-transcriptomics-microenvironment, density)` 设为 `style_tier: default`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### permutations（spatial_permutation_null.csv）：多切片 1,000 次空间置换检验结果表（sample, perm_diff, observed_diff, perm_p） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
