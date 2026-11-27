---
type: template
id: concentric-funnel-ml-upset
title: 同心漏斗+ML特征UpSet图
status: ready
layouts: []
sources:
- methods/binary-ml-benchmark
panels: []
language: r
primary_method: binary-ml-benchmark
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- 机器学习
- transcriptomics
chart_types:
- upset
keywords:
- UpSet
- concentric-funnel
- feature-selection
- machine-learning
- gene-callout
- 铁律7
favorite: false
---
# 同心漏斗+ML特征UpSet图

![[templates/concentric-funnel-ml-upset/preview.png]]

<!-- facts:start -->
- 来源：[[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]]
- 语言：r
- 标签：机器学习、transcriptomics
- 图型：[[chart-types/upset]]
- 输入接口：[[interfaces/render-cell-membership|细胞级集合成员表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于多算法机器学习特征选择收敛展示：左上 2/3 层底对齐同心圆漏斗呈现特征降维体量，其余三象限采用 2x2 扁平 patchwork 实现 0.000pt 零错位 UpSet（显式 geom_rect 反向 Set Size 柱 + 斑马点阵 + 顶部彩色交集柱与阶梯基因引线），对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7A 铁律 7 标杆画风。

## 不适用

不适用于纯单细胞多算法富集基因集交集展示且不需要特征漏斗的场景（请使用 `irgsea-activated-upset`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/binary-ml-benchmark]]，填补空白槽位 `(binary-ml-benchmark, upset)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/render-cell-membership]]；真实小样本取自 PMC13788201 `fig07_feature_selection_upset.tsv`。

## 数据要求

### membership（render-cell-membership.csv）：特征/基因×机器学习算法二进制筛选成员关系长表（cell, set, member） [[interfaces/render-cell-membership|细胞级集合成员表]]

| 列 | 类型 | 含义 |
|---|---|---|
| cell | str | 细胞标识；同一集合内唯一；每个细胞每个集合一行 |
| set | str | 集合名；如 Ductal、G1S；顺序显式给出 |
| member | int | 是否属于该集合；只接受 0 或 1 |

### 可覆盖的 style

- `width`：`8.9`
- `height`：`4.9`
- `dpi`：`300`
- `funnel_title`：`"SPP1+ TAMs markers"`
- `funnel_subtitle`：`"(scRNA 300 / ST 152)"`
- `funnel_counts`：`[422, 382, 175]`
- `funnel_labels`：`["Union markers", "bulk RNA", "1000x80%\nstability"]`
- `max_combos`：`14`
- `max_callouts`：`7`
- `font_size`：`9.4`

## 使用记录

<!-- user:start -->
<!-- user:end -->
