---
type: template
id: lodo-pr-prevalence-grid
title: 跨队列 LODO 精准-召回曲线（PR Curve）+ 阳性率基线图
status: ready
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- roc
keywords:
- lodo
- precision-recall
- auprc
- prevalence
- generalization
favorite: false
---
# 跨队列 LODO 精准-召回曲线（PR Curve）+ 阳性率基线图

![[templates/lodo-pr-prevalence-grid/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/roc]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

针对单细胞稀疏目标亚群（正负样本严重不平衡）的跨队列留一法（LODO）泛化评估，绘制多队列 Precision-Recall 曲线并叠加各队列真实阳性率（Prevalence）水平参考虚线及 AUPRC 注释。对应 Wang et al. (*J. Transl. Med.*, 2026) Supp. Fig. S4B 风格。

## 不适用

正负样本均衡且只需比较传统 ROC 灵敏度/特异度曲线时，可使用常规 ROC 模板。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-type-annotation]]，槽位 `(cell-type-annotation, roc)` 设为 `style_tier: default`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### pr_curves（lodo_pr_curves.csv）：跨队列 LODO Precision-Recall 曲线与基线阳性率表（dataset, recall, precision, auprc, prevalence） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
