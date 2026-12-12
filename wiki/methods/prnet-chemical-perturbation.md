---
type: method
id: prnet-chemical-perturbation
title: 分子指纹与细胞上下文化学扰动响应预测（PRnet）
status: ready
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
  license: Apache-2.0
license: Apache-2.0
cite:
- Qi X, et al. Predicting transcriptional responses to novel chemical perturbations
  using deep generative model (PRnet). Nature Communications, 2024.
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 调用官方 Perturbation-Response-Prediction/PRnet 原生扰动生成网络（PGM + RDKit Morgan FCFP4
  剂量加权指纹编码），在配对对照细胞上下文中以高斯负对数似然训练并预测未见小分子与剂量组合的转录组响应，输出标准 perturbation-response-profile-table。
data_contract:
  input: 含非负表达、药物条件列（condition，含 ctrl）、SMILES 与剂量列（dose）的 AnnData（.h5ad 或内存对象）以及待预测化合物+剂量查询列表。
  output: 符合 perturbation-response-profile-table 契约的 perturbation_response_profile.tsv/.csv（含
    pred_mean、ctrl_mean、delta_pred、pred_std 与可选留出真值）及 params_used.json 收据。
keywords:
- PRnet
- chemical perturbation
- SMILES
- Morgan FCFP4
- dose-response
- Gaussian NLL
- RDKit
implementations:
- id: prnet-smiles-dose-response
  title: 原生 PRnet 分子指纹+剂量条件扰动生成模型预测
  impl_tier: default
  language: Python
  modality: Single-cell / bulk chemical dose-response perturbation
  source_paper: virtual-cell-wave2-frontier
  entrypoint: code/prnet_smiles_dose_response.py:run_prnet_smiles_dose_response
  dependencies:
  - torch
  - rdkit
  - anndata
  - scipy
  - pandas
  - numpy
  verification: verification/prnet-smiles-dose-response.json
figure_relations: []
next_steps:
- direction: 去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）
  when: 完成留出或未见药物剂量响应预测后，校验在 Systema 坐标系下是否跑赢均值与线性基线
  analysis_templates:
  - methods/perturbation-benchmark-eval
  intermediate_interface: perturbation-benchmark-score-table
  viz_templates: []
---
# 分子指纹与细胞上下文化学扰动响应预测（PRnet）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：Apache-2.0
- 引用：Qi X, et al. Predicting transcriptional responses to novel chemical perturbations using deep generative model (PRnet). Nature Communications, 2024.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]（ready）
- 代码模板：[methods/prnet-chemical-perturbation/code/prnet_smiles_dose_response.py](/files/wiki/methods/prnet-chemical-perturbation/code/prnet_smiles_dose_response.py)
- 下一步分析导航（Step N → Step N+1）：
  - **去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）**（触发条件：完成留出或未见药物剂量响应预测后，校验在 Systema 坐标系下是否跑赢均值与线性基线；中间表：perturbation-benchmark-score-table；分析模版：methods/perturbation-benchmark-eval；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

融合 RDKit Morgan FCFP4 分子结构指纹与对数剂量缩放（`FCFP4 * log10(dose + 1)`）以及未扰动基线细胞表达上下文，训练编码器-扰动适配器-解码器生成网络（`PRnet` PGM），外推未见化合物或新浓度梯度下的单细胞/群体转录组响应。

## 适用

- 具备多化合物多剂量转录组扰动数据（如 Sci-Plex / LINCS L1000）与有效 SMILES 和浓度信息。
- 需要显式建模药物浓度梯度（`dose > 0`）对转录响应幅度的连续调节。

## 不适用

- 基因敲除/CRISPR 遗传扰动（无分子 SMILES 结构，请改用 `GEARS`、`STATE` 或 `dbDiffusion`）。
- 含有无效 SMILES、非正查询剂量或存在 `train`/`test` 化合物泄漏的数据。

## 输入

`adata_input` 为非负、无 NaN、含 `condition_col`、`smiles_col`、`dose_col`（非负数值）与 `cell_type_col` 的 `AnnData` 或 `.h5ad` 路径；`query_drugs` 为含 `perturbation`、`SMILES`、`dose`（`>0`）与可选 `cell_type` 的字典列表。

## 怎么做

1. 校验表达矩阵非负有限、剂量非负、RDKit 合法 SMILES 与无泄漏划分，并按字典序排序细胞与基因消除顺序敏感性。
2. 调用官方 `PRnet` 的 `data._utils.Drug_dose_encoder` 生成 1024 维剂量加权 FCFP4 指纹，并将每个受药训练细胞与同细胞类型对照细胞确定性配对。
3. 实例化原生 `models.PRnet.PRnet` PGM 网络（生产默认 `n_epochs=100, batch_size=512, hidden_layer_sizes=(128,), z_dimension=64, comb_dimension=64, drug_dimension=1024`），在 CUDA 上以高斯负对数似然（`GaussianNLLLoss`）优化均值与方差分支。
4. 对每个查询化合物+剂量在目标细胞类型对照群体上执行多次蒙特卡洛潜噪声前向采样，汇总 `pred_mean`、`pred_std` 与 `delta_pred`，写出标准 `perturbation-response-profile-table` 与 `params_used.json`。

## 代码

入口为 `code/prnet_smiles_dose_response.py:run_prnet_smiles_dose_response`。通过参数 `repo_dir` 或环境变量 `PRNET_REPO_DIR` 加载官方 `Perturbation-Response-Prediction/PRnet` 仓库（零硬编码绝对路径），在 `big-ram` Windows CUDA 隔离环境（`torch 2.6.0+cu124` + `rdkit 2026.9.2`）实跑通过 8 项负面反例验证。

## 输出

产出符合 `perturbation-response-profile-table` 契约的 `perturbation_response_profile.csv/.tsv` 与 `params_used.json`。

## 参数

- `n_epochs` / `batch_size` / `lr` / `weight_decay`：生产默认 `100` / `512` / `1e-3` / `1e-8`。
- `hidden_layer_sizes` / `z_dimension` / `comb_dimension` / `drug_dimension`：生产默认 `(128,)` / `64` / `64` / `1024`。
- `n_mc_samples` / `seed`：采样次数与随机种子，生产默认 `8` / `42`。

## 上一步 / 下一步

上一步：化合物 SMILES 规范化与 log1p 归一化。下一步：送入 `perturbation-benchmark-eval` 完成 Systema 基准校验。

## 知识关联检查

输出接口 `perturbation-response-profile-table` 与 `perturbation-benchmark-eval` 及 `templates/perturbation-response-gi-panel` 结构匹配，建议同时纳入 `PerturbNet` 与 `CellFlow` 进行跨范式药物响应比对。

## 使用记录

<!-- user:start -->
<!-- user:end -->
