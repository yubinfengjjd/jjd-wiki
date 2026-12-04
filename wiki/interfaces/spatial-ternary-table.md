---
type: interface
slug: spatial-ternary-table
title: 空间转录组三元组成表
columns:
  slice_id:
    type: str
    description: 空间转录组组织切片唯一标识
    required: true
  spot_id:
    type: str
    description: 切片内 Spot 条形码标识；(slice_id, spot_id) 联合键必须唯一
    required: true
  axis_a:
    type: float
    description: 三元第一顶点非负数值（如通路/细胞类型 A 权重或得分，>=0）
    required: true
  axis_b:
    type: float
    description: 三元第二顶点非负数值（如通路/细胞类型 B 权重或得分，>=0）
    required: true
  axis_c:
    type: float
    description: 三元第三顶点非负数值（如通路/细胞类型 C 权重或得分，>=0）
    required: true
  group:
    type: str
    description: Spot 级离散分组标签（用于散点着色与图例）
    required: true
---
# 空间转录组三元组成表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| slice_id | str | 必需 | 空间转录组组织切片唯一标识 |
| spot_id | str | 必需 | 切片内 Spot 条形码标识；(slice_id, spot_id) 联合键必须唯一 |
| axis_a | float | 必需 | 三元第一顶点非负数值（如通路/细胞类型 A 权重或得分，>=0） |
| axis_b | float | 必需 | 三元第二顶点非负数值（如通路/细胞类型 B 权重或得分，>=0） |
| axis_c | float | 必需 | 三元第三顶点非负数值（如通路/细胞类型 C 权重或得分，>=0） |
| group | str | 必需 | Spot 级离散分组标签（用于散点着色与图例） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/ggtern-gradient-spatial-ternary|三色渐变背景空间比例三元图]]
<!-- facts:end -->

## 含义

一行代表一张空间切片（`slice_id`）中的一个独立 Spot（`spot_id`）在三个互斥或互补极点（`axis_a`, `axis_b`, `axis_c`）上的非负数值及离散分组标签（`group`）。本契约强制两项前置校验：① `(slice_id, spot_id)` 联合主键唯一，严禁重复 Spot 行；② 全部观测满足 `axis_a >= 0, axis_b >= 0, axis_c >= 0` 且三轴总和 `axis_a + axis_b + axis_c > 0`（零总量行必须在上游清理或拦截报错，不得静默丢弃或除零产生 NaN）。与 `spatial-spot-feature-table`（`x/y/feature/value` 空间长表）严格解耦，专用于重心坐标三元图（`ggtern`）渲染。文件名固定为 `spatial-ternary-table.csv`。

<!-- user:start -->
<!-- user:end -->
