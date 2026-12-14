---
type: template
id: pvalue-gradient-bubble-volcano
title: 显著性渐变气泡差异火山图
status: draft
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: variant
craft_tier: gold
journal_style: Standard
tags:
- single-cell
- transcriptomics
chart_types:
- volcano
keywords:
- volcano
- adjusted-pvalue
- gradient-bubble
- ggrepel
- log2fc
favorite: false
---
# 显著性渐变气泡差异火山图

![[templates/pvalue-gradient-bubble-volcano/preview.png]]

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

适用于单一比较、单一细胞类型/Bulk 面板的差异表达结果，其中横轴为 `log2FC`、纵轴为 `-log10(padj)`。点的填充色与大小同时连续映射显著性，黑色细描边气泡在蓝—黄—红 7 档 `RdYlBu` 衍生色板上呈现显著性梯度；显著且超过 FC 阈值的上下调 Top-N 基因用加粗 `ggrepel` 标签标出。适合强调“效应方向 + 连续显著性强度”的全基因组火山图。

## 不适用

不适用于横轴为 `DeltaPct`、纵轴为 `log2FC` 的组成/表达比例图（使用 [[templates/libra-deltapct-volcano|DeltaPct 差异火山图]] 类模板），也不适用于多亚群并列条带火山图。输入必须已经包含上游检验的 `p_val` 与 `padj`；模板不做差异检验、不重新校正 P 值，也不把多个比较或多细胞类型混画在一个面板中。

## 知识关联检查

2026-12-14：归属主方法 [[methods/differential-expression]]，绑定标准接口 [[interfaces/deg-result-table|差异表达结果表]]；与 `libra-deltapct-volcano` 的 DeltaPct 语义、`multi-cluster-strip-volcano` 的多亚群条带布局均不重复。实现逐项保留原图连续 `-log10(padj)` 双编码、shape 21 黑描边气泡、`theme_minimal` 加粗黑框、显著性阈值虚线、方向性上角注和底部水平双图例，并补充零 padj 最小正数保护与 `y_cap` 封顶边界。

## 数据要求

### deg_result（deg-result-table.csv）：单比较差异表达结果表 [[interfaces/deg-result-table|差异表达结果表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| gene | str | 必需 | 基因符号或特征名；本面板内唯一 |
| group_case | str | 必需 | 比较组名称（分子侧） |
| group_ctrl | str | 必需 | 参照组名称（分母侧） |
| cell_type | str | 可选 | 细胞类型；Bulk 可填 `Bulk` 或 `All` |
| log2FC | float | 必需 | `group_case` 相对 `group_ctrl` 的 log2 倍数变化 |
| pct_1 | float | 可选 | 比较组阳性表达比例 |
| pct_2 | float | 可选 | 参照组阳性表达比例 |
| p_val | float | 必需 | 原始检验 P 值 |
| padj | float | 必需 | 多重校正后 P 值（FDR/BH） |

一个输入文件必须只含一个 `group_case/group_ctrl` 比较和一个 `cell_type`。`padj = 0` 的行用该表中最小正 padj 的一半进行绘图保护；该处理只影响坐标显示，不回写或重算统计量。启用 `y_cap` 封顶时，Y 轴、连续色条与气泡尺寸图例均显式标示 `≥<y_cap>` 上限并在上方预留独立引线区分散封顶基因标签（控制台记录封顶点数，不在画布上印制灰字副注）；超长组名自动换行防止横轴和顶部方向标语裁切。

### 可覆盖的 style

- `title`：`""`
- `padj_cut`：`0.05`
- `fc_cut`：`1.0`
- `top_n_up`：`8`
- `top_n_down`：`8`
- `y_cap`：`null`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

`example/deg-result-table.csv` 含 2301 行，来源于 Bioconductor `airway`（Himes et al. 2014，GEO GSE52778；Bioconductor 实验数据包 LGPL、原文 CC BY 4.0）经 DESeq2 得到的 `trt vs untrt` 结果。公开示例从冻结全表中做尺寸受限切片，保留大效应长尾并掺入非显著背景点，所有行均带非缺失 padj，列名已标准化为本接口契约。冻结完整表 `GP-24a_airway_deseq2_full.csv` SHA-256 `c7e3ed98cc6786e4a63775dcf0d51bedb240ad3ab34c4ed09d26bd35e7535034`。本示例 CSV SHA-256 `5b43f02d2c1962adba96378a051f1669010b5b9d3239f96992cbc8f634aaab64`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
