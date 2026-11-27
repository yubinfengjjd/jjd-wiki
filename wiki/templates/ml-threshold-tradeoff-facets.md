---
type: template
id: ml-threshold-tradeoff-facets
title: 四指标阈值权衡白框分面图
status: draft
layouts: []
sources:
- methods/ml-consensus-binary-benchmark
panels: []
language: r
primary_method: ml-consensus-binary-benchmark
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- 机器学习
- multi-omics
chart_types:
- trend
keywords:
- threshold-tradeoff
- Sensitivity
- Specificity
- PPV
- NPV
- facet
- 铁律7
favorite: false
---
# 四指标阈值权衡白框分面图

![[templates/ml-threshold-tradeoff-facets/preview.png]]

<!-- facts:start -->
- 来源：[[methods/ml-consensus-binary-benchmark|methods/ml-consensus-binary-benchmark]]
- 语言：r
- 标签：机器学习、multi-omics
- 图型：[[chart-types/trend]]
- 输入接口：[[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于以 1x4 白底黑框粗斜体分面横向展示多模型 Sensitivity / Specificity / PPV / NPV 随概率阈值变化的权衡曲线，反向百分比横轴带防碰撞安全留白，支持预计算坐标与逐样本预测实时扫描双模式，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7F 铁律 7 标杆画风。

## 不适用

不适用于单一固定阈值下的混淆矩阵展示（请使用 `ml-thick-gap-confusion-card`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/ml-consensus-binary-benchmark]]，填补空白槽位 `(binary-ml-benchmark, trend)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_top5_roc_pr_dca_cal_thresh.tsv`。

## 数据要求

- `predictions` → 标准接口 [[interfaces/binary-ml-predictions]]（必需）：多模型阈值-指标权衡曲线（curve_type='threshold', metric_name in {sens,spec,ppv,npv}）或逐样本预测概率表

### 可覆盖的 style

- `width`：`6.6`
- `height`：`3.5`
- `dpi`：`300`
- `title`：`""`
- `cohort`：`""`
- `palette`：`["#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2"]`
- `show_legend`：`true`
- `font_size`：`10.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
