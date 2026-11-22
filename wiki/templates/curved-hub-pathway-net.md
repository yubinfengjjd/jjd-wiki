---
type: template
id: curved-hub-pathway-net
title: 贝塞尔弧线枢纽基因-信号通路相关星形网络图
status: ready
layouts: []
sources:
- methods/coexpression-ppi-network
panels: []
language: python
primary_method: coexpression-ppi-network
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- transcriptomics
- single-cell
chart_types:
- network
keywords:
- hub-network
- bezier
- pathway-correlation
- NRP1
- ggraph
- PDAC
favorite: false
---
# 贝塞尔弧线枢纽基因-信号通路相关星形网络图

![[templates/curved-hub-pathway-net/preview.png]]

<!-- facts:start -->
- 来源：[[methods/coexpression-ppi-network|共表达网络（WGCNA）与分子互作网络分析]]
- 语言：python
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/network]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/coexpression-ppi-network|共表达网络（WGCNA）与分子互作网络分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：贝塞尔弧线枢纽基因-信号通路相关星形网络图，可切换为 variant 枢纽网络。；前提：计算单枢纽基因与多通路相关系数。；适配：导出 hub_pathway_edges.csv。
    - 关系证据：methods/coexpression-ppi-network.md#输出；templates/curved-hub-pathway-net/spec.json；运行证据：templates/curved-hub-pathway-net/verify/figure.png
<!-- facts:end -->

## 适用

展示单个核心基因（如 `NRP1`）与多条致癌信号通路（WNT / PI3K-AKT / TGF-β / Stemness / EMT）的弧线星形相关性网络，边宽映射 `|r|`、实/虚线与红/蓝色区分正负相关。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 6E 风格。

## 不适用

多基因大尺度共表达邻域放射网请使用同槽位默认模板 [[templates/coexpr-hub-radial-network]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/coexpression-ppi-network]]；在 `(coexpression-ppi-network, network)` 槽位设为 `style_tier: variant`，首标签对齐 `transcriptomics`。

## 数据要求

### edges（hub_pathway_edges.csv）：核心枢纽基因与目标信号通路的 Spearman 相关边表 (hub, pathway, r) （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"LMIC · NRP1 to Oncogenic Pathway Correlation Network"`
- `dpi`：`300`
- `width_in`：`5.6`
- `height_in`：`5.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
