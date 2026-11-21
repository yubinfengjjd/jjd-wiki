---
type: template
id: visium-hex-celldegree
title: Visium 六边形 6-NN 空间异型连接度（CellDegree）图
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: python
primary_method: spatial-transcriptomics-microenvironment
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- spatial-map
keywords:
- Visium
- CellDegree
- 6-NN
- hexagonal
- spatial-heterogeneity
- PDAC
favorite: false
---
# Visium 六边形 6-NN 空间异型连接度（CellDegree）图

![[templates/visium-hex-celldegree/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/spatial-map]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

采用六边形蜂窝散点与 0–6 离散七级色阶渲染 10x Visium 每个 spot 在 6-最近邻中的异型细胞邻居数（`CellDegree`），精准刻画肿瘤核心（低度均质）与肿瘤–基质交互边界（高度异质）。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 3C / Fig. 3G 风格。

## 不适用

连续单基因表达或多区域特征分布请使用同槽位默认模板 [[templates/spatial-feature-grid]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]；因 `(spatial-transcriptomics-microenvironment, spatial-map)` 槽位已由 [[templates/spatial-feature-grid]] 设为 `default`，本模板严格设为 `style_tier: variant` 且首标签对齐 `single-cell`。

## 数据要求

### spots（visium_celldegree_6nn.csv）：Visium 切片 spot 坐标与 6-NN 异型邻域连接度（0–6 离散整数）表 （模板内联表结构）

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| spot_id | str | 可选 | Spot 条形码 |

### 可覆盖的 style

- `title`：`"PDAC Liver Met (GSM8452857) · 6-NN Spatial CellDegree"`
- `hex_size`：`32.0`
- `dpi`：`300`
- `width_in`：`5.8`
- `height_in`：`5.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
