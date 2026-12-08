---
type: template
id: perturbation-response-gi-panel
title: 单与组合扰动表达预测校验与遗传互作象限双联图
status: ready
layouts: []
sources:
- methods/gears-perturbation-prediction
panels: []
language: r
primary_method: gears-perturbation-prediction
style_tier: default
craft_tier: gold
journal_style: Nat Biotechnol GEARS / Cell STATE
data_domains:
- virtual-cell
purpose: 虚拟基因敲除与扰动预测
tags:
- single-cell
- machine-learning
chart_types:
- scatter
keywords:
- GEARS
- STATE
- Perturb-seq
- combinatorial-perturbation
- genetic-interaction
- GI-synergy
- epistasis
- delta-expression
favorite: false
---
# 单与组合扰动表达预测校验与遗传互作象限双联图

![[templates/perturbation-response-gi-panel/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gears-perturbation-prediction|单基因与组合扰动转录组图神经网络预测（GEARS）]]
- 语言：r
- 标签：single-cell、machine-learning
- 图型：[[chart-types/scatter]]
- 输入接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/cellflow-ot-perturbation|最优传输流匹配单细胞扰动分布生成（CellFlow）]]（draft） · [[methods/dbdiffusion-cfg-perturbation|无分类器引导潜空间扩散与预测赋能去偏扰动预测（dbDiffusion）]]（draft） · [[methods/gears-perturbation-prediction|单基因与组合扰动转录组图神经网络预测（GEARS）]]（ready） · [[methods/perturbnet-cinn-perturbation|条件可逆神经网络化学扰动分布生成（PerturbNet）]]（draft） · [[methods/prnet-chemical-perturbation|分子指纹与细胞上下文化学扰动响应预测（PRnet）]]（draft） · [[methods/scgen-perturbation-extrapolation|变分自编码器潜空间向量算术跨细胞类型扰动预测（scGen）]]（draft） · [[methods/state-transition-perturbation|细胞集 Transformer 扰动状态转移预测（Arc Institute STATE）]]（draft）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `GEARS`（*Nat Biotechnol* 2024）、`STATE`（*Cell* 2025）、`PerturbNet` 等单基因与双基因组合扰动转录组预测结果的双联校验与遗传互作（GI）解析：
- **Panel A（左）**：聚焦扰动下 Top 响应基因的真实观测 `delta_obs` vs 模型预测 `delta_pred` 散点校验图（含 `y = x` 恒等参考虚线、可选 `pred_std` 预测不确定度误差棒、同向/反向着色、Top 差异基因白底黑框 `ggrepel` 标注与描述性 `r` / `RMSE` / 方向一致率角标）；若为纯未见扰动外推（缺失 `delta_obs`），自动优雅退化为 `delta_pred` 排序棒棒糖图。
- **Panel B（右）**：双基因组合扰动遗传互作（GI）象限图，以加性期望（表内存在构成单扰动时自动求和 `ΔA + ΔB`，否则取 `delta_pred − gi_synergy_score`）为横轴、`gi_synergy_score` 为纵轴，清晰区分 **Synergy（协同）**、**Buffering / Antagonism（缓冲/拮抗）**、**Epistasis（上位性）** 与 **Additive（加性/冗余）** 四个象限，并高亮标注非加性核心基因；若为纯单基因扰动表（缺失 `gi_synergy_score`），自动切换为 Top 基因预测-观测哑铃图。

## 不适用

- 严禁把相对未扰动对照的 `delta_pred`（`ctrl_mean` 坐标系）当作去系统偏移 `Systema` 评测结论；多模型横向去偏移排名与基线红线对照请使用 `perturbation-benchmark-systema-heatmap`。
- 模板仅计算纯代数描述指标（`r`、`RMSE`、方向一致率），不执行统计假设检验或重训预测模型。

## 知识关联检查

2026-12-08：归属主方法 [[methods/gears-perturbation-prediction]]，绑定标准接口 [[interfaces/perturbation-response-profile-table]]，作为 `(gears-perturbation-prediction, scatter)` 槽位首任 `default (gold)` 模板；当前保持 `status: draft`，待 Reviewer-QA T4 联合代码与视觉终审通过后按门禁推进。

## 数据要求

### response_profile（perturbation-response-profile-table.csv）：单基因与双基因组合扰动转录组响应预测与真实观测对照表（perturbation, perturbation_type, gene, pred_mean, ctrl_mean, delta_pred, [obs_mean, delta_obs, pred_std, gi_synergy_score, cell_type, method_id]） [[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| perturbation | str | 必需 | 扰动条件标识（单基因如 GENE1+ctrl、双基因组合如 GENE1+GENE2 或药物+浓度） |
| perturbation_type | str | 必需 | 扰动类型（single_ko、double_ko、crispri、crispra、drug 或 cytokine） |
| gene | str | 必需 | 预测表达变化的响应基因符号 |
| pred_mean | float | 必需 | 扰动后模型预测的表达均值（与输入归一化尺度一致，如 log1p CP10K） |
| ctrl_mean | float | 必需 | 未扰动对照细胞群体表达均值 |
| delta_pred | float | 必需 | 模型预测相对对照表达变化量（pred_mean - ctrl_mean） |
| obs_mean | float | 可选 | 留出测试集真实观测表达均值（纯未见扰动外推无真值时可缺省） |
| delta_obs | float | 可选 | 留出测试集真实观测表达变化量（obs_mean - ctrl_mean） |
| pred_std | float | 可选 | 模型预测不确定度或跨细胞/集成标准差 |
| gi_synergy_score | float | 可选 | 双基因组合扰动的遗传互作（GI）非线性协同/拮抗偏移分数（相对加性模型） |
| cell_type | str | 可选 | 细胞类型或细胞系上下文 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

### 可覆盖的 style

- `width_in`：`11.0`
- `height_in`：`4.9`
- `dpi`：`300`
- `focus_perturbation`：`""`
- `top_k_label`：`10`
- `top_k_gi_label`：`10`
- `gi_threshold`：`0.22`
- `epistasis_add_tol`：`0.18`
- `show_errorbars`：`true`
- `up_color`：`"#B2182B"`
- `down_color`：`"#2166AC"`
- `discordant_color`：`"#7F8C8D"`
- `synergy_color`：`"#B2182B"`
- `buffering_color`：`"#2166AC"`
- `epistasis_color`：`"#7B3294"`
- `additive_color`：`"#B8C2CC"`
- `font_family`：`"sans"`
- `base_size`：`10.5`
- `frame_style`：`"box"`
- `legend_position`：`"top"`
- `title`：`""`
- `panel_a_title`：`"Predicted vs. Observed ΔExpression"`
- `panel_b_title`：`"Genetic Interaction (GI) Landscape"`

## 使用记录

<!-- user:start -->
<!-- user:end -->
