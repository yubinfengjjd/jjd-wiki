---
type: interface
slug: irgsea-rra-summary-table
title: 多方法 RRA 双向通路显著性汇总表
columns:
  pathway:
    type: str
    description: 通路、Hallmark 或基因集名称
    required: true
  cluster:
    type: str
    description: 细胞亚群、轨迹状态或分组名称
    required: true
  direction:
    type: str
    description: 双向富集检验方向（up 或 down）
    required: true
  status:
    type: str
    description: 显式检验状态（significant、nonsignificant 或 untested），严禁将未检验折叠为不显著
    required: true
  rra_pvalue:
    type: float
    description: RRA 聚合原始 P 值（[0, 1]，untested 行允许为 NA）
    required: false
  rra_padj:
    type: float
    description: 多重检验校正后 RRA P 值（BH，[0, 1]，untested 行允许为 NA）
    required: false
  n_methods_direction:
    type: int
    description: 在该方向上支持检验的打分算法个数（非负整数）
    required: false
  cluster_order:
    type: int
    description: 可选亚群列显示顺序（正整数，从 1 起）
    required: false
  pathway_order:
    type: int
    description: 可选通路行显示顺序（正整数，从 1 起）
    required: false
---
# 多方法 RRA 双向通路显著性汇总表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| pathway | str | 必需 | 通路、Hallmark 或基因集名称 |
| cluster | str | 必需 | 细胞亚群、轨迹状态或分组名称 |
| direction | str | 必需 | 双向富集检验方向（up 或 down） |
| status | str | 必需 | 显式检验状态（significant、nonsignificant 或 untested），严禁将未检验折叠为不显著 |
| rra_pvalue | float | 可选 | RRA 聚合原始 P 值（[0, 1]，untested 行允许为 NA） |
| rra_padj | float | 可选 | 多重检验校正后 RRA P 值（BH，[0, 1]，untested 行允许为 NA） |
| n_methods_direction | int | 可选 | 在该方向上支持检验的打分算法个数（非负整数） |
| cluster_order | int | 可选 | 可选亚群列显示顺序（正整数，从 1 起） |
| pathway_order | int | 可选 | 可选通路行显示顺序（正整数，从 1 起） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/irgsea-rra-tile-heatmap|多方法 RRA 双向显著性矩形热图]]
<!-- facts:end -->

## 含义

一行代表一个 `(pathway, cluster, direction)` 组合在多算法单细胞基因集打分整合检验（如 `irGSEA::irGSEA.integrate` RRA）中的完整状态汇总。与逐细胞打分表 `pathway-score-table` 严格区分：本表显式携带 `direction ∈ {up, down}` 与 `status ∈ {significant, nonsignificant, untested}`，避免把未进入方向检验的组合静默视为不显著。联合键 `(pathway, cluster, direction)` 必须唯一。文件名固定为 `irgsea-rra-summary-table.csv`。

<!-- user:start -->
<!-- user:end -->
