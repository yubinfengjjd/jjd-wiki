---
type: template
id: misty-community-network
title: MISTy 多视图空间互作社区网络图
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: python
primary_method: spatial-transcriptomics-microenvironment
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- network
keywords:
- MISTy
- mistyR
- spatial-network
- community
- convex-hull
- Visium
favorite: false
---
# MISTy 多视图空间互作社区网络图

![[templates/misty-community-network/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/network]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

基于 `mistyR` 输出的多视图（`intra` / `juxta` / `para`）空间重要性表，构建定向加权细胞互作网络，通过贪婪模块度自动划分空间生态社区并以半透明凸包高亮。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 3B / Fig. 3F 风格。

## 不适用

不适用于展示无方向对称共表达基因网络（请改用 [[templates/coexpr-hub-radial-network]]）。示例数据取自肝转移 Visium 切片 `GSM8452857` 实跑 `mistyR` 重要性表。

## 知识关联检查

2026-11-22：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，占用新建槽位 `(spatial-transcriptomics-microenvironment, network)` 设为 `style_tier: default`。

## 数据要求

### importances（misty_importances.csv）：MISTy 多视图（intra/juxta/para）细胞类型预测重要性边表 （模板内联表结构）

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| Predictor | str | 必需 | 预测细胞类型 |
| Target | str | 必需 | 目标细胞类型 |
| Importance | float | 必需 | MISTy 重要性权重 |
| view | str | 可选 | 空间视图名（如 intra / juxta.5 / para.10） |

### 可覆盖的 style

- `title`：`"PDAC Liver Met (GSM8452857) · MISTy Paraview Community Network"`
- `view`：`"para.10"`
- `min_importance`：`0.6`
- `max_edges`：`34`
- `dpi`：`300`
- `width_in`：`6.2`
- `height_in`：`5.4`

## 使用记录

<!-- user:start -->
<!-- user:end -->
