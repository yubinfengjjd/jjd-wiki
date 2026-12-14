---
type: interface
slug: gmm-model-auc-cluster-table
title: GMM候选模型组合AUC聚类坐标表
columns:
  model_index:
    type: int
    description: 候选模型组合唯一顺序编号（正整数）
    required: true
  auc:
    type: float
    description: 该候选模型的受试者工作特征曲线下面积 AUC（[0, 1]）
    required: true
  classification:
    type: str
    description: 上游高斯混合模型（mclust）分配的簇编号或簇标签
    required: true
  uncertainty:
    type: float
    description: 可选 GMM 分类不确定度（[0, 1]）
    required: false
---
# GMM候选模型组合AUC聚类坐标表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| model_index | int | 必需 | 候选模型组合唯一顺序编号（正整数） |
| auc | float | 必需 | 该候选模型的受试者工作特征曲线下面积 AUC（[0, 1]） |
| classification | str | 必需 | 上游高斯混合模型（mclust）分配的簇编号或簇标签 |
| uncertainty | float | 可选 | 可选 GMM 分类不确定度（[0, 1]） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/gmm-model-auc-cluster-scatter|GMM模型组合AUC聚类椭圆散点图]]
<!-- facts:end -->

## 含义

一行代表一个候选机器学习模型组合在 `(model_index, auc)` 二维空间中的坐标及其上游 `mclust::Mclust` 预计算聚类归属 `classification`。绘图层仅基于已冻结聚类标签绘制分组散点、簇协方差椭圆与质心，严禁在绘图脚本内重新拟合 `Mclust()`；该类展示属于探索性模型坐标聚类，不构成独立测试集或临床调参定论。文件名固定为 `gmm-model-auc-cluster-table.csv`。

<!-- user:start -->
<!-- user:end -->
