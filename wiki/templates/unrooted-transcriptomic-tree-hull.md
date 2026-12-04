---
type: template
id: unrooted-transcriptomic-tree-hull
title: 无根转录组相似树与谱系包络图
status: draft
layouts: []
sources:
- methods/cell-clustering
panels: []
language: r
primary_method: cell-clustering
style_tier: default
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- tree
keywords:
- unrooted-tree
- hclust
- ggtree
- ape
- transcriptomic-similarity
- clade-hull
favorite: false
---
# 无根转录组相似树与谱系包络图

![[templates/unrooted-transcriptomic-tree-hull/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-clustering|单细胞聚类分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/tree]]
- 输入接口：[[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于从聚合 `group × feature` 伪批量/平均表达矩阵计算细胞亚群转录组层次相似性，并基于原生 `ape::as.phylo(hclust)` + `ggtree::ggtree(layout = "equal_angle")` 绘制无根相似树、半透明支系包络（天然兼容单节点支系）及 `ggrepel` 防叠叶标签。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 3B / SFig. 2G 标杆工艺。

## 不适用

不适用于携带演化分支支持率或时间标尺的分子系统发育树（请使用含 bootstrap 标尺的专用系统发育树），亦不适用于少于 3 个亚群的矩阵。

## 知识关联检查

2026-12-04：归属主方法 [[methods/cell-clustering]]，填补 `chart-types/tree.md` 空白并作为 `(cell-clustering, tree)` 新槽位 `default (gold)` 模板；经 `rwiki check-dup` 确认全库零树图冲突；绑定专用聚合矩阵接口 [[interfaces/group-feature-matrix]]（彻底去除无关的 `percent` 语义）；已通过单节点支系、多亚群、重复键拦截与长标签边界压测。

## 数据要求

### feature_matrix（group-feature-matrix.csv） [[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]

必填列：`group`, `feature`, `value`（`(group, feature)` 唯一且有限）；可选列：`lineage`（用于叶节点着色与图例）。

## 使用记录

<!-- user:start -->
<!-- user:end -->
