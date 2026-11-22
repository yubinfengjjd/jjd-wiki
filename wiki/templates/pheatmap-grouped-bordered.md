---
type: template
id: pheatmap-grouped-bordered
title: pheatmap 紧凑黑框分组注释热图（代谢/通路活性）
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: python
primary_method: gene-set-scoring
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- pheatmap
- ComplexHeatmap
- bordered-heatmap
- scMetabolism
- scFEA
- PDAC
favorite: false
---
# pheatmap 紧凑黑框分组注释热图（代谢/通路活性）

![[templates/pheatmap-grouped-bordered/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/gene-set-scoring|基因集与通路签名打分]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：pheatmap 紧凑黑框 4 组热图（顶部注释条+左侧竖色条+完整通路名），可切换为 variant 代谢/通路热图。；前提：提供分组特征均值矩阵。；适配：导出 pheatmap_grouped_scores.csv。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/pheatmap-grouped-bordered/spec.json；运行证据：templates/pheatmap-grouped-bordered/verify/figure.png
<!-- facts:end -->

## 适用

严格复刻 R `pheatmap` / `ComplexHeatmap` 紧凑四组热图语法：每个单元格带 crisp 黑色网格线、顶部多色分组注释条与图例、左侧紧凑竖向 Z-score 色条、首列按梯度自动降序排列、右侧完整不截断通路名。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 7A / Fig. 7B / Fig. 2E 风格。

## 不适用

大矩阵多基因簇展示请使用同槽位默认模板 [[templates/pathway-zscore-heatmap]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/gene-set-scoring]]；因 `(gene-set-scoring, heatmap)` 槽位已由 [[templates/pathway-zscore-heatmap]] 占用 `default`，设为 `style_tier: variant` 且首标签对齐 `single-cell`。

## 数据要求

### matrix（pheatmap_grouped_scores.csv）：分组通路或代谢物平均活性矩阵（首列 feature + 各组数值列） （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `vmax`：`1.5`
- `dpi`：`300`
- `width_in`：`6.6`
- `height_in`：`6.4`

## 使用记录

<!-- user:start -->
<!-- user:end -->
