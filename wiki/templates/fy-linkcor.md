---
type: template
id: fy-linkcor
title: 相关热图与连线蝴蝶图
status: ready
layouts: []
sources:
- recipes/figureya-228linkcor
panels: []
language: r
license: CC-BY-NC-SA-4.0
tags:
- transcriptomics
chart_types:
- heatmap
- network
keywords:
- ggcor
- Mantel-like link
- butterfly plot
- GSVA
- data.table
favorite: false
primary_method: coexpression-ppi-network
style_tier: default
journal_style: FigureYa
---
# 相关热图与连线蝴蝶图

![[templates/fy-linkcor/preview.png]]

> 许可：CC-BY-NC-SA-4.0（由 [[recipes/figureya-228linkcor|相关热图与连线蝴蝶图]] 整理为独立可调用原生模板；`example/` 内含精简/虚拟测试数据用于端到端回归测试）。

<!-- facts:start -->
- 来源：[[recipes/figureya-228linkcor|相关热图与连线蝴蝶图]]
- 语言：r
- 许可证：CC-BY-NC-SA-4.0
- 标签：transcriptomics
- 图型：[[chart-types/heatmap]] · [[chart-types/network]]
- 输入接口：未声明 · 未声明 · 未声明 · 未声明 · 未声明 · 未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于与 [[recipes/figureya-228linkcor|相关热图与连线蝴蝶图]] 相同图型与表格输入结构的科研可视化绘图；已将上游 R Markdown 抽离为独立可调用脚本 `code/render.R`，可通过 Studio 或 CLI 传入自定义表格。

## 不适用

模板脚本仅承接绘图渲染与既定展示统计，不替代上游全流程统计建模前提审查；若数据结构或列名与示例表差异较大，须先整理匹配列结构。

## 知识关联检查

派生自已过审 L1 配方 [[recipes/figureya-228linkcor]]，输入表采用模板内联表结构（`bladder cancer signature.txt`、`easy_input_blcaPath.txt`、`easy_input_gene.csv`、`easy_input_immPath.txt`、`immunotherapy predicted pathways.txt`、`tcga_blca_fpkm.txt`），已按 method-map 挂载至分析方法 [[methods/coexpression-ppi-network]]。

## 数据要求

输入表文件：`bladder cancer signature.txt`、`easy_input_blcaPath.txt`、`easy_input_gene.csv`、`easy_input_immPath.txt`、`immunotherapy predicted pathways.txt`、`tcga_blca_fpkm.txt`（详见 `spec.json` 与 `example/` 示例表）。

<!-- user:start -->
<!-- user:end -->
