---
type: interface
slug: binary-ml-predictions
title: 二分类机器学习逐样本预测与预计算评估曲线表
columns:
  patient_id:
    type: str
    description: 患者或独立样本唯一标识（样本级主表使用）
    required: false
  cohort:
    type: str
    description: 评估队列名称（如 TCGA_Train、TCGA_Test、Meta_PTC）
    required: true
  eval_track:
    type: str
    description: 外部评估口径（frozen 冻结训练集参数与阈值 | exploratory_batch 探索性批次校正）
    required: true
  model_id:
    type: str
    description: 模型或特征选择×分类器组合名称
    required: true
  positive_class:
    type: str
    description: 明确声明的阳性事件标签（如 pN1），配合锁定方向防止 ROC 翻转
    required: false
  y_true:
    type: int
    description: 真实二分类结局（0 阴性 / 1 阳性；样本级主表使用）
    required: false
  y_prob:
    type: float
    description: 模型输出的阳性类预测概率，范围 [0, 1]（样本级主表使用）
    required: false
  threshold:
    type: float
    description: 二分类决策概率阈值（通常取训练集锁定阈值）
    required: false
  threshold_source:
    type: str
    description: 阈值来源标识（train_youden_frozen | exploratory）
    required: false
  curve_type:
    type: str
    description: 预计算曲线类型（roc | pr | dca | threshold | calibration；无逐样本概率的 Top-N 曲线视图使用）
    required: false
  curve_role:
    type: str
    description: 曲线角色（model 模型曲线 | treat_all 全干预基准 | treat_none 不干预基准；对应源表 curve_type
      列）
    required: false
  x_val:
    type: float
    description: 预计算曲线横坐标值（FPR / Recall / High Risk Threshold / Predicted Prob 等）
    required: false
  y_val:
    type: float
    description: 预计算曲线纵坐标值（TPR / Precision / Standardized Net Benefit / Observed Risk
      等）
    required: false
  metric_name:
    type: str
    description: 阈值权衡或分面指标名（Sensitivity / Specificity / PPV / NPV 等）
    required: false
  metric_value:
    type: float
    description: 对应曲线汇总指标值（AUROC / AUPRC / 分箱观察率等）
    required: false
  bin_id:
    type: int
    description: 校准曲线分箱序号（如十等分 1..10）
    required: false
---
# 二分类机器学习逐样本预测与预计算评估曲线表

<!-- facts:start -->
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

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/ml-decile-calibration-curve|十分位校准曲线+左上框图例]] · [[templates/ml-multimodel-pr-curve|多模型PR曲线+精确AUPRC]] · [[templates/ml-multimodel-roc-panel|多模型ROC+下三角阶梯AUC]] · [[templates/ml-prob-threshold-boxplot|预测概率空心箱线+冻结阈值]] · [[templates/ml-single-roc-bootstrap-ci|单模型pROC+Bootstrap置信带]] · [[templates/ml-thick-gap-confusion-card|粗白缝4色混淆矩阵+7指标卡]] · [[templates/ml-threshold-tradeoff-facets|四指标阈值权衡白框分面图]] · [[templates/rmda-dual-axis-dca|rmda双底轴临床决策曲线]]
<!-- facts:end -->

## 含义

本接口统一承接二分类机器学习模型在训练、内部验证与独立外部验证队列上的预测评估数据，支持两种严格隔离的视图：
1. **逐样本预测主表**：一行是一个 `patient_id × cohort × eval_track × model_id` 的预测记录，须填写 `y_true`、`y_prob`、`positive_class`、`threshold` 与 `threshold_source`，直接支撑单模型 Bootstrap CI ROC、概率阈值箱线图与 2×2 混淆矩阵 7 指标卡。
2. **预计算曲线长表兼容视图**：当多模型对比基准（如 Top-5 ROC/PR/DCA/阈值权衡/十等分校准）仅留存曲线坐标而无全模型逐样本概率时使用；以 `curve_type` (`roc|pr|dca|threshold|calibration`) 区分曲线家族，并以独立字段 `curve_role` (`model|treat_all|treat_none`) 区分模型曲线与 DCA 基准线（例如源表 `fig07_top5_roc_pr_dca_cal_thresh.tsv` 中 `curve` 列 `ROC/PR/DCA/THR/CAL` 映射至 `curve_type`，`curve_type` 列 `model/treat_all/treat_none` 映射至 `curve_role`）。

严禁将 `exploratory_batch` 轨（含外部批次校正）与 `frozen` 轨（纯训练集锁定标准化参数与截断阈值）混排而不声明 `eval_track`；计算 ROC 时须显式锁定阳性类与 `direction = "<"` 防止 AUC 翻转。

<!-- user:start -->
<!-- user:end -->
