---
type: interface
slug: spatial-spot-feature-table
title: 多切片空转Spot坐标与特征长表
columns:
  slice_id:
    type: str
    description: 空间转录组组织切片唯一标识
    required: true
  spot_id:
    type: str
    description: 切片内 Spot 条形码标识
    required: true
  x:
    type: float
    description: Spot 级物理/像素横坐标（同一切片内与 y 等比例，禁止拉伸）
    required: true
  y:
    type: float
    description: Spot 级物理/像素纵坐标（同一切片内与 x 等比例，禁止拉伸）
    required: true
  feature:
    type: str
    description: 基因名、特征签名名或解卷积细胞类型名（如 RCTD 权重列）
    required: true
  value:
    type: float
    description: Spot 级连续表达值、签名均值或 RCTD 细胞占比权重
    required: true
  group:
    type: str
    description: 切片级临床/富集分组标签（如 High_ABCA8 / Low_ABCA8），可选
    required: false
  is_joint_high:
    type: str
    description: Spot 级双高共定位交集标记（"true"/"false"，如单切片 Top-25% 交集），可选
    required: false
  he_image_path:
    type: str
    description: 切片级 H&E 组织病理图像相对路径（与 Spot 级数值严格分离），可选
    required: false
  he_pixel_aspect:
    type: float
    description: 切片级 H&E 图像真实像素宽高比 ncol/nrow（用于零拉伸等比居中验证），可选
    required: false
---
# 多切片空转Spot坐标与特征长表

<!-- facts:start -->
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

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/visium-he-aspectfit-spatial-panel|H&E 病理等比留白与空转共高点/解卷积联展面板]] · [[templates/visium-multichannel-coexpr-slimbar-grid|多切片多通道空转共表达等框网格与纤细纵色条图]] · [[templates/visium-multislice-uniform-square-grid|白底多切片等大正方框空转特征与解卷积网格图]]
<!-- facts:end -->

## 含义

本接口严格区分**两层粒度**：① **Spot 级观测列**（`slice_id, spot_id, x, y, feature, value, is_joint_high`），一行记录一张切片中一个 Spot 在一个特征上的数值，坐标 `(x, y)` 必须保持 1:1 真实纵横比（由下游模板按铁律 8A 在统一正方形视口对称补白居中，严禁拉伸）；② **切片级配准与图像元数据列**（`group, he_image_path, he_pixel_aspect`），在同切片内取值恒定，用于 H&E 组织底图零失真等比叠加或并排联展（或通过独立切片清单表传入）。与 `render-cell-feature-values` 的区别：本表原生承载正式空转坐标 `(slice_id, x, y)` 与 H&E 元数据。文件名固定为 `spatial-spot-feature-table.csv`。

<!-- user:start -->
<!-- user:end -->
