---
type: template
id: perturbation-fate-vector-triptych
title: 虚拟扰动发育流场与内积命运偏移三联图
status: ready
layouts: []
sources:
- methods/celloracle-tf-knockout
- methods/regvelo-grn-knockout
panels: []
language: r
primary_method: celloracle-tf-knockout
style_tier: default
craft_tier: gold
journal_style: Nature CellOracle / Cell RegVelo
data_domains:
- virtual-cell
purpose: 调控网络、动力学与跨模态虚拟细胞
tags:
- single-cell
chart_types:
- umap
keywords:
- CellOracle
- RegVelo
- vector-field
- perturbation-score
- inner-product
- fate-shift
- tidydr
- in-silico-knockout
favorite: false
---
# 虚拟扰动发育流场与内积命运偏移三联图

![[templates/perturbation-fate-vector-triptych/preview.png]]

<!-- facts:start -->
- 来源：[[methods/celloracle-tf-knockout|转录因子虚拟敲除信号传播流场（CellOracle）]] · [[methods/regvelo-grn-knockout|剪接动力学与调控网络联合虚拟敲除（RegVelo）]]
- 语言：r
- 标签：single-cell
- 图型：[[chart-types/umap]]
- 输入接口：[[interfaces/perturbation-vector-field-table|扰动流场与细胞命运偏移表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/celloracle-tf-knockout|转录因子虚拟敲除信号传播流场（CellOracle）]]（ready） · [[methods/regvelo-grn-knockout|剪接动力学与调控网络联合虚拟敲除（RegVelo）]]（ready） · [[methods/squidiff-diffusion-trajectory|条件扩散潜空间单细胞轨迹插值与流场偏移（Squidiff）]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `CellOracle`（*Nature* 2023）或 `RegVelo`（*Cell* 2025）单细胞转录因子/调控网络虚拟敲除后的标志性**三联命运流形图**：
- **Panel A（原始发育流场）**：展示细胞群分型着色（色盲安全调色板 + 无碰撞质心标注）与参考发育流场（存在 `WT/Control` 行时直接取用，否则基于 `pseudotime` 做确定性空间高斯核梯度平滑），原生调用 `tidydr::theme_dr()` 绘制左下角短 L 形箭头坐标轴。
- **Panel B（虚拟 KO 扰动向量场）**：在柔化背景群色上叠加规则网格高斯平滑后的 `(delta_1, delta_2)` 扰动流场箭头（白描边高对比黑箭头），清晰展现分化阻滞或谱系转分化方向。
- **Panel C（内积扰动评分 PS 流形图）**：以零点严格居中 `0.0` 的对称蓝-白-红发散色标（`#2166AC` → `#F7F7F7` → `#B2182B`）渲染 `inner_product`（或经 `--style` 切换为 `fate_prob_delta`），正值示促进分化、负值示阻滞/逆转分化；三联共享完全相同的等宽等框视口（铁律 8A）与主体居中纤细色条（铁律 8B）。

## 不适用

- 不适用于缺少低维嵌入坐标或二维状态转移向量的纯基因排序表（请使用 `virtual-ko-gene-rank-lollipop`）。
- 模板仅对上游实算流场向量做规则网格核平滑与可视化呈现，不执行 GRN 拟合、RNA 剪接动力学求解或假设检验。

## 知识关联检查

2026-12-08：归属主方法 [[methods/celloracle-tf-knockout]]（并兼容 [[methods/regvelo-grn-knockout]]），绑定标准接口 [[interfaces/perturbation-vector-field-table]]，作为 `(celloracle-tf-knockout, umap)` 槽位首任 `default (gold)` 模板；当前保持 `status: draft`，待 Reviewer-QA T4 联合代码与视觉终审通过后按门禁推进。

## 数据要求

### vector_field（perturbation-vector-field-table.csv）：单细胞二维嵌入坐标、虚拟扰动状态转移向量与内积命运偏移评分表（cell_id, perturbation, cell_type, embed_1, embed_2, delta_1, delta_2, [pseudotime, inner_product, fate_prob_delta, method_id]） [[interfaces/perturbation-vector-field-table|扰动流场与细胞命运偏移表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 必需 | 单细胞唯一条码或观测索引标识 |
| perturbation | str | 必需 | 扰动条件标签（如 TF 敲除名、WT 或 Control） |
| cell_type | str | 必需 | 细胞类型或分化状态注释 |
| embed_1 | float | 必需 | 二维低维嵌入第一坐标（如 UMAP_1 或 ForceAtlas2_1） |
| embed_2 | float | 必需 | 二维低维嵌入第二坐标（如 UMAP_2 或 ForceAtlas2_2） |
| delta_1 | float | 必需 | 虚拟扰动诱导的二维流场位移向量 X 分量（δx） |
| delta_2 | float | 必需 | 虚拟扰动诱导的二维流场位移向量 Y 分量（δy） |
| pseudotime | float | 可选 | 野生型参考拟时序值（用于与扰动流场做内积评估分化阻滞或加速） |
| inner_product | float | 可选 | 扰动流场与参考发育梯度内积（Perturbation Score：正值示促进分化，负值示阻滞或逆转） |
| fate_prob_delta | float | 可选 | 扰动后细胞命运/动力学偏移标量：允许 CellRank 终末命运吸收概率变化（cellrank_absorption_prob_delta）或 RegVelo 潜时间偏移（latent_time_shift_ko_minus_wt），须在 params_used.fate_metric 中显式声明 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

### 可覆盖的 style

- `width_in`：`12.6`
- `height_in`：`4.5`
- `dpi`：`300`
- `score_col`：`"inner_product"`
- `grid_n`：`14`
- `arrow_scale`：`0.92`
- `arrow_color`：`"#111111"`
- `point_size`：`1.55`
- `bg_alpha`：`0.32`
- `div_low_color`：`"#2166AC"`
- `div_mid_color`：`"#F7F7F7"`
- `div_high_color`：`"#B2182B"`
- `cluster_palette`：`["#3B7EA1", "#E69F00", "#009E73", "#D55E00", "#CC79A7", "#56B4E9", "#7F7F7F", "#8C564B"]`
- `embed_label`：`"UMAP"`
- `font_family`：`"sans"`
- `base_size`：`10.2`
- `show_cluster_labels`：`true`
- `legend_position`：`"bottom"`
- `title`：`""`
- `panel_a_title`：`"Reference Developmental Flow"`
- `panel_b_title`：`"In Silico KO Vector Field"`
- `panel_c_title`：`"Perturbation Score (PS)"`

## 使用记录

<!-- user:start -->
<!-- user:end -->
