---
type: interface
slug: consensus-cdf-table
title: 共识聚类CDF曲线表
columns:
  k:
    type: int
    description: 候选聚类簇数 K（如 2 至 6）
    required: true
  consensus_index:
    type: float
    description: 共识指数网格值（严格位于 [0, 1] 区间）
    required: true
  cdf:
    type: float
    description: 对应簇数 K 在该共识指数下的经验累积分布函数值（严格位于 [0, 1] 区间）
    required: true
  delta_area:
    type: float
    description: 相对 K-1 的 CDF 曲线下面积增量（可选，用于辅助评估簇数收敛）
    required: false
  metric_note:
    type: str
    description: 上游共识聚类算法、距离度量与重抽样次数说明（可选，仅记录不参与重算）
    required: false
---
# 共识聚类CDF曲线表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| k | int | 必需 | 候选聚类簇数 K（如 2 至 6） |
| consensus_index | float | 必需 | 共识指数网格值（严格位于 [0, 1] 区间） |
| cdf | float | 必需 | 对应簇数 K 在该共识指数下的经验累积分布函数值（严格位于 [0, 1] 区间） |
| delta_area | float | 可选 | 相对 K-1 的 CDF 曲线下面积增量（可选，用于辅助评估簇数收敛） |
| metric_note | str | 可选 | 上游共识聚类算法、距离度量与重抽样次数说明（可选，仅记录不参与重算） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/consensus-cdf-curve|共识聚类经验CDF曲线图]]
- 经模板关联的方法（经读取该接口的模板；不是 direct，按方法页准备数据）：[[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（adaptable）
<!-- facts:end -->

## 含义

行单位是「一个候选聚类簇数 $K$ × 一个共识指数网格点」：用于承载 `ConsensusClusterPlus` 等重抽样共识聚类方法在各候选 $K$（通常 $K = 2 \dots 6$）下预先计算好的经验累积分布函数（Empirical CDF）曲线。`consensus_index` 与 `cdf` 均须严格位于 `[0, 1]` 闭区间内，按 `(k, consensus_index)` 单调非减排列，不得存在缺失或非有限值。可选列 `delta_area` 记录相对 $K-1$ 的 CDF 曲线下面积增量，`metric_note` 记录上游距离度量、聚类算法与重抽样次数。模板仅负责多 $K$ 曲线的视觉对比绘制，严禁在绘图阶段重跑共识聚类或篡改重抽样概率。文件名固定为 `consensus-cdf-table.csv`。

<!-- user:start -->
<!-- user:end -->
