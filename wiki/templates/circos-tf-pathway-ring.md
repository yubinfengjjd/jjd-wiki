---
type: template
id: circos-tf-pathway-ring
title: 半圆双环转录因子-靶基因-通路关联图
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- circos
keywords:
- circos
- TF-regulon
- DoRothEA
- target-gene
- semicircle
favorite: false
---
# 半圆双环转录因子-靶基因-通路关联图

![[templates/circos-tf-pathway-ring/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/circos]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

以半圆双环贝塞尔曲线展示核心转录因子（内环）与下游靶基因/调控方向（外环）的层级调控关系，适用于 DoRothEA/VIPER 或 SCENIC 调控子解析。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 2M 风格。

## 不适用

无方向高密度共表达模块请改用 [[templates/coexpr-hub-radial-network]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/gene-set-scoring]]，占用新建槽位 `(gene-set-scoring, circos)` 设为 `style_tier: default`，示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### edges（tf_target_ring.csv）：转录因子-靶基因-调控方向/通路边表（tf, target, mor, pathway） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
