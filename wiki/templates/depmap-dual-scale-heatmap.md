---
type: template
id: depmap-dual-scale-heatmap
title: DepMap 双标度横向黑框基因依赖性与效应热图
status: ready
layouts: []
sources:
- methods/genomic-epigenomic-landscape
panels: []
language: python
primary_method: genomic-epigenomic-landscape
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- multi-omics
- single-cell
chart_types:
- heatmap
keywords:
- DepMap
- CRISPR
- GeneDependency
- GeneEffect
- dual-scale-heatmap
- YY1
favorite: false
---
# DepMap 双标度横向黑框基因依赖性与效应热图

![[templates/depmap-dual-scale-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/genomic-epigenomic-landscape|基因组突变、CNV 与表观遗传图谱]]
- 语言：python
- 标签：multi-omics、single-cell
- 图型：[[chart-types/heatmap]]
- 输入接口：未声明 · 未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/genomic-epigenomic-landscape|基因组突变、CNV 与表观遗传图谱]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：DepMap 双标度横向黑框基因依赖性与效应热图，作为 (genomic-epigenomic-landscape, heatmap) 默认模板。；前提：准备依赖概率 (0-1) 与效应分数矩阵。；适配：导出 depmap_dependency_strip.csv 与 depmap_gene_effect_strip.csv。
    - 关系证据：methods/genomic-epigenomic-landscape.md#输出；templates/depmap-dual-scale-heatmap/spec.json；运行证据：templates/depmap-dual-scale-heatmap/verify/figure.png
<!-- facts:end -->

## 适用

上下叠放两套独立色标（`OrRd` 0–1 依赖概率 + `RdBu_r` 有符号 GeneEffect）的紧凑黑框横向热图，专用于呈现关键基因在数十株肿瘤细胞系（DepMap CRISPR）或高危肿瘤细胞中的功能必需性。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 6G 风格。

## 不适用

体细胞突变瀑布图请使用 `fy-oncoprintv2`。

## 知识关联检查

2026-11-22：归属主方法 [[methods/genomic-epigenomic-landscape]]，占用新建槽位 `(genomic-epigenomic-landscape, heatmap)` 设为 `style_tier: default`。

## 数据要求

### dependency（depmap_dependency_strip.csv）：候选基因在细胞系/单细胞上的依赖概率矩阵 (0-1) （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### gene_effect（depmap_gene_effect_strip.csv）：候选基因敲除效应分数矩阵 (GeneEffect) （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"PDAC Master TF · Dual-Scale Dependency & GeneEffect Heatmap"`
- `dpi`：`300`
- `width_in`：`8.4`
- `height_in`：`4.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
