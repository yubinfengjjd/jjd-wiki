---
type: interface
slug: lime-local-explanation-table
title: LIME单样本局部线性解释权重表
columns:
  row_id:
    type: str
    description: 被解释样本唯一标识（对应 LIME 面板 Case 标题）
    required: true
  model_type:
    type: str
    description: 模型类型（classification 或 regression）
    required: true
  label:
    type: str
    description: 被解释目标类别名（分类任务必填非空，回归任务可为空或省略）
    required: false
  label_prob:
    type: float
    description: 分类模型对该样本目标类别的预测概率（[0, 1]；回归任务可选）
    required: false
  model_r2:
    type: float
    description: 局部代理线性模型解释拟合度 R^2（Explanation Fit）
    required: true
  feature:
    type: str
    description: 原始特征名
    required: true
  feature_value:
    type: float
    description: 该样本在该特征上的实测数值
    required: true
  feature_weight:
    type: float
    description: LIME 局部线性代理权重（正值为 Supports，负值为 Contradicts）
    required: true
  feature_desc:
    type: str
    description: LIME 离散化区间或规则描述文本（如 0.264 < band_11 <= 0.492）
    required: true
  model_prediction:
    type: float
    description: 可选局部代理线性模型预测值
    required: false
---
# LIME单样本局部线性解释权重表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| row_id | str | 必需 | 被解释样本唯一标识（对应 LIME 面板 Case 标题） |
| model_type | str | 必需 | 模型类型（classification 或 regression） |
| label | str | 可选 | 被解释目标类别名（分类任务必填非空，回归任务可为空或省略） |
| label_prob | float | 可选 | 分类模型对该样本目标类别的预测概率（[0, 1]；回归任务可选） |
| model_r2 | float | 必需 | 局部代理线性模型解释拟合度 R^2（Explanation Fit） |
| feature | str | 必需 | 原始特征名 |
| feature_value | float | 必需 | 该样本在该特征上的实测数值 |
| feature_weight | float | 必需 | LIME 局部线性代理权重（正值为 Supports，负值为 Contradicts） |
| feature_desc | str | 必需 | LIME 离散化区间或规则描述文本（如 0.264 < band_11 <= 0.492） |
| model_prediction | float | 可选 | 可选局部代理线性模型预测值 |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/lime-local-explanation-bars|LIME单样本双向局部权重条图]]
<!-- facts:end -->

## 含义

直接对应 R `lime::explain()` 导出的可移植长表结构，用于驱动原生 `lime::plot_features()` 绘制单样本或多样本并排双向局部权重条形图。支持正负双向权重及全单侧权重（例如某样本所有入选特征均呈负向 `Contradicts` 权重）两种情形，绘图层自动保持 `Supports`/`Contradicts` 色彩绑定不窜色并为零轴保留安全留白。文件名固定为 `lime-local-explanation-table.csv`。

<!-- user:start -->
<!-- user:end -->
