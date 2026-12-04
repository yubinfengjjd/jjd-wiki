---
type: interface
slug: gene-risk-glm-screen-table
title: 逐基因二项式 GLM 风险筛查与 EPV/分离审计表
columns:
  gene:
    type: str
    description: 候选基因/特征标识（每行一个基因）
    required: true
  n_fitted:
    type: int
    description: 实际纳入 glm 拟合的完整样本数（来自 model.frame）
    required: true
  n_ctrl_fitted:
    type: int
    description: 实际拟合对照组样本数（y=0）
    required: true
  n_case_fitted:
    type: int
    description: 实际拟合病例组样本数（y=1）
    required: true
  df_predictors:
    type: int
    description: 预测变量自由度（单因素模型为 1）
    required: true
  epv_fitted:
    type: float
    description: 精确拟合每变量事件数 min(n_ctrl_fitted, n_case_fitted) / df_predictors
    required: true
  estimate:
    type: float
    description: Logistic 回归 log-OR 斜率估计值
    required: false
  se:
    type: float
    description: 斜率标准误
    required: false
  p_value:
    type: float
    description: Wald 检验原始 P 值
    required: false
  fdr_bh:
    type: float
    description: 仅对 retained_valid 基因集执行的 BH-FDR 校正 P 值
    required: false
  separation_type:
    type: str
    description: 分离与退化判定（none / zero_variance / complete_separation / quasi_complete_separation
      / numerical_instability / insufficient_n）
    required: true
  disposition:
    type: str
    description: 确定性分流处置（retained_valid / excluded_* / flagged_*）
    required: true
---
# 逐基因二项式 GLM 风险筛查与 EPV/分离审计表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| gene | str | 必需 | 候选基因/特征标识（每行一个基因） |
| n_fitted | int | 必需 | 实际纳入 glm 拟合的完整样本数（来自 model.frame） |
| n_ctrl_fitted | int | 必需 | 实际拟合对照组样本数（y=0） |
| n_case_fitted | int | 必需 | 实际拟合病例组样本数（y=1） |
| df_predictors | int | 必需 | 预测变量自由度（单因素模型为 1） |
| epv_fitted | float | 必需 | 精确拟合每变量事件数 min(n_ctrl_fitted, n_case_fitted) / df_predictors |
| estimate | float | 可选 | Logistic 回归 log-OR 斜率估计值 |
| se | float | 可选 | 斜率标准误 |
| p_value | float | 可选 | Wald 检验原始 P 值 |
| fdr_bh | float | 可选 | 仅对 retained_valid 基因集执行的 BH-FDR 校正 P 值 |
| separation_type | str | 必需 | 分离与退化判定（none / zero_variance / complete_separation / quasi_complete_separation / numerical_instability / insufficient_n） |
| disposition | str | 必需 | 确定性分流处置（retained_valid / excluded_* / flagged_*） |

- 产出方法：无
- 读取方法：无
- 使用的模板：无
<!-- facts:end -->

## 含义

一行代表一个候选基因在病例-对照队列中的单因素二项式 Logistic GLM 风险筛查结果（由 `binomial-glm-epv-separation-screen` 输出），明确区分逐基因效应筛选表与逐样本模型预测表 `binary-ml-predictions`；完整记录实际拟合 `model.frame` 样本量、精确 `epv_fitted`、1D 分离类型及处置标记，被标记分离或零方差的特征严禁进入显著风险基因集合。

<!-- user:start -->
<!-- user:end -->
