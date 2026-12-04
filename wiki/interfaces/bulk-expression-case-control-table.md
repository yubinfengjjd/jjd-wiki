---
type: interface
slug: bulk-expression-case-control-table
title: 样本键对齐 Bulk 表达矩阵与二元病例对照表
columns:
  sample_id:
    type: str
    description: 独立 Bulk 样本唯一键（与表达矩阵列名严格一一对应）
    required: true
  outcome01:
    type: int
    description: 严格二元病例/对照结局标签（仅允许精确 0 或 1，拒绝小数或非二元值）
    required: true
  gene:
    type: str
    description: 基因/特征标识（行键，可按候选基因清单筛选）
    required: true
  expression:
    type: float
    description: 已归一化的 Bulk 基因表达数值
    required: true
---
# 样本键对齐 Bulk 表达矩阵与二元病例对照表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sample_id | str | 必需 | 独立 Bulk 样本唯一键（与表达矩阵列名严格一一对应） |
| outcome01 | int | 必需 | 严格二元病例/对照结局标签（仅允许精确 0 或 1，拒绝小数或非二元值） |
| gene | str | 必需 | 基因/特征标识（行键，可按候选基因清单筛选） |
| expression | float | 必需 | 已归一化的 Bulk 基因表达数值 |

- 产出方法：无
- 读取方法：无
- 使用的模板：无
<!-- facts:end -->

## 含义

面向病例-对照批量二项式 GLM 风险基因筛查的输入契约：包含带唯一 `sample_id` 列键的 Bulk 基因×样本表达矩阵及按同 `sample_id` 精确对齐的二元病例/对照结局表（`outcome01` 仅允许精确 `{0, 1}` 数值，严禁小数截断或按行序错配）。

<!-- user:start -->
<!-- user:end -->
