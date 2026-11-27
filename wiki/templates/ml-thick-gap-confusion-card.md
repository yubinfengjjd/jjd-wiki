---
type: template
id: ml-thick-gap-confusion-card
title: 粗白缝4色混淆矩阵+7指标卡
status: draft
layouts: []
sources:
- methods/ml-consensus-binary-benchmark
panels: []
language: r
primary_method: ml-consensus-binary-benchmark
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- 机器学习
- multi-omics
chart_types:
- heatmap
keywords:
- confusion-matrix
- metrics-card
- Sensitivity
- Kappa
- binary-classification
- 铁律7
favorite: false
---
# 粗白缝4色混淆矩阵+7指标卡

![[templates/ml-thick-gap-confusion-card/preview.png]]

<!-- facts:start -->
- 来源：[[methods/ml-consensus-binary-benchmark|methods/ml-consensus-binary-benchmark]]
- 语言：r
- 标签：机器学习、multi-omics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于以 5pt 超粗白缝 4 色饱和 2x2 混淆矩阵配底部纯黑框两行 7 指标摘要卡（Sensitivity/Specificity/Precision/Recall/F1score/Accuracy/Kappa）汇报二分类模型冻结阈值落地效能，内置零除退化（如 TN=0）安全守卫与标准 Unicode 减号，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7J/M/P 铁律 7 标杆画风。

## 不适用

不适用于 100+ 候选模型跨多队列 AUROC 总览热图（请使用 `ml-111-model-benchmark-heatmap`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/ml-consensus-binary-benchmark]]，作为 `(binary-ml-benchmark, heatmap)` 槽位铁律 7 `variant (gold)`（与 `ml-111-model-benchmark-heatmap` 默认总览热图互补）；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_best_model_preds_cm.tsv`。

## 数据要求

- `predictions` → 标准接口 [[interfaces/binary-ml-predictions]]（必需）：单模型逐样本真实标签、预测概率与判定阈值标准表（cohort, model_id, y_true, y_prob, [threshold]）

### 可覆盖的 style

- `width`：`3.8`
- `height`：`3.4`
- `dpi`：`300`
- `cohort`：`""`
- `model_id`：`""`
- `neg_label`：`"pN0"`
- `pos_label`：`"pN1"`
- `pred_low_label`：`"Low"`
- `pred_high_label`：`"High"`
- `font_size`：`10.6`

## 使用记录

<!-- user:start -->
<!-- user:end -->
