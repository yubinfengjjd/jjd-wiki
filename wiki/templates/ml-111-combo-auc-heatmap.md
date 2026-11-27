---
type: template
id: ml-111-combo-auc-heatmap
title: 111 种机器学习组合多队列 AUC 热图与均值条形图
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
- single-cell
- transcriptomics
chart_types:
- heatmap
- bar
keywords:
- machine-learning
- auc-heatmap
- multi-cohort
- benchmark
- npj-precision-oncology
favorite: false
---
# 111 种机器学习组合多队列 AUC 热图与均值条形图

![[templates/ml-111-combo-auc-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]]
- 语言：r
- 标签：机器学习、single-cell、transcriptomics
- 图型：[[chart-types/heatmap]] · [[chart-types/bar]]
- 输入接口：[[interfaces/ml-multi-cohort-auc-matrix|多算法组合跨队列 AUC 基准矩阵表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

展示多达百余种机器学习特征选择与分类/预后算法组合在多队列（如 Train / Test / External Batch / External Frozen / Nested OOF）上的完整 AUC 热图矩阵，右侧严格行对齐平均 AUC 水平条形图；色标完整覆盖 `[0.25, 1.00]` 并在色条上方标明 `0.50*` 随机基线，深蓝低值格与深红高值格自动切换纯白文字色。对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7B 风格。

## 不适用

单模型连续预测值散点回归请使用 `pred-density-scatter`；单队列 ROC 曲线比较请使用 `fy-multipanelroc`。

## 知识关联检查

2026-11-27：归属主方法 [[methods/regression-resampling-evaluation]]，占用空白新槽位 `(regression-resampling-evaluation, heatmap)`，设为 `style_tier: default`；真实示例数据取自 PMC13788201 `fig07_111_models_auc.tsv`（17.5 KB，全部 111 种算法组合零裁剪）。

## 数据要求

### models_auc（ml_111_auc.csv）：多算法机器学习组合在多队列（Train/Test/Meta(B)/Meta(F)/OOF）的 AUC 评估矩阵与排序均值表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| model | str | 机器学习算法组合名称 |
| auc_train | float | 训练集 AUC |
| auc_tcga_test | float | 内部测试集 AUC |
| auc_meta_batch_combat_unlabeled | float | 外部批处理队列 AUC |
| auc_meta_frozen_single_sample | float | 外部冻结单样本队列 AUC |
| auc_nested_oof | float | 嵌套交叉验证折外 OOF AUC |
| auc_mean_train_test_meta_batch | float | 模型排序用综合平均 AUC |

### 可覆盖的 style

- `title`：`"111 ML Model Combinations · Multi-Cohort AUC Heatmap & Mean Barplot"`
- `width_in`：`6.4`
- `height_in`：`13.6`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
