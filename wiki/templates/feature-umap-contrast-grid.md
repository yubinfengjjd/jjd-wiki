---
type: template
id: feature-umap-contrast-grid
title: 独立色条异量纲特征 UMAP 网格（铁律7金标版）
status: ready
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
chart_types:
- umap
keywords:
- UMAP
- feature-grid
- independent-colorbar
- meta-program
- module-score
- 铁律7
favorite: false
---
# 独立色条异量纲特征 UMAP 网格（铁律7金标版）

![[templates/feature-umap-contrast-grid/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell
- 图型：[[chart-types/umap]]
- 输入接口：[[interfaces/render-umap-feature-long|UMAP 坐标与特征长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/cell-type-annotation|细胞类型注释]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：谱系标志基因表达量或功能模块评分可在单细胞 UMAP 上按高对比度置顶色阶与 Min/Max 色标渲染为多面板网格；模板不执行打分。；前提：坐标与连续特征列来自同一单细胞对象；特征列已完成对数标准化或模块打分。；适配：导出 feature_umap_scores.csv（cell_id, umap_1, umap_2 及多列连续特征/模块得分）。
    - 关系证据：methods/cell-type-annotation.md#输出；templates/feature-umap-contrast-grid/spec.json；运行证据：无
<!-- facts:end -->

## 适用

适用于将 2–9+ 个不同量纲的基因程序得分（如 Meta-Program UCell 得分、通路活性或连续特征）投射于单细胞 UMAP 密集网格：每子图高值点置顶绘制、独立右侧黑框色条精确展示各自实测刻度（自动精简至 3–4 刻度零遮挡）、非满格网格自动 `plot_spacer()` 留白，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) SFig. 3A 铁律 7 标杆画风。

## 不适用

不适用于离散细胞类型分群展示（请使用 [[templates/scrna-celltype-umap]]）或仅需单一共享 `min/max` 色条的标志基因表达矩阵（请使用 [[templates/scrna-feature-umap-grid]]）。

## 知识关联检查

2026-11-28：Item #74 Wave 1 彻底脱壳升级为铁律 7 `craft_tier: gold`（`journal_style: npj Precision Oncology 2026`），归属主方法 [[methods/cell-type-annotation]] 并作为 `(cell-type-annotation, umap)` 变体模板（继承主标签 `single-cell`）；完整迁移绑定标准接口 [[interfaces/render-umap-feature-long]]，示例数据取自 PMC13788201 脱敏抽样（MP1–MP7 连续 UCell 得分），彻底剥离历史旧文残留。

## 数据要求

- `feature_umap` → 标准接口 [[interfaces/render-umap-feature-long]]（必需）：单细胞 UMAP 坐标与多特征/程序连续得分标准长表（cell_id, umap_1, umap_2, group, feature, value）

### 可覆盖的 style

- `width_in`：`10.2`
- `height_in`：`5.4`
- `dpi`：`300`
- `title`：`""`
- `palette_mode`：`"teal_navy"`
- `ncol`：`4`
- `genes`：`[]`
- `dot_size`：`1.05`
- `winsor_q`：`1.0`
- `font_size`：`10.2`

## 使用记录

<!-- user:start -->
<!-- user:end -->
