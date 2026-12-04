---
type: template
id: multi-cluster-strip-volcano
title: 多亚群并列条带全基因组火山图
status: ready
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: variant
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- volcano
keywords:
- volcano
- multi-cluster
- strip-volcano
- deg
- ggrepel
favorite: false
---
# 多亚群并列条带全基因组火山图

![[templates/multi-cluster-strip-volcano/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/volcano]]
- 输入接口：[[interfaces/deg-result-table|差异表达标准结果表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/differential-expression|差异表达分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于将多个细胞亚群（`cell_type`）的全基因组差异表达结果并列排布为带中央彩色亚群徽标带的条带火山图，同时支持单向正值（`log2FC > 0`）与双向正负差异展示，并以 `ggrepel` 自动防叠标注各亚群 Top-N 显著基因。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 1J / SFig. 2C 标杆工艺。

## 不适用

不适用于展示单个两两对比的经典对称 `-log10(P)` vs `log2FC` / `DeltaPct` 火山图（请使用默认模板 `libra-deltapct-volcano`）。

## 知识关联检查

2026-12-04：归属主方法 [[methods/differential-expression]]，作为 `(differential-expression, volcano)` 槽位 `variant (gold)`（保留 `libra-deltapct-volcano` 为双组默认）；经 `rwiki check-dup` 确认几何拓扑完全不同；绑定标准接口 [[interfaces/deg-result-table]]；已通过单亚群、多亚群、双向负值与长标签边界压测。

## 数据要求

### deg_table（deg-result-table.csv）：多亚群差异表达标准结果表（按 cell_type 拆分并列条带，标注各亚群 Top-N 显著差异基因） [[interfaces/deg-result-table|差异表达标准结果表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| gene | str | 必需 | 基因符号或特征名 |
| group_case | str | 必需 | 处理组或比较组名称（分子侧） |
| group_ctrl | str | 必需 | 对照组或参照组名称（分母侧） |
| cell_type | str | 可选 | 单细胞亚群名称（Bulk 转录组场景填 Bulk 或 All） |
| log2FC | float | 必需 | log2 倍数变化（group_case 相对 group_ctrl） |
| pct_1 | float | 可选 | group_case 中阳性表达细胞比例（0-1） |
| pct_2 | float | 可选 | group_ctrl 中阳性表达细胞比例（0-1） |
| p_val | float | 必需 | 原始检验 P 值 |
| padj | float | 必需 | 多重检验校正后 P 值（FDR/BH） |

### 可覆盖的 style

- `title`：`""`
- `top_n`：`4`
- `padj_cutoff`：`0.05`
- `bg_color`：`"#8DA8CE"`
- `top_color`：`"#AD3B46"`
- `strip_palette`：`["#B4D69C", "#F4B4B0", "#9EC1DE", "#F4CA64", "#C8A8D8", "#D97C42", "#8CC9BE", "#E69A9A"]`
- `ylab`：`"Log2 fold change"`
- `max_bg_per_cluster`：`1500`
- `font_family`：`"sans"`
- `width_in`：`7.6`
- `height_in`：`3.6`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
