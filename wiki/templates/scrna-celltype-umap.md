---
type: template
id: scrna-celltype-umap
title: 单细胞细胞类型 UMAP（铁律7金标版）
status: ready
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
chart_types:
- umap
keywords:
- UMAP
- cell-type-annotation
- tidydr
- ggrepel
- 铁律7
favorite: false
---
# 单细胞细胞类型 UMAP（铁律7金标版）

![[templates/scrna-celltype-umap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell
- 图型：[[chart-types/umap]]
- 输入接口：[[interfaces/render-umap-groups|UMAP 坐标与分组表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/batch-integration|单细胞批次整合]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：整合后的嵌入可按 batch 或 celltype 着色，复用现有 UMAP 单 panel；模板不做整合。；前提：坐标与 group 来自同一整合嵌入；cell_id 唯一；坐标无 NA。；group 明确为 batch 或 celltype；group_levels 由课题给出。；适配：导出 render-umap-groups.csv（cell_id, umap_1, umap_2, group）；模板不读 RDS。
    - 关系证据：methods/batch-integration.md#输出；methods/scp-integration.md#知识关联检查；methods/scp-integration.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[methods/cell-clustering|单细胞聚类分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：cluster 标签可作为 UMAP 着色变量；模板不聚类。；前提：celltype 标签与 UMAP 坐标来自同一 Seurat 对象；cell_id 一致。；group_levels 按注释顺序给出；不得把 cluster 编号直接当 celltype。；适配：导出 render-umap-groups.csv（group=cluster）；cluster 编号不是细胞类型。
    - 关系证据：methods/cell-clustering.md#输出；methods/scrna-marker-annotation.md#知识关联检查；methods/scrna-marker-annotation.md#输出；layouts/2026-10-22-glaucoma-scrna__fig01-cns-umap.md#适用；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[methods/cell-quality-control|单细胞质量控制]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：QC 的 Pass/Fail 或指标可作为 UMAP 着色变量；模板只画表，不计算 QC。；前提：UMAP 坐标与 QC 标签来自同一 Seurat 对象；cell_id 一致。；group_levels 显式给出；Pass/Fail 顺序固定。；适配：导出 render-umap-groups.csv（cell_id, umap_1, umap_2, group=CellQC 或样本）；模板不读 RDS。
    - 关系证据：methods/cell-quality-control.md#输出；methods/scp-cellqc-doublet.md#知识关联检查；methods/scp-cellqc-doublet.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[methods/cell-type-annotation|细胞类型注释]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：预测细胞类型可作为 UMAP 着色变量；模板不执行注释。；前提：预测标签与 UMAP 坐标来自同一查询对象；cell_id 一致。；标签不是 cluster 编号；group_levels 按注释顺序给出。；适配：导出 render-umap-groups.csv（group=predicted celltype）。
    - 关系证据：methods/cell-type-annotation.md#输出；methods/scp-annotation-projection.md#知识关联检查；methods/scp-annotation-projection.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[methods/dimensionality-reduction|单细胞降维分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：Standard_SCP 产出 StandardUMAP2D，可作为 UMAP 分组着色；模板只画表，不降维。；前提：坐标与 group 来自同一嵌入；cell_id 唯一；坐标无 NA。；group 明确为 cluster 或 celltype；group_levels 由课题给出。；适配：导出 render-umap-groups.csv（cell_id, umap_1, umap_2, group）。
    - 关系证据：methods/dimensionality-reduction.md#输出；methods/scp-standard-workflow.md#知识关联检查；methods/scp-standard-workflow.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[methods/doublet-detection|双细胞检测]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：双细胞标签可作为 UMAP 着色变量检查分布；模板不检测双细胞。；前提：UMAP 坐标与 QC 标签来自同一 Seurat 对象；cell_id 一致。；group_levels 显式给出；Pass/Fail 顺序固定。；适配：导出 render-umap-groups.csv（group=doublet class 或样本）；标签只作描述。
    - 关系证据：methods/doublet-detection.md#输出；methods/scp-cellqc-doublet.md#知识关联检查；methods/scp-cellqc-doublet.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[methods/reference-mapping|参考图谱映射]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：查询细胞可按预测标签着色自身 UMAP；这不是参考 UMAP 投影，模板也不执行映射。；前提：预测标签与 UMAP 坐标来自同一查询对象；cell_id 一致。；标签不是 cluster 编号；group_levels 按注释顺序给出。；适配：导出 render-umap-groups.csv（group=predicted label）；不得把查询 UMAP 说成参考投影。
    - 关系证据：methods/reference-mapping.md#输出；methods/scp-annotation-projection.md#知识关联检查；methods/scp-annotation-projection.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[methods/trajectory-inference|拟时序与轨迹推断]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：轨迹分组/lineage 标签可作为 UMAP 着色变量；现有模板不画 lineage 曲线。；前提：UMAP 坐标与 group 来自同一对象；cell_id 一致。；group 为 cluster/lineage 分组；group_levels 由课题给出。；适配：导出 render-umap-groups.csv（group=cluster/lineage）；曲线需另建模板。
    - 关系证据：methods/trajectory-inference.md#输出；methods/scp-trajectory-velocity.md#知识关联检查；methods/scp-trajectory-velocity.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
<!-- facts:end -->

## 适用

适用于单细胞转录组全局或亚群细胞类型 UMAP 展示，输入标准接口 [[interfaces/render-umap-groups]]（`cell_id, umap_1, umap_2, group`），采用原生 `tidydr::theme_dr()` 左下短 L 箭头轴、白晕防遮挡 `ggrepel` 光学字号簇标签（自适应 12+ 长名亚群与极小簇 `n=15`）、可选虚线轮廓包络及纯白画布，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 1B / 2B / 3A / 4F / SFig. 1A 铁律 7 黄金标杆画风。

## 不适用

不适用于按多样本/多条件并排拆分对比（请使用 [[templates/split-condition-umap]]）或连续基因表达梯度网格展示（请使用 [[templates/scrna-feature-umap-grid]] / [[templates/feature-umap-contrast-grid]]）。模板仅渲染既有 UMAP 坐标，不重算降维或聚类。

## 知识关联检查

2026-11-28：Item #74 Wave 1 脱壳升级为铁律 7 `craft_tier: gold`（`journal_style: npj Precision Oncology 2026`），归属主方法 [[methods/cell-type-annotation]] 并保持 `(cell-type-annotation, umap)` 默认模板地位；绑定标准接口 [[interfaces/render-umap-groups]]，示例数据取自 PMC13788201 脱敏抽样（2,400 细胞 × 8 谱系），已彻底清理旧文献依赖。

## 数据要求

- `umap` → 标准接口 [[interfaces/render-umap-groups]]（必需）：单细胞 UMAP 坐标与细胞类型/聚类分组标准表（cell_id, umap_1, umap_2, group）

### 可覆盖的 style

- `width_in`：`5.4`
- `height_in`：`4.6`
- `dpi`：`300`
- `title`：`""`
- `point_size`：`0.65`
- `point_alpha`：`0.88`
- `show_hull`：`false`
- `show_n_cells`：`true`
- `show_legend`：`false`
- `label_size`：`9.4`
- `group_levels`：`[]`
- `palette`：`["#4B89B9", "#E68A3E", "#44A07B", "#C84B4B", "#8C6BB1", "#D9B44A", "#3B93A3", "#D67A9E", "#6F99AD", "#20854E", "#B85C38", "#5C6BC0", "#7E6148", "#8491B4", "#E18727", "#74B8AF"]`
- `font_size`：`10.5`

## 使用记录

<!-- user:start -->
<!-- user:end -->
