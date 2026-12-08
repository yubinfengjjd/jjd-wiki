---
type: method
id: perturbation-benchmark-eval
title: 虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）
status: draft
tags:
- single-cell
- machine-learning
- diagnostic-roc
data_domains:
- virtual-cell
inputs:
- perturbation-response-profile-table
outputs:
- perturbation-benchmark-score-table
render_bridges: []
source:
  kind: written
  license: MIT
license: MIT
cite:
- 'Viñas Torné R, et al. Systema: a framework for evaluating genetic perturbation
  response prediction beyond systematic variation. Nature Biotechnology, 2025.'
- 'Arc Institute. cell-eval: Perturbation Discrimination Score (PDS) and single-cell
  perturbation evaluation toolkit, 2025.'
- 'scPerturBench: Benchmarking single-cell perturbation response prediction models
  with distribution and differential expression metrics, 2025.'
favorite: false
method_kind: analysis
purposes:
- 虚拟细胞基准评测与反污染审计
summary: 在经典 ctrl_mean 与 Systema 去系统偏移（全扰动质心 perturbation centroid）双坐标系下，用 6 维指标（Pearson
  Δ、Top20 DE MSE/方向一致率、Energy Distance/RBF-MMD、cell-eval-aligned PDS/DE-F1 重实现）评测虚拟细胞扰动预测模型，并强制同表运行
  ctrl_mean、留一法（leave-one-out）pert_mean 与 linear_additive 简单基线计算净提升 baseline_delta。
data_contract:
  input: 观测单细胞/伪批量扰动表达表（含 ctrl 对照与多条扰动）及待测模型预测表映射（DataFrame 或 CSV/TSV 路径）。
  output: perturbation-benchmark-score-table 标准格式 TSV/CSV（含逐扰动与 ALL_MACRO_MEAN 汇总、双坐标系指标及相对最强简单基线的
    baseline_delta）与 params_used.json 收据。
keywords:
- Systema
- cell-eval
- scPerturBench
- Perturbation Discrimination Score
- PDS
- Energy distance
- MMD
- perturbation benchmark
- virtual cell evaluation
- baseline comparison
implementations:
- id: systema-celleval-perturbation-bench
  title: Systema 去系统偏移 + cell-eval-aligned PDS/DE-F1 / scPerturBench 6 维基准与强制基线对照
  impl_tier: default
  language: Python
  modality: Perturb-seq / single-cell perturbation
  source_paper: virtual-cell-wave1-benchmark
  entrypoint: code/systema_celleval_bench.py:run_perturbation_benchmark_eval
  dependencies:
  - numpy
  - pandas
  - scipy
  verification: verification/systema-celleval-perturbation-bench.json
figure_relations: []
next_steps: []
---
# 虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：MIT
- 引用：Viñas Torné R, et al. Systema: a framework for evaluating genetic perturbation response prediction beyond systematic variation. Nature Biotechnology, 2025.；Arc Institute. cell-eval: Perturbation Discrimination Score (PDS) and single-cell perturbation evaluation toolkit, 2025.；scPerturBench: Benchmarking single-cell perturbation response prediction models with distribution and differential expression metrics, 2025.
- 标签：single-cell、machine-learning、diagnostic-roc
- 分析用途：虚拟细胞基准评测与反污染审计
- 输入接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 输出接口：[[interfaces/perturbation-benchmark-score-table|虚拟细胞扰动模型基准评测表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-benchmark-systema-heatmap|虚拟细胞扰动模型去偏移综合评测热图与基线红线图]]（draft）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/perturbation-benchmark-eval/code/systema_celleval_bench.py](/files/wiki/methods/perturbation-benchmark-eval/code/systema_celleval_bench.py)

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

对任意虚拟细胞扰动转录组预测模型（如 `GEARS`、`STATE`、`PerturbNet`、`scGen`、`scGPT` 等）执行发表前严苛基准评测：同步输出经典 `ctrl_mean` 坐标系与 `Systema`（*Nat Biotechnol* 2025）去系统偏移全扰动质心（`perturbation centroid`）坐标系下的 6 维指标（含 `cell-eval-aligned PDS/DE-F1 reimplementation` 与 `scPerturBench` 分布距离），并强制同台运行 `ctrl_mean`、留一法（`leave-one-out`）`pert_mean` 与 `linear_additive` 简单基线，防止因共享非特异应激偏移导致传统 `Pearson r` 虚高而误判模型有效。

## 适用

- 已有留出测试集的真实观测扰动表达（含 `ctrl` 对照及 `>= 2` 条扰动）与一个或多个虚拟细胞模型的预测表达矩阵。
- 论文需要证明所提或所用复杂虚拟细胞模型在去系统偏移后仍真实超越均值与线性加性基线。

## 不适用

- 仅有野生型数据而无留出真实扰动观测真值的场景（此时应使用 `scTenifoldKnk` / `GenKI` 进行假设排序）。
- 模型预测与观测矩阵采用不同归一化尺度（如原始 counts vs log1p CP10K）而未统一预处理。
- 按模型自身预测结果挑选 Top-K 基因子集做评估（本实现强制仅由真实观测定义 Top-K DE 基因）。

## 输入

`observed` 为含 `perturbation` 列（需含 `ctrl` 对照组）及唯一 `cell_id` 列、其余列为数值基因表达矩阵的 DataFrame 或 CSV/TSV 路径；`model_predictions` 为 `{model_name: DataFrame_or_Path}` 映射。空表、零交集基因、缺失对照组、重复 `cell_id` 或保留基线名冲突均直接抛 `ValueError`，绝不静默丢弃或回退。

## 怎么做

1. 校验观测表与所有待测模型预测表的数值合法性、唯一 `cell_id` 与共同基因交集，强制按规范基因排序消除列顺序依赖。
2. 仅依据观测扰动细胞 vs 观测对照细胞计算 Welch t 检验，无泄漏锁定每条扰动的真实 Top-K 差异表达（DE）基因索引。
3. 基于全部被测扰动计算全扰动质心参考坐标系 `systema_pert_mean`（`perturbation centroid`，与 *Nat Biotechnol* 2025 Systema 原文一致，用于剥离共享非特异扰动偏移）；同时为 `pert_mean` 简单基线严格按留一法（`leave-one-out`）计算参考预测均值，排除当前被测扰动真值以彻底杜绝测试集泄漏。
4. 自动在完全相同的留出划分上生成三大强制简单基线：`ctrl_mean`、留一法 `pert_mean` 与 `linear_additive`（双基因 `A+B` 自动构造加性 `ctrl + ΔA + ΔB`，单基因采用闭式 L2 Ridge 收缩）。
5. 逐模型逐扰动及全局宏平均（`ALL_MACRO_MEAN`）计算 11 项细粒度指标（覆盖 `cell-eval-aligned PDS/DE-F1 reimplementation`、`scPerturBench` E-distance/RBF-MMD 与 `Systema` Pearson Δ），并按 `higher_is_better` 统一方向输出相对最强简单基线的净提升 `baseline_delta`。

## 代码

入口为 `code/systema_celleval_bench.py:run_perturbation_benchmark_eval`，生产默认参数锁定 `top_k_de=20, include_baselines=True, mmd_gammas=(0.01, 0.1, 1.0, 10.0), ridge_alpha=1.0, seed=42`。

## 输出

写出符合 `perturbation-benchmark-score-table` 契约的 `perturbation_benchmark_scores.tsv` / `.csv` 与 `params_used.json`（含 `n_genes_observed_input`、`n_genes_effective`、`n_perturbations_input`/`effective`、包版本、`estimator` 与 `boundary_note`）。

## 参数

- `top_k_de`：真实观测差异表达基因评测窗口，生产默认 `20`。
- `include_baselines`：是否强制生成 `ctrl_mean`/`pert_mean`/`linear_additive` 基线，默认 `True`（强烈不建议关闭）。
- `mmd_gammas`：多带宽 RBF 核权重序列，默认 `(0.01, 0.1, 1.0, 10.0)`。
- `ridge_alpha`：线性基线 L2 收缩系数，默认 `1.0`。

## 上一步 / 下一步

上一步：运行 `gears-perturbation-prediction` 等扰动响应模型产出预测与观测表。下一步：将 `perturbation-benchmark-score-table` 送入下游可视化骨架绘制 Systema 去偏移前后哑铃图与 6 指标基准热图。

## 知识关联检查

本方法定位为全虚拟细胞栏目的**强制质量守门员**；任何模型若 `pearson_delta_systema` 的 `baseline_delta <= 0`，即使传统 `pearson_delta_ctrl > 0.7`，亦不得宣称具备扰动特异性预测能力。

## 使用记录

<!-- user:start -->
<!-- user:end -->
