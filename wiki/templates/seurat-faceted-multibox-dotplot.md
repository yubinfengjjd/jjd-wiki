---
type: template
id: seurat-faceted-multibox-dotplot
title: 分面独立多框标志基因气泡点图（Seurat风格+谱系色条）
status: ready
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- dotplot
keywords:
- dotplot
- marker-genes
- faceted-multibox
- seurat
- lineage-strip
favorite: false
---
# 分面独立多框标志基因气泡点图（Seurat风格+谱系色条）

![[templates/seurat-faceted-multibox-dotplot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/dotplot]]
- 输入接口：[[interfaces/render-dotplot-long|细胞类型 × 基因点图表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞转录组多细胞亚群×多谱系标志基因表达展示，采用白缝独立多框分面（`facet_grid(~feature_group, scales='free_x', space='free_x')`）叠加底部 1:1 对齐的谱系色带与顶部双联图例（连续表达色条 + 阳性率圆点尺寸），对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 1D / Fig. 3B 铁律 7 黄金标杆画风。

## 不适用

不适用于需同时编码差异倍数与统计显著性 P 值的火山图/气泡图（请使用 `deg-result-table` 类差异图模板）或逐细胞连续表达空间分布（请使用 `scrna-feature-umap-grid`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/cell-type-annotation]]，以铁律 7 `craft_tier: gold` 竞选升级 `(cell-type-annotation, dotplot)` 槽位默认模板（取代单框 `marker-bubble-dotplot`）；绑定标准接口 [[interfaces/render-dotplot-long]]；真实小样本取自 PMC13788201 `fig01_dotplot_markers.tsv`（240 行）。

## 数据要求

### dotplot_long（render-dotplot-long.csv）：细胞类型×标志基因平均表达与阳性比例长表（含可选 target_group 分面模块列） [[interfaces/render-dotplot-long|细胞类型 × 基因点图表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| group | str | 必需 | 细胞类型或分组；点图 x 轴 |
| feature | str | 必需 | 基因/marker 名称；点图 y 轴 |
| avg_expression | float | 必需 | 该组该基因的平均表达；缩放方式由课题说明 |
| pct_expressed | float | 必需 | 该组该基因的阳性细胞百分比，0–100 |
| target_group | str | 可选 | 该基因对应的目标细胞类型，可为空；仅用于基因排序 |

### 可覆盖的 style

- `title`：`""`
- `width_in`：`7.6`
- `height_in`：`4.2`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
