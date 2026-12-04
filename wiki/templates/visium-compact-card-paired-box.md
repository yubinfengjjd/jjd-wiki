---
type: template
id: visium-compact-card-paired-box
title: Visium空间卡片配对窄竖箱线图
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: r
primary_method: spatial-transcriptomics-microenvironment
style_tier: variant
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- single-cell
- transcriptomics
chart_types:
- spatial-map
- boxplot
keywords:
- visium
- spatial-card
- paired-boxplot
- coord-fixed
- precomputed-stats
- 铁律8
favorite: false
---
# Visium空间卡片配对窄竖箱线图

![[templates/visium-compact-card-paired-box/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/spatial-map]] · [[chart-types/boxplot]]
- 输入接口：[[interfaces/spatial-spot-feature-table|多切片空转Spot坐标与特征长表]] · [[interfaces/render-grouped-values|分组细胞级数值表]] · [[interfaces/slice-group-stats|切片与分面预计算统计注记表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于多张 Visium 空转切片以“带彩条标题卡片 + 等比无拉伸空间点云（`coord_fixed(1)`）+ 配对窄竖 `coord_cartesian` 箱线图与上游预计算统计注记”紧凑联排展示（零内联统计检验）。所有坐标朝向变换必须由 `style.coord_transform` 显式声明（`none|swap_xy|flip_x|flip_y|rot90_cw|rot90_ccw|neg_yx`），严禁未经配准自动旋转。**统计注记唯一键约束**：`slice-group-stats.csv` 强制按 `(slice_id, feature, group_a/group_b)` 唯一收敛至 1 行（可由 `style.stat_feature`、`style.stat_group_a`、`style.stat_group_b` 显式指定）；存在重复键、多条歧义匹配或无匹配行一律 `stop()` 报错拦截，杜绝静默取首行与输入行序敏感。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) Fig. 8A / 4A / 5F / SFig. 8A 标杆工艺。

## 不适用

不适用于需要叠加原始高分辨率 H&E 组织底图的精确像素配准场景（请使用 `visium-he-aspectfit-spatial-panel`），亦不在模板内执行假设检验。

## 知识关联检查

2026-12-04：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，作为 `(spatial-transcriptomics-microenvironment, spatial-map)` 槽位 `variant (gold)`（保留 `spatial-black-canvas-hotspot` 为 `default`）；严格分离绑定三表接口 [[interfaces/spatial-spot-feature-table]]、[[interfaces/render-grouped-values]] 与 [[interfaces/slice-group-stats]]；已通过单切片/多切片、缺组、重复键拦截与显式朝向压测。

## 数据要求

### spatial_spots（spatial-spot-feature-table.csv）：多切片空转 Spot 坐标、特征值与生态位分组长表（slice_id, spot_id, x, y, feature, value, group） [[interfaces/spatial-spot-feature-table|多切片空转Spot坐标与特征长表]]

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

### box_values（render-grouped-values.csv）：按切片（celltype=slice_id）与比较组（group）分离传入的箱线分布原始观测表 [[interfaces/render-grouped-values|分组细胞级数值表]]

| 列 | 类型 | 含义 |
|---|---|---|
| celltype | str | 细胞类型或类别；x 轴 |
| group | str | 比较组；用于小提琴/箱线/散点分组 |
| value | float | 细胞级或样本级数值；采样单位由课题说明 |

### slice_stats（slice-group-stats.csv）：逐切片预计算统计注记表（零内联统计检验） [[interfaces/slice-group-stats|切片与分面预计算统计注记表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| slice_id | str | 必需 | 切片或分面唯一标识（与空间表 slice_id 或分组表 celltype 一一对应） |
| feature | str | 必需 | 所检验的基因、通路或指标名称 |
| group_a | str | 必需 | 比较组 A 名称 |
| group_b | str | 必需 | 比较组 B 名称（单组全局检验可填 All） |
| p_value | float | 必需 | 上游预计算原始或校正检验 P 值（绘图模板严禁重算） |
| stat_label | str | 可选 | 可选预格式化展示文本（如 "P < 2.2e-16" 或 "Global KW P = 1.2e-05"） |
| n_a | int | 可选 | 可选比较组 A 样本/Spot 数 |
| n_b | int | 可选 | 可选比较组 B 样本/Spot 数 |

### 可覆盖的 style

- `title`：`""`
- `coord_transform`：`"neg_yx"`
- `header_bg`：`"#CBE3C0"`
- `border_col`：`"#4F7D43"`
- `spatial_palette`：`["#F4C2A1", "#94BBE0", "#B8DAB8", "#D97C42", "#C8A8D8"]`
- `box_palette`：`["#F4C2A1", "#94BBE0", "#B8DAB8", "#D97C42"]`
- `ylab`：`"Co-expression"`
- `pt_size`：`0.75`
- `font_family`：`"sans"`
- `ncol`：`2`
- `width_in`：`9.2`
- `height_in`：`3.9`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
