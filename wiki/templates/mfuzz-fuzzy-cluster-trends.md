---
type: template
id: mfuzz-fuzzy-cluster-trends
title: 模糊聚类时序表达趋势折线网格图
status: draft
layouts: []
sources:
- methods/dynamic-feature-analysis
panels: []
language: r
primary_method: dynamic-feature-analysis
style_tier: variant
craft_tier: gold
journal_style: Standard
tags:
- single-cell
- transcriptomics
- multi-omics
chart_types:
- trend
keywords:
- mfuzz
- fuzzy-clustering
- membership
- time-course
- centroid
favorite: false
---
# 模糊聚类时序表达趋势折线网格图

![[templates/mfuzz-fuzzy-cluster-trends/preview.png]]

<!-- facts:start -->
- 来源：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]
- 语言：r
- 标签：single-cell、transcriptomics、multi-omics
- 图型：[[chart-types/trend]]
- 输入接口：[[interfaces/fuzzy-cluster-trend-table|模糊聚类时序或状态标准化轨迹长表]] · [[interfaces/fuzzy-cluster-centers-table|模糊聚类各簇质心曲线汇总表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `Mfuzz::mfuzz` 或等价上游模糊聚类已经完成后的标准化时序/状态轨迹展示。每个分面为一簇，成员折线按 `membership ∈ [0, 1]` 从冷蓝到暖红连续着色并随隶属度增加透明度，顶层叠加深板岩蓝粗质心折线与实心圆点；分面标题可忠实显示上游完整簇大小。适合比较多个动态共表达簇的相位、幅值与成员归属强度。

## 不适用

不适用于尚未完成标准化和模糊聚类的原始表达矩阵，也不会在渲染阶段重新执行 `mfuzz()`、估计簇数或重算隶属度。若只有单条 GAM 拟合曲线和置信丝带，应使用 [[templates/gam-pseudotime-gene-curves|GAM 拟合动态基因曲线图]] 类模板；若时间点无序或 `timepoint`/`time_order` 不能一一对应，本模板会拒绝绘图。

## 知识关联检查

2026-12-14：归属主方法 [[methods/dynamic-feature-analysis]]，绑定 [[interfaces/fuzzy-cluster-trend-table|模糊聚类时序或状态标准化轨迹长表]] 与可选 [[interfaces/fuzzy-cluster-centers-table|模糊聚类质心曲线表]]；库内既有动态曲线模板以 GAM 平滑和置信带为主，尚无 Mfuzz 隶属度成员线 + 质心网格。实现用 `ggplot2::facet_wrap` 等价矢量化重建原 base R 网格，保留微灰面板、`y = 0` 基线、隶属度蓝黄红渐变和 `#2C3E50` 质心线，并对多时间点自动抽稀/旋转刻度。

## 数据要求

### fuzzy_trends（fuzzy-cluster-trend-table.csv）：成员轨迹长表 [[interfaces/fuzzy-cluster-trend-table|模糊聚类时序或状态标准化轨迹长表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| feature | str | 必需 | 基因、通路或特征唯一标识 |
| cluster | str | 必需 | 模糊聚类簇编号或标签 |
| timepoint | str | 必需 | 有序时间点或状态标签 |
| time_order | int | 必需 | 严格递增整数序号（从 1 起） |
| value | float | 必需 | 上游标准化表达量或活性值 |
| membership | float | 必需 | 当前簇模糊隶属度 `[0, 1]` |

`(feature, timepoint)` 必须唯一；同一 `timepoint` 与 `time_order` 必须一一对应。

### fuzzy_centers（fuzzy-cluster-centers-table.csv，可选）：上游质心曲线表 [[interfaces/fuzzy-cluster-centers-table|模糊聚类质心曲线表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cluster | str | 必需 | 与轨迹表对应的簇编号或标签 |
| timepoint | str | 必需 | 有序时间点或状态标签 |
| time_order | int | 必需 | 递增整数序号 |
| center_value | float | 必需 | 上游模糊聚类质心标准化值 |
| cluster_size | int | 可选 | 上游完整簇成员总数，用于分面标题 |

提供质心表时严格校验 `timepoint ↔ time_order` 与主表一致（顺序冲突或倒排即报错拒绝），按主表 `time_order` 排序并严格使用上游 `center_value` 与 `cluster_size`（若展示子集，分面标题显式标明 `显示数/总数`，图例标为 `Cluster center`）；成员折线按隶属度升序绑定因子顺序叠画，高隶属度曲线在上、质心始终置顶；长簇名与长时点标签自动折行并自适应分面宽度。缺失质心表时模板以输入成员均值作为中心线，并将右侧图例诚实切换为 `Input mean`（不往画布顶部印制灰字免责声明，不伪造上游质心）。默认全分面共享统一标准化 Y 轴（可经 `style.free_y: true` 显式放开）。

### 可覆盖的 style

- `title`：`""`
- `x_lab`：`"Time / state"`
- `y_lab`：`"Standardized expression"`
- `ncol`：`null`（默认接近方阵网格）
- `center_linewidth`：`1.25`
- `center_point_size`：`null`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

示例来自 Bioconductor `Mfuzz::yeast`（GPL-2 包内公开 yeast cdc28 细胞周期数据；Cho et al. 1998 归因保留）Pack A 冻结结果。公开示例保留 6 个簇、每簇 25 条代表成员轨迹（150 个基因 × 17 个时间点 = 2550 行），同时提供完整上游簇大小标注的 102 行质心表（6 簇 × 17 时间点）；冻结标准化表达矩阵 SHA-256 `69c34a53ca4262d6d788c5029d1fd7e2668955e924d95f05de7a4dd423c71c16`，成员隶属度表 SHA-256 `7f22ca124999226ee683b4d70168f6dd25c4e5acae5634079a3d6f055a15f861`，完整质心表 SHA-256 `581e0cfa96a2bd2a3bd9323f5fa7183ec65a3ce428e37a3dfe9d117128cedca8`。本示例轨迹 CSV SHA-256 `77640cc569e3151f1432af6b8135073bc5b98c94cffd23a81233e9cd4a6dceb2`，质心 CSV SHA-256 `20cabb7e3d3f841de9e2fe3b4ce412040df2ae64bc1e3650f148580358ce49ae`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
