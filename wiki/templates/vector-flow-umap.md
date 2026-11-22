---
type: template
id: vector-flow-umap
title: VECTOR 发育向量场与分化潜能 UMAP 图
status: ready
layouts: []
sources:
- methods/trajectory-inference
panels: []
language: python
primary_method: trajectory-inference
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- scatter
keywords:
- VECTOR
- CytoTRACE2
- trajectory
- quiver
- UMAP
- potency
favorite: false
---
# VECTOR 发育向量场与分化潜能 UMAP 图

![[templates/vector-flow-umap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/trajectory-inference|拟时序与轨迹推断]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/scatter]]
- 输入接口：未声明 · 未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/rna-velocity|RNA 速度与细胞速率向量场分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对 VECTOR/scTour 向量场输出与 vector-flow-umap 模板接口语义匹配；方法本身已独立通过实跑验证。
    - 依据：VECTOR 与 scTour 输出的网格/细胞坐标 (x, y) 及方向向量 (dx, dy) 与潜时间/潜能评分可直接对接 UMAP 方向向量流场图模板。；前提：细胞坐标与方向向量来自同一降维嵌入（UMAP 或潜空间）且无 NA。；网格密度与箭头缩放参数已在下游可视化前显式记录。；适配：将 vector_grid_flow.csv（x, y, dx, dy, vector_score）或 scTour 向量场映射为模板所需标准输入表。
    - 关系证据：methods/rna-velocity.md#输出；templates/vector-flow-umap/spec.json；templates/vector-flow-umap/verify/verify.json；运行证据：无
<!-- facts:end -->

## 适用

在单细胞 UMAP 散点图上以连续色阶着色分化潜能（`CytoTRACE2` 或 `scTour` 拟时序），并叠加 `VECTOR` 网格化定向箭头场（quiver），直观呈现肿瘤起源细胞向终末亚群的发育流向。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 2B / Fig. 4A 风格。

## 不适用

不含定向速度/向量场而仅需展示平滑主曲线时，请使用同槽位默认模板 [[templates/diffusion-trajectory-overlay]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/trajectory-inference]]；因 `(trajectory-inference, scatter)` 槽位已由 [[templates/diffusion-trajectory-overlay]] 设为 `default`，本模板严格设为 `style_tier: variant` 且首标签对齐 `single-cell`。

## 数据要求

### cells（vector_umap_cells.csv）：恶性上皮单细胞 UMAP 坐标与 CytoTRACE2 分化潜能评分表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| cell_id | str | 细胞 ID |
| UMAP_1 | float | UMAP 1 |
| UMAP_2 | float | UMAP 2 |
| potency | float | 分化潜能或拟时序连续评分 |

### flow_grid（vector_umap_flow_grid.csv）：网格化定向流速向量表 (x, y, dx, dy) （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"PDAC Malignant Epithelial · VECTOR Flow & CytoTRACE2 Potency"`
- `cbar_label`：`"CytoTRACE2 Potency"`
- `cmap`：`"Spectral_r"`
- `point_size`：`18.0`
- `quiver_scale`：`0.55`
- `dpi`：`300`
- `width_in`：`5.8`
- `height_in`：`4.8`

## 使用记录

<!-- user:start -->
<!-- user:end -->
