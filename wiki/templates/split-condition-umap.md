---
type: template
id: split-condition-umap
title: 多条件分面共享图例 UMAP（铁律7金标版）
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
- condition-split
- facet-wrap
- shared-legend
- 铁律7
favorite: false
---
# 多条件分面共享图例 UMAP（铁律7金标版）

![[templates/split-condition-umap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell
- 图型：[[chart-types/umap]]
- 输入接口：[[interfaces/render-umap-groups|UMAP 坐标与分组表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/cell-type-annotation|细胞类型注释]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：注释后的精细细胞亚群可按组织/实验条件（如 Normal vs Tumor）并排分面展示（灰色全集背景 + 当前条件高亮彩点）；模板不执行注释。；前提：umap_1/umap_2、subcluster 与 condition 来自同一整合注释对象；cell_id 唯一。；适配：导出 split_condition_umap_cells.csv（cell_id, umap_1, umap_2, subcluster, condition）。
    - 关系证据：methods/cell-type-annotation.md#输出；templates/split-condition-umap/spec.json；运行证据：无
<!-- facts:end -->

## 适用

适用于将同一单细胞 UMAP 流形按组织/临床状态/样本条件（2–6+ 条件，由可选 `condition` 列指定）并排或网格分面展示：支持浅灰全集背景衬底 + 当前条件高亮彩点、长条件标题自动折行白底黑框面头及底部/右侧共享紧凑图例，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 1E 铁律 7 标杆画风。

## 不适用

不适用于单画布无分面的整体细胞类型图谱（请使用默认模板 [[templates/scrna-celltype-umap]]）；各分面细胞密度差异仅作可视化呈现，不等同于统计学丰度显著性检验（请配合 [[templates/roe-centered-colorbar-heatmap]] 或 [[templates/beeswarm-median-iqr-brackets]]）。

## 知识关联检查

2026-11-28：Item #74 Wave 1 彻底脱壳升级为铁律 7 `craft_tier: gold`（`journal_style: npj Precision Oncology 2026`），归属主方法 [[methods/cell-type-annotation]] 并作为 `(cell-type-annotation, umap)` 变体模板（继承主标签 `single-cell`）；完整迁移绑定标准接口 [[interfaces/render-umap-groups]]，示例数据取自 PMC13788201 脱敏抽样（3 组织条件），彻底剥离历史旧文残留。

## 数据要求

- `umap` → 标准接口 [[interfaces/render-umap-groups]]（必需）：单细胞 UMAP 坐标、细胞类型分组及可选分面条件列标准表（cell_id, umap_1, umap_2, group, [condition]）

### 可覆盖的 style

- `width_in`：`8.4`
- `height_in`：`3.8`
- `dpi`：`300`
- `title`：`""`
- `condition_col`：`"condition"`
- `show_bg`：`true`
- `bg_color`：`"#E4E6EA"`
- `dot_size`：`0.55`
- `legend_position`：`"bottom"`
- `legend_cols`：`0`
- `ncol`：`0`
- `palette`：`["#4B89B9", "#E68A3E", "#44A07B", "#C84B4B", "#8C6BB1", "#D9B44A", "#3B93A3", "#D67A9E", "#6F99AD", "#20854E", "#B85C38", "#5C6BC0", "#7E6148", "#8491B4"]`
- `font_size`：`10.0`

## 使用记录

<!-- user:start -->
<!-- user:end -->
