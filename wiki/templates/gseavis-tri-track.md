---
type: template
id: gseavis-tri-track
title: GseaVis 三轨跑分曲线-红蓝排序梯度-指标分布图
status: ready
layouts: []
sources:
- methods/gene-set-enrichment
panels: []
language: python
primary_method: gene-set-enrichment
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- transcriptomics
- single-cell
chart_types:
- gsea-curve
keywords:
- GseaVis
- gseaNb
- GSEA
- fgsea
- leading-edge
- tri-track
favorite: false
---
# GseaVis 三轨跑分曲线-红蓝排序梯度-指标分布图

![[templates/gseavis-tri-track/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-enrichment|基因集富集分析]]
- 语言：python
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/gsea-curve]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/gene-set-enrichment|基因集富集分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：GseaVis 三轨跑分曲线（曲线+条码红蓝梯度+Ranked Metric 面积图），可切换为 variant GSEA 曲线。；前提：提供按统计量排序基因与命中标记。；适配：导出 gseavis_ranked_genes.csv。
    - 关系证据：methods/gene-set-enrichment.md#输出；templates/gseavis-tri-track/spec.json；运行证据：templates/gseavis-tri-track/verify/figure.png
<!-- facts:end -->

## 适用

严格复刻 R `GseaVis::gseaNb()` / `enrichplot::gseaplot2()` 经典三轨版式：上轨绿色跑分曲线+淡粉/淡蓝背景与 leading-edge 基因标注，中轨基因命中条码+红蓝排序梯度条，下轨 Ranked List Metric 灰色面积图。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 2K / Fig. 6C 风格。

## 不适用

简洁双轨 GSEA 图请使用同槽位默认模板 [[templates/gsea-running-enrichment]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/gene-set-enrichment]]；在 `(gene-set-enrichment, gsea-curve)` 槽位设为 `style_tier: variant`，首标签对齐 `transcriptomics`。

## 数据要求

### ranked（gseavis_ranked_genes.csv）：按差异统计量排序的基因表（gene, rank_metric, in_geneset） （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"PDAC LMIC · Oncogenic Signaling GSEA (GseaVis Style)"`
- `dpi`：`300`
- `width_in`：`6.0`
- `height_in`：`5.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
