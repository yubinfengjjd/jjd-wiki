---
type: interface
slug: ml-multi-cohort-auc-matrix
title: 多算法组合跨队列 AUC 基准矩阵表
columns:
  model_id:
    type: str
    description: 完整模型组合名称（如 glmBoost + Ridge 或单分类器名）
    required: true
  feature_selector:
    type: str
    description: 上游特征筛选器名称（无筛选可填 None）
    required: false
  classifier:
    type: str
    description: 下游分类器或预后算法名称
    required: false
  cohort:
    type: str
    description: 评估队列名称（如 TCGA_Train、TCGA_Test、Meta_Batch、Meta_Frozen）
    required: true
  eval_track:
    type: str
    description: 评估口径（frozen 冻结训练集参数 | exploratory_batch 探索性批次校正 | internal_cv 内部折外）
    required: false
  positive_class:
    type: str
    description: 阳性事件标签（如 pN1）
    required: false
  roc_direction:
    type: str
    description: 显式锁定的 ROC 方向（如 "<"），防止外部队列 AUC 低于 0.50 时被静默翻转
    required: false
  auc:
    type: float
    description: 该模型组合在对应队列上的 AUROC（允许完整保留 <0.50 数值，范围 [0, 1]）
    required: true
  mean_auc:
    type: float
    description: 该模型组合在指定汇总队列集合上的平均 AUC，用于排序与右侧均值条展示
    required: false
  rank_order:
    type: int
    description: 按预设排序规则确定的模型名次（1 为最优）
    required: false
---
# 多算法组合跨队列 AUC 基准矩阵表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| model_id | str | 必需 | 完整模型组合名称（如 glmBoost + Ridge 或单分类器名） |
| feature_selector | str | 可选 | 上游特征筛选器名称（无筛选可填 None） |
| classifier | str | 可选 | 下游分类器或预后算法名称 |
| cohort | str | 必需 | 评估队列名称（如 TCGA_Train、TCGA_Test、Meta_Batch、Meta_Frozen） |
| eval_track | str | 可选 | 评估口径（frozen 冻结训练集参数 | exploratory_batch 探索性批次校正 | internal_cv 内部折外） |
| positive_class | str | 可选 | 阳性事件标签（如 pN1） |
| roc_direction | str | 可选 | 显式锁定的 ROC 方向（如 "<"），防止外部队列 AUC 低于 0.50 时被静默翻转 |
| auc | float | 必需 | 该模型组合在对应队列上的 AUROC（允许完整保留 <0.50 数值，范围 [0, 1]） |
| mean_auc | float | 可选 | 该模型组合在指定汇总队列集合上的平均 AUC，用于排序与右侧均值条展示 |
| rank_order | int | 可选 | 按预设排序规则确定的模型名次（1 为最优） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/ml-111-combo-auc-heatmap|111 种机器学习组合多队列 AUC 热图与均值条形图]]
<!-- facts:end -->

## 含义

用于承载百余种特征选择 × 分类器组合在多队列（训练、测试、独立外部验证）上的 AUROC 基准汇总表（长表或由上游转换的标准宽表），核心面向 `ml-111-combo-auc-heatmap` 等多队列 AUC 排序热图与右侧均值条。所有外部队列必须诚实保留 `< 0.50` 的真实 AUC（严禁使用 `pROC::roc(direction="auto")` 导致反相虚高），并明确区分 `frozen` 与 `exploratory_batch` 评估轨。

<!-- user:start -->
<!-- user:end -->
