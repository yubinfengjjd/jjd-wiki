---
type: template
id: spatial-perturbation-comm-dualslice
title: 空间反事实扰动双切片热点与细胞间通讯重塑三联图
status: draft
layouts: []
sources:
- methods/celcomen-spatial-counterfactual
panels: []
language: r
primary_method: celcomen-spatial-counterfactual
style_tier: default
craft_tier: gold
journal_style: Nature Biotechnology / Celcomen
data_domains:
- virtual-cell
purpose: 虚拟基因敲除与扰动预测
tags:
- single-cell
- machine-learning
chart_types:
- spatial-map
keywords:
- Celcomen
- spatial-transcriptomics
- counterfactual-perturbation
- cell-cell-communication
- paracrine-remodeling
- dual-slice
- diverging-scale
- virtual-tissue
favorite: false
---
# 空间反事实扰动双切片热点与细胞间通讯重塑三联图

预览使用模板自带的合成演示数据（NumPy 随机种子 42，120 个位置 × 4 个配受体对），分数和 p_adj 仅用于展示图层。Celcomen 方法实跑的 400 行输出另行验证，不参与本预览。

![[templates/spatial-perturbation-comm-dualslice/preview.png]]

<!-- facts:start -->
- 来源：[[methods/celcomen-spatial-counterfactual|空间微环境因果图神经网络反事实扰动（Celcomen）]]
- 语言：r
- 数据域：virtual-cell
- 标签：single-cell、machine-learning
- 图型：[[chart-types/spatial-map]]
- 输入接口：[[interfaces/spatial-perturbation-comm-table|空间微环境扰动与细胞通讯重塑表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/celcomen-spatial-counterfactual|空间微环境因果图神经网络反事实扰动（Celcomen）]]（draft）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `Celcomen`（因果空间图神经网络反事实扰动）及其他空间微环境虚拟扰动模型输出的标准 `spatial-perturbation-comm-table` 的**三联空间—通讯重塑全景图**：
- **Panel A（基线空间活性切片）**：呈现聚焦配受体对或响应特征（默认自动选择平均 `|delta_score|` 最大项，亦支持 `--feature` 或 `--style` 指定）在组织切片上的野生型基线强度（`baseline_score`，暖琥珀色阶），叠加基于最近邻垂直平分线计算的空间生态位虚线轮廓。生态位标签根据当前输出设备的实测字框，按固定顺序避开所有点、已放标签和面板边缘。没有足够空间时隐藏标签，保留全部点和边界。
- **Panel B（反事实扰动净重塑切片）**：与 Panel A 共享完全一致的等框等比空间视口（铁律 8A；全程锁定 `coord_fixed(ratio = 1)`，狭长切片扩展短轴视野，保持两轴单位长度一致，并遵循显式 `--flip_y` 组织朝向守卫默认不静默翻转），以零点严格居中 `0.0` 的对称蓝-白-红发散色标（`#2166AC` → `#F7F7F7` → `#B2182B`）渲染 `delta_score = perturbed_score − baseline_score`；当输入含可选列 `p_adj` 时，以高对比黑环高亮 `p_adj < fdr_threshold` 的显著重塑位点，缺失或全非显著时优雅降级且图例不漏点。
- **Panel C（细胞间通讯重塑气泡矩阵）**：按 `source_cell_type → target_cell_type × feature_or_lr` 纯分组聚合展示平均 `delta_score`（零中心发散填色）、效应幅度 `|Mean Δ|`（气泡面积）与上游阈值标记，并以浅暖色纵带视觉锚定左联聚焦配受体列。

### 星号与计数

Panel C 的星号和深色描边表示该细胞对 × 特征格内至少一处上游 `p_adj < fdr_threshold`。模板没有检验格内均值，星号不代表平均变化显著。`params_used.json` 的 `n_sig_pairs` 统计当前展示的达标格数，同一细胞对的多个特征可分别计数。`n_sig_spots` 仅计 Panel B 聚焦特征的达标位置。

合成演示中，CAF_Stroma → Tumor_Core × CXCL12_CXCR4 仅 1/12 个位置达标，该格显示一颗星。全图有 41 个环和 8 颗星。另行验证的 Celcomen 模拟组织实跑样例有 400 行，环和星均为 0。

## 不适用

- 不适用于缺乏二维空间坐标的纯解离 scRNA-seq 虚拟敲除结果（请使用 `virtual-ko-gene-rank-lollipop`、`perturbation-fate-vector-triptych` 或 `perturbation-response-gi-panel`）。
- 模板仅对上游实算的空间反事实分数与置换 FDR 执行确定性分组聚合与几何边界勾勒，不执行因果图神经网络训练、空间置换检验或假设检验。
- 不直接叠加 H&E 原始组织病理底图或读取未导出的 `.h5ad` / Visium 原始图像文件夹（须由上游方法先导出标准 `spatial-perturbation-comm-table.csv`）。

## 知识关联检查

2026-12-08：归属主方法 [[methods/celcomen-spatial-counterfactual]]，绑定标准接口 [[interfaces/spatial-perturbation-comm-table]]，作为 `(celcomen-spatial-counterfactual, spatial-map)` 槽位首任 `default (gold)` 模板；经直连 `Celcomen` 真实 400 行实跑 CSV 与 8 项边界压测验证通过；当前保持 `status: draft`，待 Reviewer-QA T4 联合代码与视觉终审通过后随 Wave 2 合并统一转正。

## 数据要求

### spatial_comm（spatial-perturbation-comm-table.csv）：空间微环境反事实扰动与邻域细胞间通讯重塑表（spot_or_cell_id, perturbation, source_cell_type, target_cell_type, spatial_x, spatial_y, feature_or_lr, baseline_score, perturbed_score, delta_score, [p_adj, method_id]） [[interfaces/spatial-perturbation-comm-table|空间微环境扰动与细胞通讯重塑表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| spot_or_cell_id | str | 必需 | 空间转录组 Spot 或亚细胞分割细胞唯一标识 |
| perturbation | str | 必需 | 空间微环境或基因扰动标签（如配体敲除、邻域细胞耗竭） |
| source_cell_type | str | 必需 | 施扰或发送旁分泌信号的细胞类型 |
| target_cell_type | str | 必需 | 受微环境重塑影响的响应细胞类型 |
| spatial_x | float | 必需 | 组织切片空间横坐标 X |
| spatial_y | float | 必需 | 组织切片空间纵坐标 Y |
| feature_or_lr | str | 必需 | 受空间扰动重塑的响应基因、信号通路或配受体对（如 CXCL12_CXCR4） |
| baseline_score | float | 必需 | 扰动前野生型空间表达或局部通讯强度基线值 |
| perturbed_score | float | 必需 | 虚拟空间扰动后预测表达或局部通讯强度值 |
| delta_score | float | 必需 | 空间扰动净重塑量（perturbed_score - baseline_score） |
| p_adj | float | 可选 | 上游校正值。空白或 NA 可缺失，其余值须为 [0,1] 内的有限数值，筛选和聚合前逐行校验 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

### 可覆盖的 style

- `width_in`：`13.4`
- `height_in`：`4.55`
- `dpi`：`300`
- `feature`：`""`（留空自动选最大 `mean(|delta_score|)`；亦支持 CLI `--feature`）
- `perturbation`：`""`
- `flip_y`：`false`（亦支持 CLI `--flip_y` 显式开关）
- `fdr_threshold`：`0.05`
- `max_pairs`：`10`
- `max_features`：`8`
- `spot_size`：`0`（0 表示按 Spot 密度自适应）
- `show_niche_boundaries`：`true`
- `show_niche_labels`：`true`
- `base_low_color`：`"#FFFDF4"`
- `base_mid_color`：`"#FDBB84"`
- `base_high_color`：`"#993404"`
- `div_low_color`：`"#2166AC"`
- `div_mid_color`：`"#F7F7F7"`
- `div_high_color`：`"#B2182B"`
- `sig_ring_color`：`"#111111"`
- `ns_ring_color`：`"#5A626A"`
- `niche_boundary_color`：`"#2B2D42"`
- `font_family`：`"sans"`
- `base_size`：`10.2`
- `title`：`""`
- `panel_a_title`：`Baseline`
- `panel_b_title`：`ΔScore`
- `panel_c_title`：`Cell-Cell Remodeling Matrix`

## 使用记录

<!-- user:start -->
<!-- user:end -->
