---
type: interface
slug: shap-local-case-table
title: SHAP单样本局部特征贡献分解表
columns:
  row_id:
    type: str
    description: 被解释样本唯一标识（本表应聚焦单一或显式选定的样本）
    required: true
  feature:
    type: str
    description: 特征名称（同一 row_id 内唯一）
    required: true
  feature_value:
    type: float
    description: 该样本在该特征上的实测数值
    required: true
  shap_value:
    type: float
    description: 该特征对该样本预测输出的带符号 SHAP 增量
    required: true
  baseline:
    type: float
    description: 背景分布基准期望 E[f(x)]（同一 row_id 内全部行应一致）
    required: true
  prediction:
    type: float
    description: 可选模型最终预测输出 f(x)；存在时须满足 |baseline + sum(shap_value) - prediction|
      <= 1e-4
    required: false
---
# SHAP单样本局部特征贡献分解表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| row_id | str | 必需 | 被解释样本唯一标识（本表应聚焦单一或显式选定的样本） |
| feature | str | 必需 | 特征名称（同一 row_id 内唯一） |
| feature_value | float | 必需 | 该样本在该特征上的实测数值 |
| shap_value | float | 必需 | 该特征对该样本预测输出的带符号 SHAP 增量 |
| baseline | float | 必需 | 背景分布基准期望 E[f(x)]（同一 row_id 内全部行应一致） |
| prediction | float | 可选 | 可选模型最终预测输出 f(x)；存在时须满足 |baseline + sum(shap_value) - prediction| <= 1e-4 |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/shap-sample-force|SHAP单样本对向特征推力图]] · [[templates/shap-sample-waterfall|SHAP单样本瀑布分解图]]
<!-- facts:end -->

## 含义

一行代表单一被解释样本在某一特征上的局部 SHAP 分解项，同时供 `shap-sample-waterfall`（单样本瀑布图）与 `shap-sample-force`（单样本推力图）两套原生 `shapviz` 模板复用。必须保留该样本的全量特征（或显式汇总残余项）以保持加和性守恒 `E[f(x)] + sum(shap_value) = f(x)`；提供 `prediction` 列时模板自动校验加和误差并拒绝被截断破坏守恒的输入表。文件名固定为 `shap-local-case-table.csv`。

<!-- user:start -->
<!-- user:end -->
