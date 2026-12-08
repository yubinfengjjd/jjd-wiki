---
type: template
id: perturbation-benchmark-systema-heatmap
title: 虚拟细胞扰动模型去偏移综合评测热图与基线红线图
status: ready
layouts: []
sources:
- methods/perturbation-benchmark-eval
panels: []
language: r
primary_method: perturbation-benchmark-eval
style_tier: default
craft_tier: gold
journal_style: Nat Biotechnol Systema / Nat Methods scPerturBench
data_domains:
- virtual-cell
purpose: 虚拟细胞基准评测与反污染审计
tags:
- single-cell
- machine-learning
- diagnostic-roc
chart_types:
- heatmap
keywords:
- Systema
- scPerturBench
- cell-eval
- benchmark
- ComplexHeatmap
- baseline-threshold
- perturbation-evaluation
- debiased-metric
favorite: false
---
# 虚拟细胞扰动模型去偏移综合评测热图与基线红线图

![[templates/perturbation-benchmark-systema-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]
- 语言：r
- 标签：single-cell、machine-learning、diagnostic-roc
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/perturbation-benchmark-score-table|虚拟细胞扰动模型基准评测表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `Systema`（*Nat Biotechnol* 2025）、`scPerturBench`（*Nat Methods* 2025）与 `cell-eval` 虚拟细胞扰动预测多模型 × 多指标综合排序评测展示，原生调用 `ComplexHeatmap` 与 `circlize` 实现：
- **多坐标系物理分块（`reference_frame`）**：自动将 `Systema (Debiased)`、`Ctrl-Mean`、`Distribution`、`Raw Expr.` 按列白缝物理分块，清晰暴露模型在经典 `ctrl_mean` 指标高分但去偏移 `Systema` 崩塌的“均值复读机陷阱”。
- **方向统一着色 + 原始数值内标**：按 `higher_is_better` 自动对齐每列指标方向并映射至 `[0, 1]` 高对比色阶（底部主体居中纤细色条，铁律 6/8B），单元格内如实印刷原始实测值（自动反白 + 真减号 `−`），列名明确标注 `↑`/`↓` 方向。
- **右侧综合分柱图 + 醒目暗红虚线基线红线**：使用 `ComplexHeatmap::decorate_annotation` 在右侧综合得分条形图上叠加最强简单基线（`baseline_null` / `baseline_linear` 如 `Pert_Mean`、`Linear_Additive`）的暗红虚线红线，跑赢基线的模型以绿色柱条高亮，一眼识别哪些复杂模型真正超越简单基线。
- 显式锁定热图单格物理宽高（`cell_w_mm × cell_h_mm`，铁律 12），杜绝宽面条变形。

## 不适用

- 不在绘图脚本中执行模型推理、指标计算或统计显著性检验；所有 `metric_value` 与 `higher_is_better` 必须由上游 `perturbation-benchmark-eval` 落盘后输入。
- 若输入表未包含任何简单基线（`baseline_null` / `baseline_linear`），右侧将不绘制虚假基线红线并如实记录 `baseline_composite_threshold: null` 于 `params_used.json`。

## 知识关联检查

2026-12-08：归属主方法 [[methods/perturbation-benchmark-eval]]，绑定标准接口 [[interfaces/perturbation-benchmark-score-table]]，作为 `(perturbation-benchmark-eval, heatmap)` 槽位首任 `default (gold)` 模板；当前保持 `status: draft`，待 Reviewer-QA T4 联合代码与视觉终审通过后按门禁推进。

## 数据要求

### benchmark_scores（perturbation-benchmark-score-table.csv）：虚拟细胞扰动模型多指标多坐标系基准评测汇总表（model_name, model_category, dataset_id, split_regime, perturbation, metric_name, reference_frame, metric_value, [baseline_delta], higher_is_better, n_genes_eval） [[interfaces/perturbation-benchmark-score-table|虚拟细胞扰动模型基准评测表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| model_name | str | 必需 | 被评测虚拟细胞模型或强制简单基线名称（含 ctrl_mean、dataset_mean、linear_additive） |
| model_category | str | 必需 | 模型归类（baseline_null、baseline_linear、grn_mechanistic、gnn_perturbation、foundation_model 或 generative_flow） |
| dataset_id | str | 必需 | 评测数据集或交叉验证折标识 |
| split_regime | str | 必需 | 泛化测试划分情景（seen_cell_unseen_pert、unseen_cell_seen_pert、unseen_combo 或 in_distribution） |
| perturbation | str | 必需 | 单条扰动标识或全局宏平均汇总标识（ALL_MACRO_MEAN） |
| metric_name | str | 必需 | 评测指标名称（如 pearson_delta_ctrl、pearson_delta_systema、mse_top20_de、direction_acc_top20、edistance、mmd_rbf、pds_discrimination、de_f1_overlap） |
| reference_frame | str | 必需 | 评估参考坐标系（ctrl_mean、systema_pert_mean、raw_expression 或 distribution） |
| metric_value | float | 必需 | 该模型在指定情景与指标上的实测数值 |
| baseline_delta | float | 可选 | 相对同情景强制简单基线的净提升量（按 higher_is_better 折算为正优负劣） |
| higher_is_better | str | 必需 | 指标方向标识（true 表示越大越好，如 Pearson/PDS/F1；false 表示越小越好，如 MSE/E-distance/MMD） |
| n_genes_eval | int | 必需 | 参与该指标计算的有效评估基因数（如全基因或 Top-20 差异基因） |

### 可覆盖的 style

- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`
- `cell_w_mm`：`13.5`
- `cell_h_mm`：`9.2`
- `perturbation_filter`：`"ALL_MACRO_MEAN"`
- `baseline_categories`：`["baseline_null", "baseline_linear"]`
- `baseline_line_color`：`"#B2182B"`
- `hm_low_color`：`"#F5F8FB"`
- `hm_mid_color`：`"#6BAED6"`
- `hm_high_color`：`"#084594"`
- `bar_model_color`：`"#2C6B9E"`
- `bar_baseline_color`：`"#8C96A0"`
- `bar_beat_color`：`"#1B7837"`
- `category_palette`：`{"gnn_perturbation": "#1B7837", "generative_flow": "#762A83", "grn_mechanistic": "#2166AC", "foundation_model": "#D95F02", "baseline_linear": "#636363", "baseline_null": "#BDBDBD"}`
- `show_cell_values`：`true`
- `sort_by_composite`：`true`
- `font_family`：`"sans"`
- `base_size`：`9.6`
- `title`：`""`

## 使用记录

<!-- user:start -->
<!-- user:end -->
