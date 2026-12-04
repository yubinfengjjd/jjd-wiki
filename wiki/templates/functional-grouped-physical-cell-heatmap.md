---
type: template
id: functional-grouped-physical-cell-heatmap
title: 物理锁格功能分组基因表达热图
status: ready
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: default
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- complexheatmap
- physical-cell
- feature-group
- column-split
- zscore
- 铁律12
favorite: false
---
# 物理锁格功能分组基因表达热图

![[templates/functional-grouped-physical-cell-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于按功能类目（`feature_group`）分组展示聚合 `group × feature` 基因表达矩阵，基于原生 `ComplexHeatmap::Heatmap` 按第 12 维规则显式锁定物理单格宽高（`cell_width_mm` × `cell_height_mm`，杜绝极少行矩阵被拉伸为宽面条），并以 `style.value_mode` 严格区分预计算数值直接展示（`precomputed`）与显式标准化（`row_zscore`/`col_zscore`），底部热图主体居中色条（`align_heatmap_legend = "heatmap_center"`）。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 7J 标杆工艺。

## 不适用

不适用于逐细胞热图（请使用 `render-feature-heatmap`）或含百分比气泡表达矩阵（请使用 `seurat-faceted-multibox-dotplot`）。

## 知识关联检查

2026-12-04：归属主分析方法 [[methods/cell-type-annotation]]，作为 `(cell-type-annotation, heatmap)` 新槽位 `default (gold)` 模板；经 `rwiki check-dup` 确认零重复；绑定聚合矩阵接口 [[interfaces/group-feature-matrix]]；已通过单功能组、多功能组、`row_zscore` 与长基因名边界压测。

## 数据要求

### feature_matrix（group-feature-matrix.csv）：聚合亚群×特征表达长表（(group, feature) 唯一；显式区分 precomputed 与 row_zscore 标准化模式） [[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]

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
- `value_mode`：`"precomputed"`
- `z_clip`：`1.5`
- `cell_width_mm`：`7.5`
- `cell_height_mm`：`7.5`
- `heatmap_palette`：`["#5B84B1", "#F7F7F7", "#D98A82"]`
- `group_palette`：`["#9DC591", "#D5D98C", "#E5B486", "#7FA9D6", "#C8A6D6", "#8CC9BE", "#F2B6B0"]`
- `rect_border_col`：`"#FFFFFF"`
- `legend_title`：`"Scale expression"`
- `font_family`：`"sans"`
- `width_in`：`9.0`
- `height_in`：`3.0`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
