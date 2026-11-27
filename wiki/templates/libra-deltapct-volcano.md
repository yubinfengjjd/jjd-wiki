---
type: template
id: libra-deltapct-volcano
title: Libra双向DeltaPct火山图
status: draft
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- volcano
keywords:
- volcano
- Libra
- pseudobulk
- delta-pct
- winsorized
- ggrepel
- 铁律7
favorite: false
---
# Libra双向DeltaPct火山图

![[templates/libra-deltapct-volcano/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/volcano]]
- 输入接口：[[interfaces/render-de-results|差异表达结果表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞伪批量（如 Libra）或细胞亚群间差异表达展示，横轴为 Δ 表达比例（`pct_1 - pct_2`）、纵轴为 `avg_log2FC`，对超界极值做透明缩尾三角点编码并配白底黑框粗斜体 `ggrepel` 基因标注盒，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 3F 铁律 7 标杆画风。

## 不适用

不适用于以 `-log10(padj)` 作为纵轴的传统 Bulk RNA-seq 火山图（请使用标准火山图模板）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/differential-expression]]，作为 `(differential-expression, volcano)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/render-de-results]]；真实小样本取自 PMC13788201 `fig03_libra_ln_deg.tsv`。

## 数据要求

- `de_results` → 标准接口 [[interfaces/render-de-results]]（必需）：单细胞伪批量或两群差异表达标准表（gene, group1, group2, avg_log2FC, pct_1, pct_2, p_val, p_val_adj）

### 可覆盖的 style

- `width`：`5.2`
- `height`：`4.9`
- `dpi`：`300`
- `title`：`"Myeloid cells (LN+ vs. LN-)"`
- `fc_cut`：`0.5`
- `delta_cut`：`0.08`
- `padj_cut`：`0.05`
- `win_cap`：`3.6`
- `n_label_up`：`9`
- `n_label_down`：`8`
- `highlight_genes`：`["SPP1", "CCL18", "MARCO", "GPNMB", "S100A9", "HLA-DRB5", "HLA-B", "FCGR3A"]`
- `font_size`：`9.5`

## 使用记录

<!-- user:start -->
<!-- user:end -->
