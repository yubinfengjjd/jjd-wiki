---
type: interface
slug: rf-oob-error-curve-table
title: 随机森林OOB与类别误差随树数收敛表
columns:
  tree:
    type: int
    description: 决策树累计棵数（正整数且表内唯一）
    required: true
  OOB:
    type: float
    description: 总体袋外（Out-of-Bag）分类误差率（[0, 1]）
    required: true
---
# 随机森林OOB与类别误差随树数收敛表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| tree | int | 必需 | 决策树累计棵数（正整数且表内唯一） |
| OOB | float | 必需 | 总体袋外（Out-of-Bag）分类误差率（[0, 1]） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/rf-oob-error-convergence|随机森林OOB与类别误差收敛曲线图]]
<!-- facts:end -->

## 含义

直接对应 `randomForest::randomForest()` 导出的 `err.rate` 宽表结构：每行对应一棵累计树数 `tree`，包含总体袋外误差列 `OOB` 及若干额外数值列（每个类别一列，如二分类 `R`、`M` 或多分类 `C1..Ck`，均严格位于 `[0, 1]`）。绘图模板动态识别除 `tree` 外的全部误差列，不硬编码二分类类名，且严禁在绘图脚本内重训模型。文件名固定为 `rf-oob-error-curve-table.csv`。

<!-- user:start -->
<!-- user:end -->
