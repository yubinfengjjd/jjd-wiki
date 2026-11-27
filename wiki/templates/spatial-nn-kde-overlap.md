---
type: template
id: spatial-nn-kde-overlap
title: Visium 空间跨点最近邻共同带宽 KDE 重叠密度曲线图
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
- density
keywords:
- spatial-transcriptomics
- visium
- nearest-neighbor
- kde-overlap
- colocalization
favorite: false
---
# Visium 空间跨点最近邻共同带宽 KDE 重叠密度曲线图

![[templates/spatial-nn-kde-overlap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/density]]
- 输入接口：[[interfaces/spatial-nn-distance-table|空间转录组/蛋白组最近邻距离明细表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

按临床分组分面展示 Visium 空间转录组跨点排除自身（`cross_spot_exclude_self`）的两类细胞群最近邻距离分布，采用 Silverman 合并标准差共同带宽与 1024 点单位面积归一化 KDE 精确计算并着色重叠面积（shaded overlap ribbon），右上角同步标注跨点 KDE 重叠度与同点共富集比例。对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 4I 风格。

## 不适用

空间标签 1,000 次随机置换检验直方图请使用同槽位默认模板 `permutation-null-hist-vline`。

## 知识关联检查

2026-11-27：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，作为 `(spatial-transcriptomics-microenvironment, density)` 槽位（默认模板 `permutation-null-hist-vline`）的 `npj Precision Oncology (2026)` 画风变体（`style_tier: variant`，继承 `tags[0]: single-cell`）；真实示例数据由 PMC13788201 `fig04_spatial_nn_distances.tsv` 按 `ln_status × query_type` 分层 `seed=42` 抽样至 `393.4 KB`（严格验证共同带宽 KDE 重叠度与全量参考表误差 `< 0.01`）。

## 数据要求

### nn_distances（spatial_nn_distances.csv）：Visium 跨点排除自身最近邻距离表（ln_status, query_type, distance_mode, dist_um） （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| ln_status | str | 临床分组（如 PTC(LN-) / PTC(LN+)） |
| query_type | str | 空间配对方向（如 SPP1TAM_to_SPP1TAM / TM4SF1Malig_to_SPP1TAM） |
| distance_mode | str | 距离口径（cross_spot_exclude_self） |
| dist_um | float | 跨点欧氏最近邻距离（um） |

### nn_overlap（spatial_nn_overlap.csv）：共同带宽单位面积 KDE 重叠面积参考表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| ln_status | str | 临床分组 |
| distance_mode | str | 距离口径 |
| kde_overlap_area | float | 参考 KDE 重叠面积 |

### coenrichment（spatial_coenrichment.csv）：同点共富集比例汇总表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| sample_id | str | 切片或汇总标识（POOLED_*） |
| ln_status | str | 临床分组 |
| pct_malig_coenriched_same_spot | float | 同点共富集比例（0-1） |

### 可覆盖的 style

- `title`：`"Visium Cross-Spot Nearest-Neighbor Common-BW KDE Overlap"`
- `width_in`：`5.6`
- `height_in`：`6.6`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
