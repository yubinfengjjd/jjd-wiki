---
type: template
id: metabolomics-vip-volcano
title: 代谢组 VIP 与显著性双阈值火山图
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
- metabolomics
chart_types:
- volcano
keywords:
- metabolomics
- vip
- opls-da
- volcano
- dual-threshold
favorite: false
---
# 代谢组 VIP 与显著性双阈值火山图

![[templates/metabolomics-vip-volcano/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：single-cell、metabolomics
- 图型：[[chart-types/volcano]]
- 输入接口：[[interfaces/metabolite-vip-de-table|代谢组 VIP 与单变量差异汇总表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于代谢组中多元判别模型与单变量差异检验已经完成后的代谢物汇总表。模板按 `vip > vip_cutoff`、`p < p_cutoff` 与可选 `abs(log2FC) >= fc_cutoff` 做双/三阈值门控，使用金黄（Up）、灰（Not）、钴蓝（Down）三色离散编码；最显著的上下调代谢物叠加空心黑环并用白底细框 `geom_label_repel` 标注。适合呈现 OPLS-DA/PLS-DA VIP 与 P 值联合筛选结果。

## 不适用

不适用于没有 `vip` 列的普通转录组差异表（使用 [[templates/pvalue-gradient-bubble-volcano|显著性渐变气泡差异火山图]]），也不适用于在渲染阶段拟合 OPLS/PLS 模型或重新计算 VIP。默认 `prefer_upstream_direction = false`，确保点色、空心黑环、标签、阈值线与标题始终按当前 `(vip_cutoff, p_cutoff, fc_cutoff, p_col)` 严格同源；若显式设 `prefer_upstream_direction = true` 但输入 `direction` 列与当前阈值判定存在冲突，模板将报错拒绝而不静默错染。

## 知识关联检查

2026-12-14：归属主方法 [[methods/differential-expression]]，绑定标准接口 [[interfaces/metabolite-vip-de-table|代谢物 VIP 与差异检验汇总表]]；与 `pvalue-gradient-bubble-volcano` 在输入契约（强制 VIP）、离散显著性门控、三色语义和白盒标签体系上严格区分。实现保留原图浅灰底白网格、金黄/灰/钴蓝点色、空心黑环重点标记与右侧 `Significant` 离散图例，并显式支持 `p_col = "padj"` 时同步改坐标和标题口径。

## 数据要求

### vip_de（metabolite-vip-de-table.csv）：代谢物 VIP 与差异检验表 [[interfaces/metabolite-vip-de-table|代谢物 VIP 与差异检验汇总表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| metabolite | str | 必需 | 代谢物或小分子特征唯一名称 |
| log2FC | float | 必需 | 比较组相对参照组的 log2 倍数变化 |
| p_val | float | 必需 | 上游单变量检验原始 P 值 |
| vip | float | 必需 | OPLS-DA / PLS-DA 变量重要性投影得分 |
| padj | float | 可选 | 多重校正后 P 值（BH/FDR） |
| direction | str | 可选 | 上游预判定 `Up`、`Down`、`Not` |
| group_case | str | 可选 | 比较组名称 |
| group_ctrl | str | 可选 | 参照组名称 |
| chemical_class | str | 可选 | 代谢物化学大类注释 |

`metabolite` 必须唯一；`vip` 必须非负有限。默认使用 `p_val`，当 `p_col = "padj"` 时要求 `padj` 列存在且无缺失。

### 可覆盖的 style

- `title`：`null`（默认自动写出当前阈值口径）
- `p_col`：`"p_val"`，可选 `"padj"`
- `vip_cutoff`：`1.0`
- `p_cutoff`：`0.05`
- `fc_cutoff`：`0.0`
- `prefer_upstream_direction`：`false`（默认按当前阈值实时判定；设为 `true` 时强制校验上游 `direction` 与当前阈值一致，冲突即报错拒绝）
- `top_n_up`：`5`
- `top_n_down`：`5`
- `label_width`：`34`
- `x_lab`：`"log2 fold-change"`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

`example/metabolite-vip-de-table.csv` 含 109 个注释代谢物，来源于 Bioconductor `ropls::sacurine`（183 个成人尿液样本 × 109 个代谢物；ropls 包分发许可 CeCILL，Thevenot et al. 2015/Workflow4Metabolomics 归因保留）Pack A 冻结 VIP/差异汇总结果。冻结表 `GP-24b_sacurine_vip_volcano.csv` SHA-256 `81e87acf9b5bc08be74c4cf5993ccdd3f273fc6ef64780b99499ca6d15972e60`。本示例 CSV SHA-256 `ed2498899bc4519a91ba02241e5fa7ce11a94df6582e3fa0a534bd0a39d9e152`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
