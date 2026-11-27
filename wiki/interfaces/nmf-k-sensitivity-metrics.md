---
type: interface
slug: nmf-k-sensitivity-metrics
title: GeneNMF 元程序数量（nMP）多指标敏感性评估表
columns:
  k_nmp:
    type: int
    description: 候选共识元程序数量 K（如 nMP = 4..12）
    required: true
  mp_id:
    type: str
    description: 该 K 设置下的具体共识元程序编号（如 MP1..MP8），保证 k_nmp × metaprogram 细粒度
    required: true
  metric:
    type: str
    description: 评估指标名（sample_coverage | silhouette | within_similarity | n_consensus_genes
      | n_constituent_programs）
    required: true
  value:
    type: float
    description: 该元程序在对应评估指标上的实测数值
    required: true
  unit:
    type: str
    description: 指标量纲或单位（如 proportion、cosine_similarity、count）
    required: false
---
# GeneNMF 元程序数量（nMP）多指标敏感性评估表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| k_nmp | int | 必需 | 候选共识元程序数量 K（如 nMP = 4..12） |
| mp_id | str | 必需 | 该 K 设置下的具体共识元程序编号（如 MP1..MP8），保证 k_nmp × metaprogram 细粒度 |
| metric | str | 必需 | 评估指标名（sample_coverage | silhouette | within_similarity | n_consensus_genes | n_constituent_programs） |
| value | float | 必需 | 该元程序在对应评估指标上的实测数值 |
| unit | str | 可选 | 指标量纲或单位（如 proportion、cosine_similarity、count） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/nmf-metaprogram-sensitivity|GeneNMF 共识元程序数量（nMP）多指标敏感性趋势图]]
<!-- facts:end -->

## 含义

一行代表某一候选共识元程序数量 `k_nmp` 下单个元程序 `mp_id` 在一项质量指标 `metric` 上的实测值（严格保留 `k_nmp × metaprogram` 粒度，而非仅存跨元程序均值），从而支撑箱线图 + 散点抖动 + 中位数菱形展示，用于诊断最优 `nMP` 并防止单供体主导的假性元程序伪像。

<!-- user:start -->
<!-- user:end -->
