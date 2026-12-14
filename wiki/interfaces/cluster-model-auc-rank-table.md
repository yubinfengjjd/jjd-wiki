---
type: interface
slug: cluster-model-auc-rank-table
title: 单簇候选模型AUC逆序排名表
columns:
  model_index:
    type: str
    description: 候选模型组合唯一标识或编号
    required: true
  auc:
    type: float
    description: 该候选模型的受试者工作特征曲线下面积 AUC（[0, 1]）
    required: true
  classification:
    type: str
    description: 可选所属 GMM 簇标签（若存在则本表须仅含单个选定簇）
    required: false
  rank_within_selected_cluster:
    type: int
    description: 可选簇内按 AUC 降序排列的秩次（1 为峰值）
    required: false
  is_peak:
    type: str
    description: 可选峰值模型标识（TRUE 标示峰值候选模型）
    required: false
---
# 单簇候选模型AUC逆序排名表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| model_index | str | 必需 | 候选模型组合唯一标识或编号 |
| auc | float | 必需 | 该候选模型的受试者工作特征曲线下面积 AUC（[0, 1]） |
| classification | str | 可选 | 可选所属 GMM 簇标签（若存在则本表须仅含单个选定簇） |
| rank_within_selected_cluster | int | 可选 | 可选簇内按 AUC 降序排列的秩次（1 为峰值） |
| is_peak | str | 可选 | 可选峰值模型标识（TRUE 标示峰值候选模型） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/gmm-cluster-auc-rank-ribbon|单簇模型AUC逆序排名丝带与密度图]]
<!-- facts:end -->

## 含义

一行代表单个选定 GMM 簇内的一组候选机器学习模型及其 AUC 得分，供左侧核密度轮廓与右侧逆序排名填充面积峰值图直接消费。该排名表仅展示上游训练/交叉验证内的探索性候选分布，不构成独立外部测试集临床结论。文件名固定为 `cluster-model-auc-rank-table.csv`。

<!-- user:start -->
<!-- user:end -->
