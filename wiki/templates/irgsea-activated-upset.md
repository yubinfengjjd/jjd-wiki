---
type: template
id: irgsea-activated-upset
title: 左彩色集合条与斑马点阵多集合交集 UpSet 图（irGSEA风格）
status: ready
layouts: []
sources:
- methods/set-intersection-and-group-stats
panels: []
language: r
primary_method: set-intersection-and-group-stats
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- upset
keywords:
- upset
- irgsea
- set-intersection
- complexheatmap
- zebra-matrix
favorite: false
---
# 左彩色集合条与斑马点阵多集合交集 UpSet 图（irGSEA风格）

![[templates/irgsea-activated-upset/preview.png]]

<!-- facts:start -->
- 来源：[[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/upset]]
- 输入接口：[[interfaces/render-cell-membership|细胞级集合成员表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于多细胞类型/多算法激活通路、差异基因或候选特征的多集合交集分析（`distinct` 模式），完整呈现左侧反转彩色横向集合大小条（`Counts`）、交替浅蓝灰斑马条纹点阵连线与顶部带精确整数标注的交集柱（`Intersections`），对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 1I / SFig. 1B 铁律 7 标杆画风。

## 不适用

不适用于仅有 2–3 个集合且强调面积直观重叠的维恩图（请使用 `set-venn`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/set-intersection-and-group-stats]]，以铁律 7 `craft_tier: gold` 竞选升级 `(set-intersection-and-group-stats, upset)` 槽位默认模板（取代缺少左侧彩色集合条的 `set-upset`）；绑定标准接口 [[interfaces/render-cell-membership]]；真实小样本取自 PMC13788201 `sfig01_irgsea_ln_neg.rds`（`direction=='up'` 且 `p<0.05` 严格 69 条激活记录）。

## 数据要求

### membership（render-cell-membership.csv）：对象×集合 0/1 二值归属长表（如激活 Hallmark 通路×细胞类型归属矩阵） [[interfaces/render-cell-membership|细胞级集合成员表]]

| 列 | 类型 | 含义 |
|---|---|---|
| cell | str | 细胞标识；同一集合内唯一；每个细胞每个集合一行 |
| set | str | 集合名；如 Ductal、G1S；顺序显式给出 |
| member | int | 是否属于该集合；只接受 0 或 1 |

### 可覆盖的 style

- `title`：`""`
- `width_in`：`8.4`
- `height_in`：`4.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
