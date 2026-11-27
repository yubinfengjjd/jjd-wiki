---
type: layout
id: 2026-11-19-hdwgcna-network__fig02
title: hdWGCNA 模块 GO 富集分面条图
status: archived
gallery_entry: 2026-11-19-hdwgcna-network/figures/fig02
gallery_version: 1
signedoff_version: 1
language: r
tags:
- 单细胞分析
- 转录组
panels:
  B: bar
chart_types:
- bar
templates:
- coexpr-module-enrich-bars
template_panels: {}
favorite: false
keywords:
- hdWGCNA
- enrichment-barplot
archived_from: pending_template
---
# hdWGCNA 模块 GO 富集分面条图

![[layouts/2026-11-19-hdwgcna-network__fig02/thumb.png]]

<!-- facts:start -->
- 来源：scRNA-hdWGCNA共表达网络分析【2】:富集分析及大型球体网络图构建可视化
- 公众号：KS生信科研课
- 日期：2026-08-10
- URL：https://mp.weixin.qq.com/s/LOpSnqiK3nfG-wVU8urzVw
- 画廊条目：2026-11-19-hdwgcna-network/figures/fig02
- 语言：r
- 数据来源：estimated
- 代码来源：adapted
- 标签：单细胞分析、转录组
- 关键词：hdWGCNA、enrichment-barplot
- 图型：[[chart-types/bar]]
- 面板：尚未拆分（B）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

`hdWGCNA` / `WGCNA` 多模块 Top N 通路富集对比分面条图；可调用模板已函数化为 [[templates/coexpr-module-enrich-bars]]。

## 不适用

不执行线上富集检验，需上游传入 `P < 0.05` 筛选后的 `-log10(P-value)` 整理表。

## 知识关联检查

2026-11-19：对应可调用 R 原生模板 [[templates/coexpr-module-enrich-bars]] 已 `ready` 并挂载于 [[methods/coexpression-ppi-network]]，本版式作面板 B 溯源记录（面板 A 见 [[layouts/2026-11-19-hdwgcna-network__fig01]]）。

## 使用记录

<!-- user:start -->
<!-- user:end -->
