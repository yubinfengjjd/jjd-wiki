---
type: template
id: dual-scale-pathway-comp-heatmap
title: 双色阶 M1/M2 与 CancerSEA 通路热图对齐组织/样本/计数条
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
- stacked-bar-flow
keywords:
- macrophage
- polarization
- CancerSEA
- dual-colorbar
- composition-bar
favorite: false
---
# 双色阶 M1/M2 与 CancerSEA 通路热图对齐组织/样本/计数条

![[templates/dual-scale-pathway-comp-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]] · [[chart-types/stacked-bar-flow]]
- 输入接口：[[interfaces/pathway-score-table|通路富集与多算法基因集打分表]] · [[interfaces/render-cell-proportions|细胞类型比例表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

单行水平联排两套独立色标热图（左侧 M1/M2 极化得分绿-黄-红渐变 + 中部 14 条 CancerSEA 功能通路黄-橙-深红渐变，各自顶部独立水平色条与单元格精确数值），右侧严格行对齐组织构成堆叠比例条、样本构成堆叠比例条、亚群细胞计数水平条及原生分类图例。对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 3G 风格。

## 不适用

单一色标功能基因或通路 Z-score 热图请使用同槽位默认模板 `pathway-zscore-heatmap`。

## 知识关联检查

2026-11-27：归属主方法 [[methods/gene-set-scoring]]，作为 `(gene-set-scoring, heatmap)` 槽位（默认模板 `pathway-zscore-heatmap`）的 `npj Precision Oncology (2026)` 画风变体（`style_tier: variant`，继承 `tags[0]: single-cell`）；真实示例数据取自 PMC13788201 `fig03_macro_heatmap_summary.tsv`（10.4 KB）与 `fig03_macro_m1_m2_hypoxia.tsv` 精简元数据列（48.1 KB，全量 1,142 个真实巨噬细胞零裁剪）。

## 数据要求

### pathway_summary（macro_pathway_summary.csv）：巨噬细胞亚群在 M1M2（M1/M2 极化）与 CancerSEA 14 条功能通路的均值热图长表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| subtype | str | 巨噬细胞亚群名称 |
| category | str | 色阶分组（M1M2 或 CancerSEA） |
| signature | str | 功能通路或极化标签名称 |
| mean | float | 亚群平均 UCell 活性得分 |

### cell_metadata（macro_cell_metadata.csv）：单细胞级亚群、组织来源与样本编号元数据表（用于构建右侧对齐的组织/样本堆叠条与细胞计数条） （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| mye_subtype | str | 巨噬细胞亚群名称 |
| tissue_group | str | 组织分组（ANT / Tumor(LN-) / Tumor(LN+)） |
| sample_id | str | 样本编号 |

### 可覆盖的 style

- `title`：`"Dual-Scale M1/M2 & CancerSEA UCell Heatmap Aligned with Tissue, Sample & Count Bars"`
- `width_in`：`11.4`
- `height_in`：`3.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
