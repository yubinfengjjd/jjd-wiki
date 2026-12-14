---
type: template
id: oplsda-score-ellipse-plot
title: OPLS-DA 判别得分与置信椭圆图
status: draft
layouts: []
sources:
- methods/molecular-subtyping-clustering
panels: []
language: r
primary_method: molecular-subtyping-clustering
style_tier: variant
craft_tier: gold
journal_style: Standard
tags:
- transcriptomics
- metabolomics
- multi-omics
chart_types:
- pca
keywords:
- opls-da
- score-plot
- confidence-ellipse
- supervised-ordination
- metabolomics
favorite: false
---
# OPLS-DA 判别得分与置信椭圆图

![[templates/oplsda-score-ellipse-plot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]
- 语言：r
- 标签：transcriptomics、metabolomics、multi-omics
- 图型：[[chart-types/pca]]
- 输入接口：[[interfaces/ordination-scatter-table|样本降维排序坐标与全局检验表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于上游监督式 OPLS-DA 模型已经完成并导出样本得分坐标的场景，单面板展示 `T score [1]` 与 `Orthogonal T score [1]`。样本以颜色和空心形状双编码分组，组内 95% 置信椭圆以半透明填充显示；若上游提供 `var_exp_1/2`，轴标题自动拼接方差解释百分比，若提供审定后的 `stat_label`，模型指标以白底黑框卡片显示在较空角落。适合代谢组或多样本组学的监督判别得分图。

## 不适用

不适用于无监督 PCA/PCoA 配边际箱线图（使用 [[templates/pcoa-ellipse-marginal-box|降维排序分布椭圆与边际箱线图]]），也不适用于在渲染阶段拟合 OPLS-DA、计算 VIP 或做置换检验。少于两组、样本 ID 重复、组内点数太少或协方差退化时，模板会分别拒绝绘图或安全跳过该组椭圆，而不会伪造置信区域。

## 知识关联检查

2026-12-14：归属主方法 [[methods/molecular-subtyping-clustering]]，绑定 [[interfaces/ordination-scatter-table|样本降维排序坐标与全局检验表]]；与既有 `pcoa-ellipse-marginal-box` 的无监督排序、边际箱线和 PERMANOVA 语境严格区分。实现保留原图单框得分平面、半透明实填 95% 椭圆、红三角/绿加号空心双编码、浅灰点状网格、白底黑框内嵌图例与模型指标卡；`show_sample_labels = "auto"` 仅在小样本量时启用 `ggrepel` 样本名。

## 数据要求

### ordination_scatter（ordination-scatter-table.csv）：OPLS-DA 得分坐标表 [[interfaces/ordination-scatter-table|样本降维排序坐标与全局检验表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| entity_id | str | 必需 | 样本唯一标识；不得重复 |
| dim1 | float | 必需 | 第一预测得分轴坐标（T score） |
| dim2 | float | 必需 | 第一正交得分轴坐标（Orthogonal T score） |
| group | str | 必需 | 样本分组标签；至少两组 |
| var_exp_1 | float | 可选 | 第一轴方差解释百分比 |
| var_exp_2 | float | 可选 | 第二轴方差解释百分比 |
| ordination_method | str | 可选 | 排序/建模方法说明 |
| stat_label | str | 可选 | 上游审定的模型指标文本（可多行） |
| stat_r2 | float | 可选 | 上游全局检验效应量（本模板不主动拼装） |
| stat_p | float | 可选 | 上游全局检验 P 值（本模板不主动拼装） |

`stat_label` 与方差解释率在同一面板内必须一致；模板只渲染上游已经写出的文本，不从 `stat_r2/stat_p` 自行编造指标卡。

### 可覆盖的 style

- `title`：`"Scores Plot"`
- `x_lab`：`null`（默认 `T score [1]`，有解释率时自动追加百分比）
- `y_lab`：`null`（默认 `Orthogonal T score [1]`）
- `ellipse_level`：`0.95`
- `legend_position`：`"auto"`（优先在无点/标签碰撞的空角内嵌白底黑框图例，四角均有碰撞或 >3 组/长组名时自动切至右侧外置），可选 `"inside"` 或 `"right"`
- `show_sample_labels`：`"auto"`（默认 `<= 20` 样本自动标注，且提供 12 色 × 12 种空心形状避免多组撞色），可选 `"true"` / `"false"`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

`example/ordination-scatter-table.csv` 含 183 个样本的 OPLS-DA 得分坐标，来源于 Bioconductor `ropls::sacurine`（CeCILL 包分发许可，Thevenot et al. 2015 归因保留）Pack A 冻结结果；示例保留 Male/Female 两组与上游审定的 R2X/R2Y/Q2/pR2Y/pQ2 多行 `stat_label`，未在模板内重跑模型。冻结表 `GP-25_sacurine_oplsda_scores.csv` SHA-256 `4506613b7c70b6c641c78b7cdcc65477eac4e18b5d691be7bebe543692f430ef`。本示例 CSV SHA-256 `ef77eec5d6a126eaad70540f254d85fa26e9324eb2c2f85fd6f3f4f5fb47ad61`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
