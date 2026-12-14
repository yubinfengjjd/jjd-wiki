---
type: template
id: pathway-da-score-lollipop
title: 代谢类别差异丰度得分棒棒糖图
status: draft
layouts: []
sources:
- methods/gene-set-enrichment
panels: []
language: r
primary_method: gene-set-enrichment
style_tier: default
craft_tier: gold
journal_style: Standard
tags:
- metabolomics
- multi-omics
chart_types:
- lollipop
keywords:
- da-score
- lollipop
- pathway-enrichment
- adjusted-pvalue
- metabolite-class
favorite: false
---
# 代谢类别差异丰度得分棒棒糖图

![[templates/pathway-da-score-lollipop/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-enrichment|基因集富集分析]]
- 语言：r
- 标签：metabolomics、multi-omics
- 图型：[[chart-types/lollipop]]
- 输入接口：[[interfaces/pathway-da-score-table|代谢通路与类别差异丰度得分汇总表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单队列代谢通路或代谢物化学大类的 Differential Abundance（DA）Score 汇总结果。水平线段从 `x = 0` 向左右延伸表示方向性净偏移，端点大小表示差异代谢物数，线段和端点颜色按上游 P 值连续映射；修正后的色标保证小 P 为鲜红 `#E31A1C`、大 P 为深紫 `#6A3D9A`。适合比较多条通路/类别中上下调差异代谢物的净方向偏移与统计显著性。

## 不适用

不适用于逐代谢物火山图、多亚群 ribbon/lollipop 复合图，或只有富集 P 值而没有方向计数分解的通路表。模板不会重新计算富集检验、不会推断上下调计数，也不接受 `da_score` 越界或与 `(up_count - down_count) / total_count` 不一致的表。

## 知识关联检查

2026-12-14：归属主方法 [[methods/gene-set-enrichment]]，绑定 [[interfaces/pathway-da-score-table|代谢通路与类别差异丰度得分汇总表]] 并填补 `(gene-set-enrichment, lollipop)` 默认槽位；区别于多亚群灰带 `scmetabolism-multidot-ribbon-lollipop`。实现保留原脚本圆端双向线段、`diff_count` 点径、`theme_bw` 与右侧双图例，并修复原脚本颜色反转 bug：不再用 `trans = "reverse"` 把小 P 错映成紫色，而是通过正确映射与反向色条让小 P 红、大 P 紫。

## 数据要求

### da_scores（pathway-da-score-table.csv）：通路/类别 DA Score 汇总表 [[interfaces/pathway-da-score-table|代谢通路与类别差异丰度得分汇总表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| pathway | str | 必需 | 代谢通路或化学大类唯一名称 |
| total_count | int | 必需 | 该集合内测得并注释的总特征数（正整数） |
| diff_count | int | 必需 | 显著差异特征数（非负，≤ total_count） |
| up_count | int | 必需 | 显著上调特征数 |
| down_count | int | 必需 | 显著下调特征数 |
| da_score | float | 必需 | `(up_count - down_count) / total_count`，必须在 `[-1, 1]` |
| p_value | float | 必需 | 上游通路/类别检验原始 P 值 |
| p_adjust | float | 必需* | 多重校正后 P 值 |

*接口层面 `p_adjust` 为可选，但默认 `p_col = "p_adjust"` 时本模板要求该列存在且无缺失。模板还强制校验 `up_count + down_count <= diff_count <= total_count` 与 DA 数学一致性。

### 可覆盖的 style

- `title`：`""`
- `subtitle`：`""`
- `x_lab`：`"DA Score"`
- `p_col`：`"p_adjust"`，可选 `"p_value"`（图例同步改为 `P-value`）
- `sort_by`：`"p"`，可选 `"da_score"`
- `wrap_width`：`34`（支持按空格、下划线、斜杠与连字符安全断行，并按 Cairo 实测字宽保底绘图区宽度）
- `segment_linewidth`：`1.4`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

`example/pathway-da-score-table.csv` 含 16 个 sacurine 化学大类 DA Score 汇总行，来源于 Bioconductor `ropls::sacurine`（CeCILL 包分发许可，Thevenot et al. 2015 归因保留）Pack A 冻结结果；方向计数、总数与 DA Score 均由上游计算，模板仅校验一致性并可视化。冻结表 `GP-27_sacurine_chemical_class_da_score.csv` SHA-256 `b04de74fc8e8ee6d3d51bf9acb35785b4f924157504c77496abb8c9e22df8c11`。本示例 CSV SHA-256 `8e915323f6c32ae549914edcdc2e9bcf0430aa2d8c28d5e2fabb52e3a65effc6`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
