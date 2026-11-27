---
type: scenario
id: clinical-prediction-survival
title: 临床预测与生存分析
picks:
- id: recipes/figureya-1survivalcurve-update
  note: 两组/多组 KM 曲线 + 风险表，最常用起点
- id: recipes/figureya-284pairwiselogrank
  note: ≥3 组时加两两 log-rank 表
- id: recipes/figureya-6rhrsv2
  note: 已算好 HR 的临床亚组森林图
- id: recipes/figureya-193risktable
  note: 训练/验证集 riskscore 多因素森林表
- id: recipes/figureya-31lasso-update
  note: LASSO Cox 筛基因、建签名
- id: recipes/figureya-141risk
  note: 风险评分分布 + 生存状态 + 签名热图
- id: recipes/figureya-30nomogram-update
  note: 列线图与校准曲线
- id: recipes/figureya-85timeroc
  note: 时间依赖 ROC
- id: recipes/figureya-138nicecalibration
  note: Logistic 诊断模型校准（不用于预后模型）
- id: recipes/figureya-33dca-update
  note: 决策曲线 / 净获益
- id: recipes/figureya-99smoothhrv2
  note: RCS 非线性 HR 曲线
- id: recipes/figureya-102multipanelroc
  note: 多变量 Logistic 训练/测试 ROC
- id: recipes/figureya-293machinelearning
  note: 多算法组合预后模型 C 指数比较（重）
- id: figureya:FigureYa186swimmerplot
  note: 治疗时间线泳道图（L0，未在 Wiki 运行）
tags:
- survival-analysis
- diagnostic-roc
keywords:
- 生存曲线
- KM
- Cox
- 森林图
- 列线图
- nomogram
- 校准
- DCA
- ROC
- timeROC
- RCS
- 风险评分
- LASSO
- 预后模型
- 临床预测
summary: 队列随访或二分类结局：生存曲线、HR 森林图、预后模型构建与评价（区分度、校准、临床获益）。
steps:
- id: km-stratification
  step: 1
  title: 生存分层与 Kaplan-Meier 曲线检验
  method_id: survival-prognosis-analysis
  when: 已有个体随访时间、事件结局与分组变量，需比较两组或多组生存差异并展示风险表时
  inputs:
  - survival-time-event-group
  outputs:
  - subgroup-effect-table
  interface: survival-time-event-group
  preconditions:
  - 结局编码（0=删失/1=事件）与随访时间单位（天/月/年）必须先核对一致，禁止混用不同单位队列
  - 检查有效事件数（建议 EPV >= 10）与分组完全分离（某组 0 事件会导致 Cox HR 估计发散）
  - ≥3 组两两 log-rank 比较必须做多重检验校正（BH/Holm），并校验比例风险假设（Schoenfeld 残差）
  templates:
  - methods/survival-prognosis-analysis
  - templates/km-survival-curve
  - templates/fy-pairwiselogrank
  - templates/km-survival-risk-grid
  next_steps:
  - cox-feature-selection
  - nonlinear-rcs-risk
- id: cox-feature-selection
  step: 2
  title: LASSO/Cox 预后变量筛选与亚组风险森林图
  method_id: survival-prognosis-analysis
  when: 需要从候选特征中筛选预后基因构建风险评分，或汇报多因素/亚组 HR 置信区间时
  inputs:
  - survival-time-event-group
  outputs:
  - candidate-biomarker-list
  - subgroup-effect-table
  interface: candidate-biomarker-list
  preconditions:
  - LASSO 变量筛选与最佳截断值（best cutoff）仅允许在训练折内拟合，严禁窥视测试集或外部验证集
  - 多因素 Cox 建模前须检查协变量共线性（VIF/相关性），防止回归系数方向反转
  templates:
  - methods/survival-prognosis-analysis
  - templates/fy-lasso
  - templates/subgroup-hazard-forest
  - templates/fy-risktable
  next_steps:
  - model-discrimination-calibration
- id: nonlinear-rcs-risk
  step: 3
  title: 连续暴露非线性风险（RCS 限制性立方样条）
  method_id: survival-prognosis-analysis
  when: 评估连续型标志物或临床指标与结局风险之间是否存在非线性剂量-反应关系时
  inputs:
  - survival-time-event-group
  outputs:
  - subgroup-effect-table
  interface: survival-time-event-group
  preconditions:
  - 连续暴露变量须检查极端离群值对样条尾部的扭曲影响，节点数（通常 3–5）须事前设定并报告非线性检验 P 值
  templates:
  - methods/survival-prognosis-analysis
  - templates/fy-smoothhrv2
  next_steps:
  - model-discrimination-calibration
- id: model-discrimination-calibration
  step: 4
  title: 模型区分度（ROC/timeROC）、校准与 DCA 临床净获益评估
  method_id: survival-prognosis-analysis
  when: 冻结临床预后或诊断模型后，综合评价列线图、时间依赖 AUC、校准度、临床净获益及多队列 Meta 合并时
  inputs:
  - survival-time-event-group
  - candidate-biomarker-list
  outputs:
  - subgroup-effect-table
  interface: subgroup-effect-table
  preconditions:
  - Logistic 二分类校准曲线（HL 检验）禁止直接套用于含删失的生存预后模型，生存模型应使用时间点 bootstrap 校准
  - 内部验证（交叉验证/bootstrap）与独立外部队列性能必须分开报告，不可仅凭训练集 AUC/C-index 宣称临床价值
  templates:
  - templates/fy-nomogram
  - templates/fy-timeroc
  - templates/fy-multipanelroc
  - templates/fy-nicecalibration
  - templates/fy-dca
  - templates/meta-forest-hr
  next_steps: []
---

# 临床预测与生存分析

## 什么时候用

- 有个体随访时间与事件，要比较组间生存或报告 HR。
- 构建并评价预后/诊断模型：变量筛选（LASSO）→ 列线图 → ROC/timeROC、校准、DCA。
- 连续暴露的非线性风险（RCS）。

## 首选组合

首选按常用顺序排列；`find` 命中本场景时这些条目排在前面。

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[recipes/figureya-1survivalcurve-update|多组 KM 生存曲线与风险表]] | L1 | ready · 运行 pass | 两组/多组 KM 曲线 + 风险表，最常用起点 |
| [[recipes/figureya-284pairwiselogrank|三组以上 KM 曲线与两两比较表]] | L1 | ready · 运行 pass | ≥3 组时加两两 log-rank 表 |
| [[recipes/figureya-6rhrsv2|临床亚组分析森林图]] | L1 | ready · 运行 pass | 已算好 HR 的临床亚组森林图 |
| [[recipes/figureya-30nomogram-update|Cox/Logistic 列线图与校准曲线]] | L1 | ready · 运行 pass | 列线图与校准曲线 |
| [[recipes/figureya-138nicecalibration|Logistic 模型校准曲线与 HL 检验]] | L1 | ready · 运行 pass | Logistic 诊断模型校准（不用于预后模型） |
| [[recipes/figureya-33dca-update|决策曲线与净获益分析]] | L1 | ready · 运行 pass | 决策曲线 / 净获益 |
| [[recipes/figureya-99smoothhrv2|限制性立方样条 HR 曲线]] | L1 | ready · 运行 pass | RCS 非线性 HR 曲线 |
<!-- facts:end -->

## 注意

- HR、OR、C 指数等统计量由上游代码计算；换数据前确认结局编码（0/1）、时间单位和参考组。
- Logistic 校准不能当预后模型校准；生存模型用 30nomogram 的 bootstrap 校准或另行确认。
- 最佳截断、多模型挑最优都有过拟合风险，正式结论需外部验证。

<!-- figureya-selection:start -->
## 样式筛选记录

2026-11-02 按作者的 FigureYa 样式筛选更新当前首选展示：原 14 项，当前展示 7 项。

被移除项退出当前首选表；原 `picks` 关系保留用于恢复和溯源，不能据历史关系重新推荐已移除样式。
<!-- figureya-selection:end -->

## 作者备注

<!-- user:start -->
<!-- user:end -->
