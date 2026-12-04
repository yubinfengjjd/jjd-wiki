---
type: scenario
id: model-explanation
title: 模型解释与特征重要性
picks:
- id: templates/shap-beeswarm
  note: SHAP 蜂群图（L2）
- id: templates/shap-importance-bar
  note: SHAP 条形图（L2）
- id: methods/shap-explanation
  note: SHAP 模型解释方法页
- id: methods/binary-ml-benchmark
  note: 多算法组合预后模型比较（重）
tags:
- model-explanation-shap
- machine-learning
keywords:
- SHAP
- 特征重要性
- 模型解释
- 机器学习
- 随机森林
- XGBoost
- Boruta
summary: 机器学习模型的特征重要性与 SHAP 解释图，以及特征筛选。
steps:
- id: leakage-free-benchmark
  step: 1
  title: 折内防泄漏特征筛选与多算法重采样基准评估
  method_id: regression-resampling-evaluation
  when: 训练并比较多种机器学习回归/分类模型组合，量化折外预测误差与泛化稳定性时
  inputs:
  - regression-predictions
  outputs:
  - regression-fold-metrics
  interface: regression-fold-metrics
  preconditions:
  - 所有标准化、缺失值填补、去批次、特征筛选与超参数调优必须严格限定在训练折内（嵌套交叉验证），严禁划分前对全量数据做特征筛选或缩放导致数据泄漏
  - 多算法组合搜索（如 101/111 组合）不可仅凭内部验证最高分宣称泛化性能，必须保留锁定测试集或独立外部队列一次性评估
  - 二分类基准须改用 methods/binary-ml-benchmark，强制锁定阳性类与 roc_direction="<" 防 AUC 翻转，并严格区分
    frozen 与 exploratory_batch 外部评估轨
  templates:
  - methods/binary-ml-benchmark
  - methods/regression-resampling-evaluation
  - templates/ml-111-combo-auc-heatmap
  - templates/resampling-metric-box
  - templates/pred-density-scatter
  next_steps:
  - shap-global-importance
- id: shap-global-importance
  step: 2
  title: SHAP 全局特征重要性与占比拆解
  method_id: shap-explanation
  when: 模型冻结后，量化各特征对预测结果的平均绝对边际贡献并排序展示时
  inputs:
  - model-prediction-shap
  outputs:
  - shap-summary
  - shap-samples
  interface: shap-summary
  preconditions:
  - SHAP 值仅刻画当前拟合模型的预测归因，不等于生物学因果效应；强共线性特征会稀释或扭曲单特征重要性，解释前须核查特征相关性矩阵
  templates:
  - methods/shap-explanation
  - templates/shap-importance-bar
  - templates/shap-radial-bar
  next_steps:
  - shap-direction-beeswarm
- id: shap-direction-beeswarm
  step: 3
  title: 个体层面 SHAP 蜂群方向与非线性效应解读
  method_id: shap-explanation
  when: 需要检查每个特征取值高低如何正向或负向推动个体预测风险以及样本间异质性时
  inputs:
  - model-prediction-shap
  outputs:
  - shap-samples
  interface: shap-samples
  preconditions:
  - SHAP 解释所用的背景集（background dataset）与待解释验证集必须遵守训练/验证隔离边界，防止过拟合训练集噪声主导可解释性结论
  templates:
  - methods/shap-explanation
  - templates/shap-beeswarm
  next_steps: []
---
# 模型解释与特征重要性

## 什么时候用

- 已训练好模型，要展示全局或个体层面的特征贡献。
- 要比较多种算法或做特征筛选。

## 首选组合

首选按常用顺序排列；`find` 命中本场景时这些条目排在前面。

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[templates/shap-beeswarm|SHAP 蜂群图]] | L2 | ready · 可用 | SHAP 蜂群图（L2） |
| [[templates/shap-importance-bar|SHAP 条形图（含环形 inset）]] | L2 | ready · 可用 | SHAP 条形图（L2） |
| [[methods/shap-explanation|基于 SHAP 的模型解释]] | L2 | ready · 可用 | SHAP 模型解释方法页 |
| [[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]] | L2 | ready · 可用 | 多算法组合预后模型比较（重） |
<!-- facts:end -->

## 注意

- SHAP 值来自模型，不等于因果效应。
- 特征筛选与模型评价应在独立数据上验证。

<!-- figureya-selection:start -->
## 样式筛选记录

2026-11-02 按作者的 FigureYa 样式筛选更新当前首选展示：原 5 项，当前展示 3 项。

被移除项退出当前首选表；原 `picks` 关系保留用于恢复和溯源，不能据历史关系重新推荐已移除样式。
<!-- figureya-selection:end -->

## 作者备注

<!-- user:start -->
<!-- user:end -->
