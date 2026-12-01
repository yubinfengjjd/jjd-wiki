---
type: template
id: visium-multislice-uniform-square-grid
title: 白底多切片等大正方框空转特征与解卷积网格图
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: r
primary_method: spatial-transcriptomics-microenvironment
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- spatial-map
keywords:
- visium
- uniform-square-frames
- iron-law-8a
- rctd-grid
- white-canvas
favorite: false
---
# 白底多切片等大正方框空转特征与解卷积网格图

![[templates/visium-multislice-uniform-square-grid/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/spatial-map]]
- 输入接口：[[interfaces/spatial-spot-feature-table|多切片空转Spot坐标与特征长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 10x Visium 多组织切片 × 多细胞类型 RCTD 解卷积或基因签名均值网格展示：严格执行铁律 8A（以对称 `square_pad_coord` + `coord_fixed(1)` + 独立列标题行保证任意纵横比切片外框宽高差 `0.00%` 且零拉伸）及铁律 8B（底右紧凑横向色带 `~0.18×` 网格宽），原生支持 `NA` 缺席灰格与有框/无框切换（源自 Cai et al., *npj Precision Oncology* 2026 Fig. 2J / 3B / 4J / 6D–G / SFig. 3A / 6A）。

## 不适用

不适用于纯黑底高稀疏单切片 SpaGene 活性热点图（请使用同槽位默认模板 `spatial-black-canvas-hotspot`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，按老板 `e1028` 决议作为 `(spatial-transcriptomics-microenvironment, spatial-map)` 槽位 `variant (gold)` 与黑底默认 `spatial-black-canvas-hotspot` 共存；绑定新建标准接口 [[interfaces/spatial-spot-feature-table]]。

## 数据要求

### spatial_spots（spatial-spot-feature-table.csv）：多切片 Visium Spot 坐标与解卷积/签名特征长表 [[interfaces/spatial-spot-feature-table|多切片空转Spot坐标与特征长表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| slice_id | str | 必需 | 空间转录组组织切片唯一标识 |
| spot_id | str | 必需 | 切片内 Spot 条形码标识 |
| x | float | 必需 | Spot 级物理/像素横坐标（同一切片内与 y 等比例，禁止拉伸） |
| y | float | 必需 | Spot 级物理/像素纵坐标（同一切片内与 x 等比例，禁止拉伸） |
| feature | str | 必需 | 基因名、特征签名名或解卷积细胞类型名（如 RCTD 权重列） |
| value | float | 必需 | Spot 级连续表达值、签名均值或 RCTD 细胞占比权重 |
| group | str | 可选 | 切片级临床/富集分组标签（如 High_ABCA8 / Low_ABCA8），可选 |
| is_joint_high | str | 可选 | Spot 级双高共定位交集标记（"true"/"false"，如单切片 Top-25% 交集），可选 |
| he_image_path | str | 可选 | 切片级 H&E 组织病理图像相对路径（与 Spot 级数值严格分离），可选 |
| he_pixel_aspect | float | 可选 | 切片级 H&E 图像真实像素宽高比 ncol/nrow（用于零拉伸等比居中验证），可选 |
| he_px_x | float | 可选 | 切片级配准列：Spot 中心在原始全分辨率 H&E 图像中的像素列坐标（像素原点为左上角像素，x 向右为正），叠加模式必填 |
| he_px_y | float | 可选 | 切片级配准列：Spot 中心在原始全分辨率 H&E 图像中的像素行坐标（像素原点为左上角像素，y 向下为正），叠加模式必填 |
| he_crop_x0 | float | 可选 | 所提供 H&E 栅格（裁剪后）左上角相对原始图像的像素列偏移，缺省为 0 |
| he_crop_y0 | float | 可选 | 所提供 H&E 栅格（裁剪后）左上角相对原始图像的像素行偏移，缺省为 0 |

### 可覆盖的 style

- `framed`：`true`
- `legend_title`：`"Cell density"`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
