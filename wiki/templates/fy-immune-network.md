---
type: template
id: fy-immune-network
title: 免疫细胞相关预后网络图
status: ready
layouts: []
sources:
- recipes/figureya-81immune-network
panels: []
language: r
license: CC-BY-NC-SA-4.0
tags:
- survival-analysis
- transcriptomics
chart_types:
- network
keywords:
- igraph
- corrplot
- CIBERSORT
- MCPcounter
- logrank
- spearman
- plyr
- reshape2
favorite: false
primary_method: immune-infiltration-tme
style_tier: default
journal_style: FigureYa
---
# 免疫细胞相关预后网络图

![[templates/fy-immune-network/preview.png]]

> 许可：CC-BY-NC-SA-4.0（由 [[recipes/figureya-81immune-network|免疫细胞相关预后网络图]] 整理为独立可调用原生模板；`example/` 内含精简/虚拟测试数据用于端到端回归测试）。

<!-- facts:start -->
- 来源：[[recipes/figureya-81immune-network|免疫细胞相关预后网络图]]
- 语言：r
- 许可证：CC-BY-NC-SA-4.0
- 标签：survival-analysis、transcriptomics
- 图型：[[chart-types/network]]
- 输入接口：未声明 · 未声明 · 未声明 · 未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于与 [[recipes/figureya-81immune-network|免疫细胞相关预后网络图]] 相同图型与表格输入结构的科研可视化绘图；已将上游 R Markdown 抽离为独立可调用脚本 `code/render.R`，可通过 Studio 或 CLI 传入自定义表格。

## 不适用

模板脚本仅承接绘图渲染与既定展示统计，不替代上游全流程统计建模前提审查；若数据结构或列名与示例表差异较大，须先整理匹配列结构。

## 知识关联检查

派生自已过审 L1 配方 [[recipes/figureya-81immune-network]]，输入表采用模板内联表结构（`easy_input_HR.csv`、`easy_input_immune.csv`、`output_HR_corlor.csv`、`output_links.csv`），已按 method-map 挂载至分析方法 [[methods/immune-infiltration-tme]]。

## 数据要求

输入表文件：`easy_input_HR.csv`、`easy_input_immune.csv`、`output_HR_corlor.csv`、`output_links.csv`（详见 `spec.json` 与 `example/` 示例表）。

<!-- user:start -->
<!-- user:end -->
