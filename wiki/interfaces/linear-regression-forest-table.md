---
type: interface
slug: linear-regression-forest-table
title: 多变量线性回归 Beta 效应量森林表
columns:
  label:
    type: str
    description: 临床指标或协变量暴露行标签（按显示顺序排列）
    required: true
  beta:
    type: float
    description: 协变量校正线性回归回归系数 Beta 点估计（连续加性尺度，无效值 null_value 默认为 0）
    required: true
  lower:
    type: float
    description: Beta 95% 置信区间下限（满足 lower <= beta <= upper）
    required: true
  upper:
    type: float
    description: Beta 95% 置信区间上限（满足 lower <= beta <= upper）
    required: true
  p_value:
    type: float
    description: 上游线性模型原始双侧 P 值（模板不重算）
    required: true
  fdr:
    type: float
    description: 多重检验校正 FDR（BH）值（模板不重算）
    required: true
  n:
    type: int
    description: 可选模型有效样本量
    required: false
  null_value:
    type: float
    description: 可选零假设参考线数值（连续 Beta 固定默认 0.0，严禁与 OR/HR 的 1.0 混淆）
    required: false
---
# 多变量线性回归 Beta 效应量森林表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| label | str | 必需 | 临床指标或协变量暴露行标签（按显示顺序排列） |
| beta | float | 必需 | 协变量校正线性回归回归系数 Beta 点估计（连续加性尺度，无效值 null_value 默认为 0） |
| lower | float | 必需 | Beta 95% 置信区间下限（满足 lower <= beta <= upper） |
| upper | float | 必需 | Beta 95% 置信区间上限（满足 lower <= beta <= upper） |
| p_value | float | 必需 | 上游线性模型原始双侧 P 值（模板不重算） |
| fdr | float | 必需 | 多重检验校正 FDR（BH）值（模板不重算） |
| n | int | 可选 | 可选模型有效样本量 |
| null_value | float | 可选 | 可选零假设参考线数值（连续 Beta 固定默认 0.0，严禁与 OR/HR 的 1.0 混淆） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/multivar-lm-adjusted-forest|多变量线性回归Beta与FDR森林图]]
- 经模板关联的方法（经读取该接口的模板；不是 direct，按方法页准备数据）：[[methods/regression-resampling-evaluation|回归模型的重采样评估与折外预测]]（adaptable）
<!-- facts:end -->

## 含义

专用于连续型结局或连续型生物标志物的多变量线性回归（如协变量校正年龄/性别的 `lm` 模型）效应量汇总，明确以加性回归系数 `beta`、`null_value = 0.0` 及 `fdr`（BH 校正）为强契约字段，彻底与面向比值尺度（`OR/HR`, `null = 1.0`）的 `subgroup-effect-table` 隔离，防止消费端误把 `Beta = 0` 画成 `null = 1` 或把 `Beta` 误读为优势比/风险比。文件名固定为 `linear-regression-forest-table.csv`。

<!-- user:start -->
<!-- user:end -->
