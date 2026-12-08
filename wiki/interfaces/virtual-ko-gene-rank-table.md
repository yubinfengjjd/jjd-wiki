---
type: interface
slug: virtual-ko-gene-rank-table
title: 虚拟敲除扰动基因排序表
columns:
  perturbation_gene:
    type: str
    description: 被虚拟敲除或扰动的靶基因符号（如 KO 目标基因）
    required: true
  gene:
    type: str
    description: 受影响的下游响应基因符号
    required: true
  distance:
    type: float
    description: 扰动前后网络流形对齐或潜在表征空间距离（如 scTenifoldKnk 欧氏距离、GenKI 潜空间偏移距离）
    required: true
  z_score:
    type: float
    description: 标准化虚拟敲除扰动效应 Z 分数
    required: true
  fc:
    type: float
    description: 平方距离相对背景均值的倍比（如 scTenifoldKnk FC = distance^2 / mean(distance^2)）
    required: false
  p_value:
    type: float
    description: 原生统计检验名义 P 值（如卡方检验或置换检验）
    required: true
  p_adj:
    type: float
    description: 多重假设检验校正后的 BH FDR 显著性值
    required: true
  rank:
    type: int
    description: 按扰动效应显著性/距离降序排列的基因名次（1 为最显著受扰动基因）
    required: true
  cell_type:
    type: str
    description: 开展野生型网络构建与虚拟敲除的细胞类型或谱系背景
    required: false
  method_id:
    type: str
    description: 产出该表的虚拟细胞方法或实现分支标识
    required: false
---
# 虚拟敲除扰动基因排序表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| perturbation_gene | str | 必需 | 被虚拟敲除或扰动的靶基因符号（如 KO 目标基因） |
| gene | str | 必需 | 受影响的下游响应基因符号 |
| distance | float | 必需 | 扰动前后网络流形对齐或潜在表征空间距离（如 scTenifoldKnk 欧氏距离、GenKI 潜空间偏移距离） |
| z_score | float | 必需 | 标准化虚拟敲除扰动效应 Z 分数 |
| fc | float | 可选 | 平方距离相对背景均值的倍比（如 scTenifoldKnk FC = distance^2 / mean(distance^2)） |
| p_value | float | 必需 | 原生统计检验名义 P 值（如卡方检验或置换检验） |
| p_adj | float | 必需 | 多重假设检验校正后的 BH FDR 显著性值 |
| rank | int | 必需 | 按扰动效应显著性/距离降序排列的基因名次（1 为最显著受扰动基因） |
| cell_type | str | 可选 | 开展野生型网络构建与虚拟敲除的细胞类型或谱系背景 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

- 产出方法：[[methods/genki-vgae-knockout|野生型变分图自编码器虚拟敲除（GenKI）]] · [[methods/sctenifoldknk-virtual-knockout|野生型单细胞调控网络虚拟敲除（scTenifoldKnk）]]
- 读取方法：无
- 使用的模板：[[templates/virtual-ko-gene-rank-lollipop|野生型虚拟敲除受扰动基因排序棒棒糖与FDR双联图]]
<!-- facts:end -->

## 含义

一行代表在指定单细胞野生型上下文（`cell_type`）中对单一靶基因（`perturbation_gene`）执行虚拟敲除（in silico knockout）后，某一下游基因（`gene`）的网络拓扑或表征扰动幅度与统计显著性。`distance`、`z_score`、`p_value` 与 `p_adj` 均由上游野生型 GRN/VGAE 模型（如 `scTenifoldKnk`、`GenKI`）直接产出，下游可视化模板（虚拟敲除排名棒棒糖图、受扰动子网与通路富集组合图）仅做 Top-K 筛选与呈现，严禁在绘图脚本中重算 Z 分数或 FDR。关键科学边界：虚拟敲除距离反映野生型共表达/调控网络结构耦合度的变化，不直接等价于真实 CRISPR 敲除后的 log2FC 方向（正/负调方向需结合调控边符号或实验验证）。

<!-- user:start -->
<!-- user:end -->
