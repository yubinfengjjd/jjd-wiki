---
type: template
id: spatial-black-canvas-hotspot
title: 纯黑底高对比空间转录组活性热点图（单特征/多通路）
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
- spatial-transcriptomics
- single-cell
chart_types:
- spatial-map
keywords:
- spatial-transcriptomics
- black-canvas
- hotspot
- spagene
- inferno
favorite: false
---
# 纯黑底高对比空间转录组活性热点图（单特征/多通路）

![[templates/spatial-black-canvas-hotspot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：spatial-transcriptomics、single-cell
- 图型：[[chart-types/spatial-map]]
- 输入接口：[[interfaces/render-cell-feature-values|细胞级特征值长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 10x Visium 等空间转录组高稀疏配受体共活性（SpaGene）或空间功能通路得分热点展示，纯黑画布 `#000000` 衬托中灰零活性组织轮廓与高饱和猩红/Inferno 活性热点，自动采用正值位点 `q99` 截断色标并支持多切片×多通路分面网格，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 4K / Fig. 4H 铁律 7 标杆画风。

## 不适用

不适用于需要叠加 H&E 组织病理底图的白底空转解卷积面板（请使用 `spatial-he-deconv-panel`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，作为 `(spatial-transcriptomics-microenvironment, spatial-map)` 槽位铁律 7 `variant (gold)`；绑定标准接口 [[interfaces/render-cell-feature-values]]；真实小样本取自 PMC13788201 `fig04_spagene_spp1_cd44_ptc4.tsv`。

## 数据要求

- `spatial_features` → 标准接口 [[interfaces/render-cell-feature-values]]（必需）：空间位点×特征活性长表（含可选 x/y 空间坐标列，高稀疏零值自动绘中灰组织轮廓）

### 可覆盖的 style

- `title`：`""`
- `palette`：`"scarlet"`
- `width_in`：`4.8`
- `height_in`：`4.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
