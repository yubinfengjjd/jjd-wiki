---
type: template
id: complexheatmap-split-corr
title: ComplexHeatmap 双轨行注释分块相关性星号热图
status: ready
layouts: []
sources:
- methods/immune-infiltration-tme
panels: []
language: python
primary_method: immune-infiltration-tme
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- transcriptomics
- single-cell
chart_types:
- heatmap
keywords:
- ComplexHeatmap
- correlation-matrix
- row-split
- significance-stars
- SEMA3A
- NRP1
favorite: false
---
# ComplexHeatmap 双轨行注释分块相关性星号热图

![[templates/complexheatmap-split-corr/preview.png]]

<!-- facts:start -->
- 来源：[[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]]
- 语言：python
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/heatmap]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：ComplexHeatmap 双轨行注释分块相关性星号热图，可切换为 variant 相关矩阵。；前提：计算多锚点×多临床分层相关系数与 P 值。；适配：导出 split_corr_long.csv。
    - 关系证据：methods/immune-infiltration-tme.md#输出；templates/complexheatmap-split-corr/spec.json；运行证据：templates/complexheatmap-split-corr/verify/figure.png
<!-- facts:end -->

## 适用

严格复刻 R `ComplexHeatmap` 分块相关热图语法：左侧双轨颜色注释条（锚点基因 + 通路模块）、块间白色分隔带、白色单元格间距与 `* / ** / *** / ****` 显著性星号。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 5D 风格。

## 不适用

对称全矩阵层次聚类相关框请使用同槽位默认模板 [[templates/clustered-corr-boxes]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/immune-infiltration-tme]]；在 `(immune-infiltration-tme, heatmap)` 槽位设为 `style_tier: variant`，首标签对齐 `transcriptomics`。

## 数据要求

### correlations（split_corr_long.csv）：多锚点基因 × 临床分层 Spearman 相关系数与 P 值长表 （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"TCGA-PAAD · NRP1 / SEMA3A vs EMT & TGF-beta Markers"`
- `dpi`：`300`
- `width_in`：`6.2`
- `height_in`：`6.8`

## 使用记录

<!-- user:start -->
<!-- user:end -->
