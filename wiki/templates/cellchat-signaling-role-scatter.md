---
type: template
id: cellchat-signaling-role-scatter
title: CellChat 信号通路发送-接收强度二维角色散点图
status: ready
layouts: []
sources:
- methods/cell-cell-communication
panels: []
language: r
primary_method: cell-cell-communication
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- scatter
keywords:
- cellchat
- signaling-role
- outgoing
- incoming
- scatter
- ggrepel
favorite: false
---
# CellChat 信号通路发送-接收强度二维角色散点图

![[templates/cellchat-signaling-role-scatter/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/scatter]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

将 CellChat 指定信号通路（如 CD86、ANXA1 等）的各细胞亚群发出强度（Outgoing）与接收强度（Incoming）绘制为二维散点图，结合无遮挡 `ggrepel` 标签快速区分核心发送者与接收者。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 7D 风格。

## 不适用

需要展示全细胞对的配体-受体明细或圆环通讯拓扑时，改用 [[templates/cellchat-bubble-highlight-grid]] 或 [[templates/cellchat-signaling-ring]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-cell-communication]]，槽位 `(cell-cell-communication, scatter)` 设为 `style_tier: default`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### roles（cellchat_signaling_roles.csv）：CellChat 特定通路各细胞亚群发送/接收信号强度表（pathway, cell_type, outgoing_strength, incoming_strength） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
