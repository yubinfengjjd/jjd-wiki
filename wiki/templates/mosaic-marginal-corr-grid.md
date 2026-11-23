---
type: template
id: mosaic-marginal-corr-grid
title: 2D 分箱主导亚群马赛克相关性矩阵+边缘堆叠密度图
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
- scatter
- density
keywords:
- mosaic
- marginal-density
- spearman
- binned-scatter
- metabolism
favorite: false
---
# 2D 分箱主导亚群马赛克相关性矩阵+边缘堆叠密度图

![[templates/mosaic-marginal-corr-grid/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/scatter]] · [[chart-types/density]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

当单细胞相关性散点存在大量点重叠（>1,000 细胞）时，将二维平面划分为 2D 网格并按每格主导亚群着色、以细胞密度调节透明度，叠加线性趋势线、Spearman R/P 标注及顶部/右侧亚群边缘密度曲线。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 5D 风格。

## 不适用

样本量较少（<200 个样本）的 Bulk 队列双变量散点相关，建议改用 [[templates/marginal-hist-scatter]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/gene-set-scoring]]，槽位 `(gene-set-scoring, scatter)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### cells（tf_metabolism_cells.csv）：单细胞转录因子活性与糖酵解/丙酮酸/乳酸代谢通路打分表 （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
