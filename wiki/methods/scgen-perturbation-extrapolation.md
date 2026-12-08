---
type: method
id: scgen-perturbation-extrapolation
title: 变分自编码器潜空间向量算术跨细胞类型扰动预测（scGen）
status: draft
tags:
- single-cell
- machine-learning
data_domains:
- virtual-cell
inputs:
- scrna-annotated-cells
outputs:
- perturbation-response-profile-table
render_bridges: []
source:
  kind: written
  license: GPL-3.0
license: GPL-3.0
cite:
- Lotfollahi M, Wolf FA, Theis FJ. scGen predicts single-cell perturbation responses.
  Nature Methods, 2019.
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 调用原生 scgen 2.1.1（scvi-tools + PyTorch CUDA）训练变分自编码器，严格留出目标细胞类型受扰动细胞防止泄漏，在潜空间执行跨细胞类型向量算术（z_pred
  = z_ctrl + delta_pert）外推未见细胞类型的刺激响应表达谱，输出标准 perturbation-response-profile-table。
data_contract:
  input: 含非负表达矩阵、条件列（condition，含 ctrl_key 与 stim_key）及细胞类型列（cell_type）的 AnnData（.h5ad
    或内存对象）以及待外推目标细胞类型列表 target_cell_types。
  output: 符合 perturbation-response-profile-table 契约的 perturbation_response_profile.tsv/.csv（含
    pred_mean、ctrl_mean、delta_pred、可选留出 obs_mean/delta_obs 与 pred_std）及 params_used.json
    收据。
keywords:
- scGen
- VAE
- latent vector arithmetic
- out-of-distribution perturbation
- cross-cell-type extrapolation
- scvi-tools
implementations:
- id: scgen-vae-latent-arithmetic
  title: 原生 scGen 2.1.1 潜空间向量算术跨细胞类型扰动外推
  impl_tier: default
  language: Python
  modality: Single-cell perturbation (cross-cell-type OOD)
  source_paper: virtual-cell-wave2-frontier
  entrypoint: code/scgen_vae_latent_arithmetic.py:run_scgen_vae_latent_arithmetic
  dependencies:
  - scgen
  - scvi-tools
  - torch
  - anndata
  - scipy
  - pandas
  - numpy
  verification: verification/scgen-vae-latent-arithmetic.json
figure_relations: []
next_steps:
- direction: 去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）
  when: 完成跨细胞类型扰动外推后，在 Systema 坐标系下与 ctrl_mean/pert_mean/linear_additive 简单基线同台比拼
  analysis_templates:
  - methods/perturbation-benchmark-eval
  intermediate_interface: perturbation-benchmark-score-table
  viz_templates: []
---
# 变分自编码器潜空间向量算术跨细胞类型扰动预测（scGen）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：GPL-3.0
- 引用：Lotfollahi M, Wolf FA, Theis FJ. scGen predicts single-cell perturbation responses. Nature Methods, 2019.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]（ready）
- 代码模板：[methods/scgen-perturbation-extrapolation/code/scgen_vae_latent_arithmetic.py](/files/wiki/methods/scgen-perturbation-extrapolation/code/scgen_vae_latent_arithmetic.py)
- 下一步分析导航（Step N → Step N+1）：
  - **去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）**（触发条件：完成跨细胞类型扰动外推后，在 Systema 坐标系下与 ctrl_mean/pert_mean/linear_additive 简单基线同台比拼；中间表：perturbation-benchmark-score-table；分析模版：methods/perturbation-benchmark-eval；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

在已知多种细胞类型的对照与刺激（如细胞因子 IFN-β 或药物处理）单细胞转录组时，利用变分自编码器（VAE）将高维表达映射到线性可加潜空间，计算训练细胞类型的全局扰动位移向量 `delta = mean(z_stim) - mean(z_ctrl)`，并将其叠加到目标细胞类型的未刺激对照细胞潜向量上解码外推其受扰动转录组响应。

## 适用

- 具备多细胞类型对照与同一刺激条件数据，希望预测某一仅测过对照态的细胞类型在刺激下的表达变化（OOD 跨细胞类型外推）。
- 作为经典的低显存生成式基线模型，用于与更复杂的基础模型/流匹配模型对照。

## 不适用

- 需要预测训练集中完全未见过的新化合物结构或双基因组合非线性协同（请改用 `PRnet`、`PerturbNet`、`CellFlow` 或 `GEARS`）。
- 不同细胞类型对同一刺激存在完全正交甚至反向通路机制（全局单一潜空间位移假设可能失效）。

## 输入

`adata_input` 为非负、无 NaN、含唯一细胞/基因 ID 及 `condition_col`/`cell_type_col` 的 `AnnData` 或 `.h5ad` 路径；`ctrl_key` 与 `stim_key` 必须互异且存在；`target_cell_types` 中每个细胞类型必须拥有对照细胞，且留出后训练集仍保留至少一个其他细胞类型的刺激细胞。

## 怎么做

1. 校验非负性、无 NaN、唯一 ID 及 `ctrl_key`/`stim_key` 合法性，按字典序规范排序细胞与基因消除顺序依赖。
2. 严格剔除 `(cell_type ∈ target_cell_types) ∧ (condition == stim_key)` 细胞构建零泄漏训练集，并锁定分类水平顺序。
3. 调用原生 `scgen.SCGEN.setup_anndata` 与 `scgen.SCGEN`（生产默认 `n_hidden=800, n_latent=100, n_layers=2, max_epochs=100, batch_size=32`）在 CUDA 上完成训练。
4. 调用原生 `model.predict(ctrl_key, stim_key, celltype_to_predict)` 获取目标细胞类型预测分布均值与标准差，同步比对留出观测真值（若输入含留出态）导出标准 `perturbation-response-profile-table` 与 `params_used.json`。

## 代码

入口为 `code/scgen_vae_latent_arithmetic.py:run_scgen_vae_latent_arithmetic`。在 `big-ram` WSL2 CUDA 隔离环境（`scgen 2.1.1` + `scvi-tools 1.1.2` + `torch 2.6.0+cu124`）实跑并通过 8 项负面反例矩阵。

## 输出

产出符合 `perturbation-response-profile-table` 契约的 `perturbation_response_profile.csv/.tsv` 与 `params_used.json`。

## 参数

- `n_hidden` / `n_latent` / `n_layers` / `dropout_rate`：生产默认 `800` / `100` / `2` / `0.2`。
- `max_epochs` / `batch_size` / `early_stopping`：生产默认 `100` / `32` / `True`。
- `seed`：随机种子，默认 `42`。

## 上一步 / 下一步

上一步：单细胞质控、log1p 归一化与细胞类型注释。下一步：送入 `perturbation-benchmark-eval` 完成 Systema 去偏移与基线对照评估。

## 知识关联检查

输出接口 `perturbation-response-profile-table` 结构匹配下游 `perturbation-benchmark-eval` 与 `templates/perturbation-response-gi-panel`；跨细胞类型外推结果须经 Systema 去系统偏移校验后再作机制解读。

## 使用记录

<!-- user:start -->
<!-- user:end -->
