---
type: template
id: visium-multichannel-coexpr-slimbar-grid
title: 多切片多通道空转共表达等框网格与纤细纵色条图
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
- multichannel-spatial
- global-q98
- slim-colorbar
- iron-law-8b
- tls-markers
favorite: false
---
# 多切片多通道空转共表达等框网格与纤细纵色条图

![[templates/visium-multichannel-coexpr-slimbar-grid/preview.png]]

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

适用于多切片 2–4 通道空间共表达（如 `CCL19/CCR7` 或 `CD8A/CD79A/CD19/CD3E` TLS 标志群），显式区分 `blend_mode = "rgb_mix"`（双通道真混色，对应 Fig. 6H）与 `blend_mode = "dominant_channel"`（逐 Spot 选占优通道，对应 SFig. 6B/C），强制采用跨切片全局 `q98` 绝对色阶、铁律 8A `0.00%` 齐整等框及铁律 8B 四维超纤细堆叠纵色条（条宽 `~7–8 pt`、高宽比 `>= 4:1`）。

## 不适用

不适用于纯黑底单通道热点图（请使用 `spatial-black-canvas-hotspot`）或单通道 RCTD 彩虹网格（请使用 `visium-multislice-uniform-square-grid`）。

## 知识关联检查

2026-11-30：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，作为 `(spatial-transcriptomics-microenvironment, spatial-map)` 槽位 `variant (gold)` 入库；绑定新建标准接口 [[interfaces/spatial-spot-feature-table]]。

## 数据要求

### spatial_spots（spatial-spot-feature-table.csv）：多切片2至4通道空间共表达长表 [[interfaces/spatial-spot-feature-table|多切片空转Spot坐标与特征长表]]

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

- `blend_mode`：`"dominant_channel"`
- `ncol`：`null`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
