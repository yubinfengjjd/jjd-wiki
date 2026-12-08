---
type: interface
slug: perturbation-benchmark-score-table
title: 虚拟细胞扰动模型基准评测表
columns:
  model_name:
    type: str
    description: 被评测虚拟细胞模型或强制简单基线名称（含 ctrl_mean、dataset_mean、linear_additive）
    required: true
  model_category:
    type: str
    description: 模型归类（baseline_null、baseline_linear、grn_mechanistic、gnn_perturbation、foundation_model
      或 generative_flow）
    required: true
  dataset_id:
    type: str
    description: 评测数据集或交叉验证折标识
    required: true
  split_regime:
    type: str
    description: 泛化测试划分情景（seen_cell_unseen_pert、unseen_cell_seen_pert、unseen_combo
      或 in_distribution）
    required: true
  perturbation:
    type: str
    description: 单条扰动标识或全局宏平均汇总标识（ALL_MACRO_MEAN）
    required: true
  metric_name:
    type: str
    description: 评测指标名称（如 pearson_delta_ctrl、pearson_delta_systema、mse_top20_de、direction_acc_top20、edistance、mmd_rbf、pds_discrimination、de_f1_overlap）
    required: true
  reference_frame:
    type: str
    description: 评估参考坐标系（ctrl_mean、systema_pert_mean、raw_expression 或 distribution）
    required: true
  metric_value:
    type: float
    description: 该模型在指定情景与指标上的实测数值
    required: true
  baseline_delta:
    type: float
    description: 相对同情景强制简单基线的净提升量（按 higher_is_better 折算为正优负劣）
    required: false
  higher_is_better:
    type: str
    description: 指标方向标识（true 表示越大越好，如 Pearson/PDS/F1；false 表示越小越好，如 MSE/E-distance/MMD）
    required: true
  n_genes_eval:
    type: int
    description: 参与该指标计算的有效评估基因数（如全基因或 Top-20 差异基因）
    required: true
---
# 虚拟细胞扰动模型基准评测表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| model_name | str | 必需 | 被评测虚拟细胞模型或强制简单基线名称（含 ctrl_mean、dataset_mean、linear_additive） |
| model_category | str | 必需 | 模型归类（baseline_null、baseline_linear、grn_mechanistic、gnn_perturbation、foundation_model 或 generative_flow） |
| dataset_id | str | 必需 | 评测数据集或交叉验证折标识 |
| split_regime | str | 必需 | 泛化测试划分情景（seen_cell_unseen_pert、unseen_cell_seen_pert、unseen_combo 或 in_distribution） |
| perturbation | str | 必需 | 单条扰动标识或全局宏平均汇总标识（ALL_MACRO_MEAN） |
| metric_name | str | 必需 | 评测指标名称（如 pearson_delta_ctrl、pearson_delta_systema、mse_top20_de、direction_acc_top20、edistance、mmd_rbf、pds_discrimination、de_f1_overlap） |
| reference_frame | str | 必需 | 评估参考坐标系（ctrl_mean、systema_pert_mean、raw_expression 或 distribution） |
| metric_value | float | 必需 | 该模型在指定情景与指标上的实测数值 |
| baseline_delta | float | 可选 | 相对同情景强制简单基线的净提升量（按 higher_is_better 折算为正优负劣） |
| higher_is_better | str | 必需 | 指标方向标识（true 表示越大越好，如 Pearson/PDS/F1；false 表示越小越好，如 MSE/E-distance/MMD） |
| n_genes_eval | int | 必需 | 参与该指标计算的有效评估基因数（如全基因或 Top-20 差异基因） |

- 产出方法：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]
- 读取方法：无
- 使用的模板：[[templates/perturbation-benchmark-systema-heatmap|虚拟细胞扰动模型去偏移综合评测热图与基线红线图]]
<!-- facts:end -->

## 含义

一行代表某一虚拟细胞扰动模型或强制简单基线（`model_name`）在特定数据集（`dataset_id`）与泛化划分（`split_regime`）下，针对单条扰动或宏平均（`perturbation`）在指定参考坐标系（`reference_frame`）下测得的单指标性能分值（`metric_value`）。该接口由 `perturbation-benchmark-eval` 产出，核心贯彻 `Systema`（*Nat Biotechnol* 2025）去系统偏移评估原则与 `cell-eval` / `scPerturBench` 6 维指标体系：必须同表并列报告 `ctrl_mean`、`dataset_mean`（`pert_mean`）与 `linear_additive` 简单基线，严禁在未扣除全局扰动平均偏移（`systema_pert_mean`）的情况下仅凭高 `pearson_delta_ctrl` 宣称复杂模型有效。

<!-- user:start -->
<!-- user:end -->
