---
type: template
id: rmda-dual-axis-dca
title: rmda双底轴临床决策曲线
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
- multi-omics
chart_types:
- decision-curve
keywords:
- DCA
- decision-curve
- rmda
- cost-benefit-axis
- net-benefit
- 铁律7
favorite: false
---
# rmda双底轴临床决策曲线

![[templates/rmda-dual-axis-dca/preview.png]]

<!-- facts:start -->
- 来源：[[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]]
- 语言：r
- 标签：机器学习、multi-omics
- 图型：[[chart-types/decision-curve]]
- 输入接口：[[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

基于原生 `rmda::plot_decision_curve` + `rmda:::Add_CostBenefit_Axis` 渲染多模型标准化临床决策曲线（DCA），完整呈现 6 档 Cost:Benefit Ratio 次底轴，显式消费 `curve_role`（`model|treat_all|treat_none`）并自动向下延展 Y 轴覆盖负净获益尾部，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 7E 铁律 7 标杆画风。

## 不适用

不适用于纯排序区分度评价（请使用 ROC/PR 模板）或校准度评价（请使用 `ml-decile-calibration-curve`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/binary-ml-benchmark]]，填补空白槽位 `(binary-ml-benchmark, decision-curve)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/binary-ml-predictions]]；真实小样本取自 PMC13788201 `fig07_top5_roc_pr_dca_cal_thresh.tsv`。

## 数据要求

### predictions（binary-ml-predictions.csv）：多模型 DCA 净获益曲线标准表（curve_type='dca', curve_role in {model, treat_all, treat_none}, x_val, y_val） [[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| patient_id | str | 可选 | 患者或独立样本唯一标识（样本级主表使用） |
| cohort | str | 必需 | 评估队列名称（如 TCGA_Train、TCGA_Test、Meta_PTC） |
| eval_track | str | 必需 | 外部评估口径（frozen 冻结训练集参数与阈值 | exploratory_batch 探索性批次校正） |
| model_id | str | 必需 | 模型或特征选择×分类器组合名称 |
| positive_class | str | 可选 | 明确声明的阳性事件标签（如 pN1），配合锁定方向防止 ROC 翻转 |
| y_true | int | 可选 | 真实二分类结局（0 阴性 / 1 阳性；样本级主表使用） |
| y_prob | float | 可选 | 模型输出的阳性类预测概率，范围 [0, 1]（样本级主表使用） |
| threshold | float | 可选 | 二分类决策概率阈值（通常取训练集锁定阈值） |
| threshold_source | str | 可选 | 阈值来源标识（train_youden_frozen | exploratory） |
| curve_type | str | 可选 | 预计算曲线类型（roc | pr | dca | threshold | calibration；无逐样本概率的 Top-N 曲线视图使用） |
| curve_role | str | 可选 | 曲线角色（model 模型曲线 | treat_all 全干预基准 | treat_none 不干预基准；对应源表 curve_type 列） |
| x_val | float | 可选 | 预计算曲线横坐标值（FPR / Recall / High Risk Threshold / Predicted Prob 等） |
| y_val | float | 可选 | 预计算曲线纵坐标值（TPR / Precision / Standardized Net Benefit / Observed Risk 等） |
| metric_name | str | 可选 | 阈值权衡或分面指标名（Sensitivity / Specificity / PPV / NPV 等） |
| metric_value | float | 可选 | 对应曲线汇总指标值（AUROC / AUPRC / 分箱观察率等） |
| bin_id | int | 可选 | 校准曲线分箱序号（如十等分 1..10） |

### 可覆盖的 style

- `width`：`4.2`
- `height`：`4.1`
- `dpi`：`300`
- `title`：`""`
- `cohort`：`""`
- `palette`：`["#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2"]`
- `standardize`：`true`
- `ylim_min`：`-999`
- `font_size`：`10.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
