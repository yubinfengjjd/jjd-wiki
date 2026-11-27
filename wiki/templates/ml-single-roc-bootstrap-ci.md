---
type: template
id: ml-single-roc-bootstrap-ci
title: 单模型pROC+Bootstrap置信带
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
- roc
keywords:
- ROC
- pROC
- bootstrap-CI
- DeLong
- binary-classification
- 铁律7
favorite: false
---
# 单模型pROC+Bootstrap置信带

![[templates/ml-single-roc-bootstrap-ci/preview.png]]

<!-- facts:start -->
- 来源：[[methods/ml-consensus-binary-benchmark|methods/ml-consensus-binary-benchmark]]
- 语言：r
- 标签：机器学习、multi-omics
- 图型：[[chart-types/roc]]
- 输入接口：[[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

基于原生 `pROC::roc(direction='<')` 与 `pROC::ci.se` 绘制单模型阶梯 ROC 曲线、Bootstrap 95% 灵敏度置信阴影带及 DeLong 95% CI 标注，方框等比坐标轴，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7I/L/O 铁律 7 标杆画风。

## 不适用

不适用于单图内并排比较 3–8 个候选模型 ROC 曲线的场景（请使用 `ml-multimodel-roc-panel`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/ml-consensus-binary-benchmark]]，填补空白槽位 `(binary-ml-benchmark, roc)` 设为唯一 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_best_model_preds_cm.tsv`。

## 数据要求

- `predictions` → 标准接口 [[interfaces/binary-ml-predictions]]（必需）：二分类模型逐样本真实标签与预测概率标准表（cohort, eval_track, model_id, y_true, y_prob）

### 可覆盖的 style

- `width`：`3.8`
- `height`：`3.8`
- `dpi`：`300`
- `title`：`"TCGA (Training)"`
- `cohort`：`""`
- `model_id`：`""`
- `curve_color`：`"#246B73"`
- `ci_color`：`"#3D939B"`
- `boot_n`：`500`
- `font_size`：`10.6`

## 使用记录

<!-- user:start -->
<!-- user:end -->
