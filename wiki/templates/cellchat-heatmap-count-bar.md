---
type: template
id: cellchat-heatmap-count-bar
title: 细胞通讯数值热图与右侧汇总条形联动图（CellPhoneDB/CellChat）
status: ready
layouts: []
sources:
- methods/cell-cell-communication
panels: []
language: python
primary_method: cell-cell-communication
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- CellPhoneDB
- CellChat
- interaction-heatmap
- row-sum-bar
- PDAC
favorite: false
---
# 细胞通讯数值热图与右侧汇总条形联动图（CellPhoneDB/CellChat）

![[templates/cellchat-heatmap-count-bar/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/cell-cell-communication|细胞通讯与配受体网络分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：接收×发送通讯数值热图联动右侧行汇总柱状图，可切换为 variant 通讯热图。；前提：完成 CellPhoneDB/CellChat 细胞对汇总。；适配：导出 comm_receiver_sender_matrix.csv。
    - 关系证据：methods/cell-cell-communication.md#输出；templates/cellchat-heatmap-count-bar/spec.json；运行证据：templates/cellchat-heatmap-count-bar/verify/figure.png
<!-- facts:end -->

## 适用

左侧以带精确数字标注的 `RdBu_r` 热图呈现接收群 × 发送群显著配受体计数或权重，右侧无缝拼接行汇总水平柱状图，一眼锁定通讯最活跃的目标亚群（如 LMIC）。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 5A 风格。

## 不适用

对称全群通讯矩阵附顶部柱图请使用同槽位默认模板 [[templates/cellchat-count-heatmap]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/cell-cell-communication]]；在 `(cell-cell-communication, heatmap)` 槽位设为 `style_tier: variant`，首标签对齐 `single-cell`。

## 数据要求

### matrix（comm_receiver_sender_matrix.csv）：Receiver × Sender 显著配受体计数或权重矩阵 （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"PDAC TME · CellPhoneDB Significant Interactions + Row Totals"`
- `dpi`：`300`
- `width_in`：`8.0`
- `height_in`：`4.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
