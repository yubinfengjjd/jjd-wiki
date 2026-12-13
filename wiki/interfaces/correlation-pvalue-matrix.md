---
type: interface
slug: correlation-pvalue-matrix
title: 相关系数与检验概率长表
columns:
  row:
    type: str
    required: true
    description: 行特征唯一名称
  column:
    type: str
    required: true
    description: 列特征唯一名称
  correlation:
    type: float
    required: true
    description: 预计算相关系数，范围为 [-1,1]
  p_value:
    type: float
    required: true
    description: 同一配对与同一检验的原始 P 值
  p_adj:
    type: float
    required: false
    description: 同一预声明检验族的校正 P 值
  row_order:
    type: int
    required: false
    description: 行名称到顺序的唯一映射
  column_order:
    type: int
    required: false
    description: 列名称到顺序的唯一映射
---
# 相关系数与检验概率长表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| row | str | 必需 | 行特征唯一名称 |
| column | str | 必需 | 列特征唯一名称 |
| correlation | float | 必需 | 预计算相关系数，范围为 [-1,1] |
| p_value | float | 必需 | 同一配对与同一检验的原始 P 值 |
| p_adj | float | 可选 | 同一预声明检验族的校正 P 值 |
| row_order | int | 可选 | 行名称到顺序的唯一映射 |
| column_order | int | 可选 | 列名称到顺序的唯一映射 |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/split-diagonal-cor-pval-heatmap|相关系数与检验概率分格热图]]
- 经模板关联的方法（经读取该接口的模板；不是 direct，按方法页准备数据）：[[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]（adaptable）
<!-- facts:end -->

## 含义

用 correlation-pvalue-matrix.csv 承载完整的行特征与列特征配对。上游需记录独立观测单位、相关方法、原始 P 值及校正范围。图形按选择的概率列映射色标。

<!-- user:start -->
<!-- user:end -->
