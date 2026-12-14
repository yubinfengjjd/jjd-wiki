---
type: interface
slug: dl-epoch-metrics-table
title: 深度学习训练与验证轮次指标表
columns:
  epoch:
    type: int
    description: 训练迭代轮次编号（正整数且表内唯一）
    required: true
  train_loss:
    type: float
    description: 训练集该轮平均损失值（有限非负或有限实数）
    required: true
  validation_loss:
    type: float
    description: 验证集该轮平均损失值（有限实数；严禁混入独立测试集指标）
    required: true
  train_accuracy:
    type: float
    description: 训练集准确率（统一使用 [0, 1] 比例或 [0, 100] 百分比，两列须口径一致）
    required: true
  validation_accuracy:
    type: float
    description: 验证集准确率（与 train_accuracy 同口径）
    required: true
---
# 深度学习训练与验证轮次指标表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| epoch | int | 必需 | 训练迭代轮次编号（正整数且表内唯一） |
| train_loss | float | 必需 | 训练集该轮平均损失值（有限非负或有限实数） |
| validation_loss | float | 必需 | 验证集该轮平均损失值（有限实数；严禁混入独立测试集指标） |
| train_accuracy | float | 必需 | 训练集准确率（统一使用 [0, 1] 比例或 [0, 100] 百分比，两列须口径一致） |
| validation_accuracy | float | 必需 | 验证集准确率（与 train_accuracy 同口径） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/dl-epoch-loss-accuracy-curves|深度学习损失与准确率双联学习曲线图]]
<!-- facts:end -->

## 含义

一行代表深度神经网络训练过程中一个 Epoch 的训练集与验证集损失及准确率监控日志。严格要求 `validation_*` 仅来自训练内划分验证集，不得将外部留出测试集伪装为验证曲线；两列准确率必须同为 `[0, 1]` 比例或同为 `[0, 100]` 百分比（严禁混用）。文件名固定为 `dl-epoch-metrics-table.csv`。

<!-- user:start -->
<!-- user:end -->
