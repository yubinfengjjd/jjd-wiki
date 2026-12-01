---
type: template
id: visium-he-aspectfit-spatial-panel
title: H&E 病理等比留白与空转共高点/解卷积联展面板
status: draft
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
- he-histology
- aspect-fit
- joint-high
- rctd-triplet
- iron-law-8a
favorite: false
---
# H&E 病理等比留白与空转共高点/解卷积联展面板

![[templates/visium-he-aspectfit-spatial-panel/preview.png]]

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

填补 `spatial-black-canvas-hotspot.md` 明示缺失的 H&E 组织病理联展场景，显式区分 `layout_mode = "overlay_grid"`（左 H&E 叠加双高共定位红点 + 右 2×2 齐整方框基因表达图，对应 Fig. 3E）与 `layout_mode = "side_by_side_triplet"`（多切片 H&E + 双 RCTD 空间三联展，对应 SFig. 3B），按真实像素纵横比计算 `xmin/xmax/ymin/ymax` 在 `1×1` 方框对称补白居中，保证 PDF 每像素横纵物理尺寸偏差 **`0.000%`（`<= 0.1%`）**。

叠加模式（`overlay_grid`）要求 `he_px_x/he_px_y`（原图像素坐标，原点左上、y 向下）及可选 `he_crop_x0/he_crop_y0`；缺配准信息时自动退为并排显示。

## 不适用

不适用于不含 H&E 组织图像的纯黑底热点图（请使用 `spatial-black-canvas-hotspot`）或纯多切片网格（请使用 `visium-multislice-uniform-square-grid`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，作为 `(spatial-transcriptomics-microenvironment, spatial-map)` 槽位 `variant (gold)` 入库；绑定新建标准接口 [[interfaces/spatial-spot-feature-table]]（区分 spot 级列与切片级 `he_image_path`/`he_pixel_aspect` 元数据）。

## 数据要求

- `spatial_spots`（`spatial-spot-feature-table.csv`）：[[interfaces/spatial-spot-feature-table|多切片空转Spot坐标与特征长表]]（附同目录 H&E PNG 光栅）

## 使用记录

<!-- user:start -->
<!-- user:end -->
