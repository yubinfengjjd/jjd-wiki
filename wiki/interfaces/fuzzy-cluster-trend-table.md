---
type: interface
slug: fuzzy-cluster-trend-table
title: 模糊聚类时序或状态标准化轨迹长表
columns:
  feature:
    type: str
    description: 基因、通路或特征唯一标识
    required: true
  cluster:
    type: str
    description: 模糊聚类簇编号或标签（如 1、2 或 Cluster 1）
    required: true
  timepoint:
    type: str
    description: 有序时间点或细胞轨迹状态标签
    required: true
  time_order:
    type: int
    description: 时间点或状态严格递增整数序号（从 1 起）
    required: true
  value:
    type: float
    description: 上游标准化后的表达量或通路活性值（有限数值）
    required: true
  membership:
    type: float
    description: 该特征归属当前聚类簇的模糊隶属度（[0, 1]）
    required: true
---
# 模糊聚类时序或状态标准化轨迹长表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| feature | str | 必需 | 基因、通路或特征唯一标识 |
| cluster | str | 必需 | 模糊聚类簇编号或标签（如 1、2 或 Cluster 1） |
| timepoint | str | 必需 | 有序时间点或细胞轨迹状态标签 |
| time_order | int | 必需 | 时间点或状态严格递增整数序号（从 1 起） |
| value | float | 必需 | 上游标准化后的表达量或通路活性值（有限数值） |
| membership | float | 必需 | 该特征归属当前聚类簇的模糊隶属度（[0, 1]） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/mfuzz-fuzzy-cluster-trends|模糊聚类时序表达趋势折线网格图]]
<!-- facts:end -->

## 含义

一行代表一个特征在某一有序时间点（或轨迹状态）上的标准化表达/活性值及其模糊聚类隶属度，用于承接 `Mfuzz::mfuzz` 等模糊 C 均值时序聚类结果的可视化，不在绘图层重跑聚类或标准化。每个 `(feature, timepoint)` 必须唯一，每个 `time_order` 对应唯一 `timepoint` 标签。文件名固定为 `fuzzy-cluster-trend-table.csv`。

<!-- user:start -->
<!-- user:end -->
