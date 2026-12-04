---
type: template
id: unrooted-transcriptomic-tree-hull
title: 无根转录组相似树与谱系包络图
status: ready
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

### feature_matrix（group-feature-matrix.csv）：聚合亚群×特征表达矩阵长表（(group, feature) 唯一；可选 lineage 用于树叶着色与透明包络） [[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| group | str | 必需 | 细胞亚群、样本或分组名称（列/叶节点标识） |
| feature | str | 必需 | 基因、通路或特征名称（行标识）；(group, feature) 联合键必须唯一 |
| value | float | 必需 | 聚合数值（平均表达、伪批量表达或已标准化 Z-score；由模板 value_mode 区分原值展示与行标准化） |
| lineage | str | 可选 | 可选分组所属谱系/大类（用于无根树透明包络或列注释条） |
| feature_group | str | 可选 | 可选特征所属功能模块/通路大类（用于热图左侧行拆色带） |
| group_order | int | 可选 | 可选分组显示顺序（从 1 起） |
| feature_order | int | 可选 | 可选特征显示顺序（从 1 起） |

### 可覆盖的 style

- `title`：`""`
- `dist_method`：`"euclidean"`
- `hclust_method`：`"ward.D2"`
- `n_clades`：`3`
- `clade_palette`：`["#C5B4D8", "#95CE98", "#F3C79E", "#A4CBE4", "#F2B6B0"]`
- `lineage_palette`：`["#6A8E5F", "#9FA0CE", "#E69A9A", "#D97C42", "#5D9E6C", "#8858A8"]`
- `branch_color`：`"#5F7896"`
- `hull_alpha`：`0.28`
- `font_family`：`"sans"`
- `width_in`：`5.6`
- `height_in`：`4.2`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
