---
type: interface
slug: shap-dependence-long-table
title: SHAP逐样本实测特征值与贡献长表
columns:
  row_id:
    type: str
    description: 被解释样本唯一标识（同一 (row_id, feature) 组合表内唯一）
    required: true
  feature:
    type: str
    description: 特征名称
    required: true
  feature_value:
    type: float
    description: 该样本该特征的原始实测特征取值（非 0-1 归一值，用于横轴与交互色标）
    required: true
  shap_value:
    type: float
    description: 该样本该特征对模型输出的带符号 SHAP 贡献值
    required: true
---
# SHAP逐样本实测特征值与贡献长表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| row_id | str | 必需 | 被解释样本唯一标识（同一 (row_id, feature) 组合表内唯一） |
| feature | str | 必需 | 特征名称 |
| feature_value | float | 必需 | 该样本该特征的原始实测特征取值（非 0-1 归一值，用于横轴与交互色标） |
| shap_value | float | 必需 | 该样本该特征对模型输出的带符号 SHAP 贡献值 |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/shap-feature-dependence-scatter|SHAP特征依赖与交互着色散点图]]
<!-- facts:end -->

## 含义

一行代表一个 `(row_id, feature)` 的实测特征取值与带符号 SHAP 贡献值。区别于仅存 `0–1` 缩放值且缺样本键的 `shap-samples`，本接口保留唯一 `row_id` 与原始量纲 `feature_value`，使原生 `shapviz::sv_dependence()` 能将同一批样本精确还原为配对 `(S, X)` 矩阵，在真实特征尺度上绘制主特征依赖散点并按同一样本的交互特征真实取值着色。文件名固定为 `shap-dependence-long-table.csv`。

<!-- user:start -->
<!-- user:end -->
