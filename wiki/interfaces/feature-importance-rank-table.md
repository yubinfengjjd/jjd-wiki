---
type: interface
slug: feature-importance-rank-table
title: 高维模型特征重要性排序表
columns:
  feature:
    type: str
    description: 特征唯一名称（表内不得重复）
    required: true
  importance:
    type: float
    description: 上游模型导出的特征重要性有限数值（允许置换重要性含负值）
    required: true
  rank:
    type: int
    description: 可选降序重要性秩次（1 表示最重要，并列取最小秩次）
    required: false
  metric:
    type: str
    description: 可选真实重要性指标名称（如 MeanDecreaseAccuracy (scaled)、%IncMSE、IncNodePurity）
    required: false
---
# 高维模型特征重要性排序表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| feature | str | 必需 | 特征唯一名称（表内不得重复） |
| importance | float | 必需 | 上游模型导出的特征重要性有限数值（允许置换重要性含负值） |
| rank | int | 可选 | 可选降序重要性秩次（1 表示最重要，并列取最小秩次） |
| metric | str | 可选 | 可选真实重要性指标名称（如 MeanDecreaseAccuracy (scaled)、%IncMSE、IncNodePurity） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/rf-feature-importance-spectrum|高维特征重要性升序全谱条图]]
<!-- facts:end -->

## 含义

一行代表一个候选特征在机器学习模型（如随机森林、梯度提升树等）中的全局重要性得分。`importance` 允许含负值（例如随机森林置换 `MeanDecreaseAccuracy`），绘图模板须严格呈现 `y = 0` 基线并以真实 `metric` 名称标注纵轴，禁止把一种指标错标为另一种指标。文件名固定为 `feature-importance-rank-table.csv`。

<!-- user:start -->
<!-- user:end -->
