---
type: template
id: scrna-feature-umap-grid
title: 标志基因表达 UMAP 网格（铁律7金标版）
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
- marker-expression
- feature-grid
- shared-colorbar
- 铁律7
favorite: false
---
# 标志基因表达 UMAP 网格（铁律7金标版）

![[templates/scrna-feature-umap-grid/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell
- 图型：[[chart-types/umap]]
- 输入接口：[[interfaces/render-umap-feature-long|UMAP 坐标与特征长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/cell-type-annotation|细胞类型注释]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：用 marker 表达检查预测标签是否落在对应群，可复用特征 UMAP 网格；模板不做注释或检验。；前提：marker 表达长表与 UMAP 坐标同源；cell_id 一致。；每个 feature 至少有一个正表达细胞；目标类型在 group 中存在。；适配：导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature, value）。
    - 关系证据：methods/cell-type-annotation.md#输出；methods/scp-annotation-projection.md#知识关联检查；methods/scp-annotation-projection.md#输出；templates/scrna-feature-umap-grid/spec.json；templates/scrna-feature-umap-grid/verify/verify.json；运行证据：无
  - [[methods/dimensionality-reduction|单细胞降维分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：降维嵌入可与 marker 表达长表拼成特征 UMAP 网格；模板不重做降维或表达。；前提：UMAP 坐标与表达来自同一 Seurat 对象；cell_id 一致。；目标细胞类型映射由注释步骤给出；每个 feature 至少有一个正表达细胞。；适配：导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature, value）。
    - 关系证据：methods/dimensionality-reduction.md#输出；methods/scp-standard-workflow.md#知识关联检查；methods/scp-standard-workflow.md#输出；templates/scrna-feature-umap-grid/spec.json；templates/scrna-feature-umap-grid/verify/verify.json；运行证据：无
  - [[methods/dynamic-feature-analysis|拟时序动态特征分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：动态特征值可作为 feature 长表画在 UMAP 上；模板只画值，不拟合 GAM。；前提：值与 UMAP 坐标来自同一细胞集合；cell_id 一致。；value 的含义/单位明确；无 NA。；适配：导出 render-umap-feature-long.csv（feature=基因/特征, value=表达或拟合值）。
    - 关系证据：methods/dynamic-feature-analysis.md#输出；methods/scp-de-enrichment-dynamic.md#知识关联检查；methods/scp-de-enrichment-dynamic.md#输出；templates/scrna-feature-umap-grid/spec.json；templates/scrna-feature-umap-grid/verify/verify.json；运行证据：无
  - [[methods/gene-set-scoring|基因集与通路签名打分]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-19 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：多条基因集打分结果可按特征展开为单细胞 UMAP 网格（default 主推连续分布画风）；模板不重算打分。；前提：同一细胞集与同源 UMAP 坐标；各特征得分尺度与截取上限说明。；适配：导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature, value）。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/scrna-feature-umap-grid/spec.json；运行证据：无
  - [[methods/trajectory-inference|拟时序与轨迹推断]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：pseudotime 可作为 feature 长表画在 UMAP 上；模板不拟合轨迹。；前提：值与 UMAP 坐标来自同一细胞集合；cell_id 一致。；value 的含义/单位明确；无 NA。；适配：导出 render-umap-feature-long.csv（feature=pseudotime, value=Lineage1）。
    - 关系证据：methods/trajectory-inference.md#输出；methods/scp-trajectory-velocity.md#知识关联检查；methods/scp-trajectory-velocity.md#输出；templates/scrna-feature-umap-grid/spec.json；templates/scrna-feature-umap-grid/verify/verify.json；运行证据：无
<!-- facts:end -->

## 适用

适用于 3×3 或任意 N 个谱系标志基因在同一 UMAP 流形上的连续表达小多图展示：低表达背景灰底 + 高表达置顶排序猩红渐变、`q98` 分位防极端值压缩、全零稀疏基因防崩溃安全渲染、非满方阵自动留白槽、斜体光学字号基因名及右侧统一黑框 `Exp.`（min/max）色条，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 1C / 2C 铁律 7 标杆画风。

## 不适用

不适用于需要每个子图各自展示真实绝对数值刻度的异量纲通路/程序得分（请使用 [[templates/feature-umap-contrast-grid]]）；不同基因按各自 `q98` 归一化映射至统一色条，不能跨基因直接比较绝对表达量。

## 知识关联检查

2026-11-28：Item #74 Wave 1 脱壳升级为铁律 7 `craft_tier: gold`（`journal_style: npj Precision Oncology 2026`），归属主方法 [[methods/cell-type-annotation]] 并保持 `(cell-type-annotation, umap)` 变体模板（继承主标签 `single-cell`）；绑定标准接口 [[interfaces/render-umap-feature-long]]，示例数据取自 PMC13788201 脱敏抽样（9 经典谱系标志基因），彻底清理旧文献依赖。

## 数据要求

- `feature_umap` → 标准接口 [[interfaces/render-umap-feature-long]]（必需）：单细胞 UMAP 坐标与多基因连续表达标准长表（cell_id, umap_1, umap_2, group, feature, value）

### 可覆盖的 style

- `width_in`：`7.4`
- `height_in`：`6.2`
- `dpi`：`300`
- `title`：`""`
- `ncol`：`3`
- `genes`：`[]`
- `bg_color`：`"#EAEAEA"`
- `pt_size`：`0.5`
- `exp_palette`：`["#EBEBEB", "#E4B2B2", "#C75656", "#9B1D2C"]`
- `max_cutoff_q`：`0.98`
- `italic_titles`：`true`
- `font_size`：`10.5`

## 使用记录

<!-- user:start -->
<!-- user:end -->
