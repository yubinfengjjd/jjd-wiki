---
type: interface
slug: fuzzy-cluster-centers-table
title: 模糊聚类各簇质心曲线汇总表
columns:
  cluster:
    type: str
    description: 模糊聚类簇编号或标签（与轨迹表 cluster 对应）
    required: true
  timepoint:
    type: str
    description: 有序时间点或细胞状态标签
    required: true
  time_order:
    type: int
    description: 时间点或状态严格递增整数序号（从 1 起）
    required: true
  center_value:
    type: float
    description: 上游模糊聚类算法导出的聚类质心标准化值（有限数值）
    required: true
  cluster_size:
    type: int
    description: 可选上游完整聚类簇成员总数（正整数，用于分面标题真实标注）
    required: false
---
# 模糊聚类各簇质心曲线汇总表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cluster | str | 必需 | 模糊聚类簇编号或标签（与轨迹表 cluster 对应） |
| timepoint | str | 必需 | 有序时间点或细胞状态标签 |
| time_order | int | 必需 | 时间点或状态严格递增整数序号（从 1 起） |
| center_value | float | 必需 | 上游模糊聚类算法导出的聚类质心标准化值（有限数值） |
| cluster_size | int | 可选 | 可选上游完整聚类簇成员总数（正整数，用于分面标题真实标注） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/mfuzz-fuzzy-cluster-trends|模糊聚类时序表达趋势折线网格图]]
<!-- facts:end -->

## 含义

一行代表一个模糊聚类簇在某一时间点上的预计算质心坐标（如 `Mfuzz` `cl$centers`），作为 `fuzzy-cluster-trend-table` 的可选配套质心表传入，确保即使成员轨迹做了代表性抽样展示，质心折线仍严格反映完整聚类质心而不被抽样偏移。联合键 `(cluster, timepoint)` 必须唯一。文件名固定为 `fuzzy-cluster-centers-table.csv`。

<!-- user:start -->
<!-- user:end -->
