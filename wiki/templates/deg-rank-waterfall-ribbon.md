---
type: template
id: deg-rank-waterfall-ribbon
title: DEG排序渐变瀑布丝带图
status: ready
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- waterfall
keywords:
- waterfall
- DEG-rank
- ribbon
- padj-gradient
- ggrepel
- 铁律7
favorite: false
---
# DEG排序渐变瀑布丝带图

![[templates/deg-rank-waterfall-ribbon/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/waterfall]]
- 输入接口：[[interfaces/render-de-results|差异表达结果表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于全基因组（500 至 20,000+ 基因）按 `avg_log2FC` 降序排列的连续瀑布丝带图，以银灰→浅青→湖蓝→深海蓝连续映射 `-log10(padj)`，配右上角白底黑框色条及左右两侧等比例偏移的直引线极值基因标注，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 3M 铁律 7 标杆画风。

## 不适用

不适用于少于 20 个候选基因的条形贡献展示（请使用 `scdist-perturbation-diverging-bar`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/differential-expression]]，填补空白槽位 `(differential-expression, waterfall)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/render-de-results]]；真实小样本取自 PMC13788201 `fig03_spp1_deg_rank.tsv`。

## 数据要求

### de_results（render-de-results.csv）：全基因差异表达排序标准表（gene, group1, group2, avg_log2FC, pct_1, pct_2, p_val, p_val_adj） [[interfaces/render-de-results|差异表达结果表]]

| 列 | 类型 | 含义 |
|---|---|---|
| gene | str | 基因/特征标识；同一 group1 内唯一 |
| group1 | str | 比较组；一个模板文件只放一个 group1 |
| group2 | str | 参照组或 rest |
| avg_log2FC | float | group1 相对 group2 的 log2 倍数变化 |
| pct_1 | float | group1 中阳性细胞比例，0–1 |
| pct_2 | float | group2 中阳性细胞比例，0–1 |
| p_val | float | 原始 p 值 |
| p_val_adj | float | 多重校正后的 p 值 |

### 可覆盖的 style

- `width`：`3.8`
- `height`：`5.0`
- `dpi`：`300`
- `title`：`"TAM cells - most DEGs in SPP1+TAM"`
- `xlab`：`"Genes"`
- `ylab`：`"avg_log2FC"`
- `n_label_up`：`8`
- `n_label_down`：`8`
- `highlight_up`：`["CCL2", "CCL20", "TIMP1", "VCAN", "IL1B", "PHLDA1", "FCN1", "SPP1"]`
- `highlight_down`：`["A2M", "HLA-DQA1", "CXCL9", "HLA-DPA1", "FOLR2", "C1QC", "C1QB", "CXCL10"]`
- `p_cap`：`100`
- `font_size`：`9.4`

## 使用记录

<!-- user:start -->
<!-- user:end -->
