---
type: template
id: dual-strip-lr-arrow-dotplot
title: 双条带配受体表达点图与定向配对连线图
status: ready
layouts: []
sources:
- methods/cell-cell-communication
panels: []
language: r
primary_method: cell-cell-communication
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- dotplot
keywords:
- dual-strip
- lr-arrows
- checkpoint-pairs
- average-expression
- percent-expressed
favorite: false
---
# 双条带配受体表达点图与定向配对连线图

![[templates/dual-strip-lr-arrow-dotplot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/dotplot]]
- 输入接口：[[interfaces/render-dotplot-long|细胞类型 × 基因点图表]] · 未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于免疫检查点或配体–受体对在发送者/接收者两类细胞中的真实均值表达与阳性表达占比对照，以上下两条独立方框点带配合跨条定向配对箭线直观展示一对一与一对多配对关系（严格由 `render-dotplot-long.csv` 真实表达表 + 独立配对清单 `lr_pairs.csv` 驱动，严禁伪造通讯概率列；填补 `(cell-cell-communication, dotplot)` 空白槽位首任 `default (gold)`，源自 Cai et al., *npj Precision Oncology* 2026 Fig. 3D）。

## 不适用

不适用于携带置换通讯概率 `prob` 的多细胞对矩阵（请使用 `cellchat-single-prgn-bottomleft-bubble` 或 `cellchat-dual-cohort-highlight-bubble`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/cell-cell-communication]]，填补空白槽位 `(cell-cell-communication, dotplot)` 设为首任 `default (gold)`；绑定标准接口 [[interfaces/render-dotplot-long]] + 独立配对边清单 `lr_pairs.csv`。

## 数据要求

### dot_expr（render-dotplot-long.csv）：Ligands 与 Receptors 真实平均表达与阳性表达占比表 [[interfaces/render-dotplot-long|细胞类型 × 基因点图表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| group | str | 必需 | 细胞类型或分组；点图 x 轴 |
| feature | str | 必需 | 基因/marker 名称；点图 y 轴 |
| avg_expression | float | 必需 | 该组该基因的平均表达；缩放方式由课题说明 |
| pct_expressed | float | 必需 | 该组该基因的阳性细胞百分比，0–100 |
| target_group | str | 可选 | 该基因对应的目标细胞类型，可为空；仅用于基因排序 |

### lr_pairs（lr_pairs.csv）：独立配体-受体定向配对清单（ligand, receptor） （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| ligand | str | 配体基因名 |
| receptor | str | 受体基因名 |

### 可覆盖的 style

- `width_in`：`null`
- `height_in`：`3.6`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
