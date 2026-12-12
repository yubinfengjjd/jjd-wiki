---
type: method
id: perturbnet-cinn-perturbation
title: 条件可逆神经网络化学扰动分布生成（PerturbNet）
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
- Yu H, Qian W, Song Y, Welch JD. PerturbNet predicts single-cell responses to unseen
  chemical and genetic perturbations. Molecular Systems Biology, 2025.
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 联合原生 PerturbNet 0.0.3 条件可逆流网络（ConditionalFlatCouplingFlow cINN + NLL）与 scvi-tools
  单细胞计数 VAE 及 RDKit 分子指纹编码，在 CUDA 上将未见小分子结构映射为单细胞表达分布，输出标准 perturbation-response-profile-table。
data_contract:
  input: 含非负原始计数、化合物标签列（condition，含 ctrl）与分子 SMILES 列的 AnnData（.h5ad 或内存对象）以及待预测化合物
    SMILES 查询列表。
  output: 符合 perturbation-response-profile-table 契约的 perturbation_response_profile.tsv/.csv（log1p
    期望表达尺度）与 params_used.json 收据。
keywords:
- PerturbNet
- cINN
- normalizing flow
- scVI
- chemical perturbation
- RDKit
- unseen drug prediction
implementations:
- id: perturbnet-scvi-cinn-chemical
  title: 原生 PerturbNet 0.0.3 cINN 可逆流耦合 scVI 化学扰动响应预测
  impl_tier: default
  language: Python
  modality: Single-cell chemical perturbation (counts + SMILES)
  source_paper: virtual-cell-wave2-frontier
  entrypoint: code/perturbnet_scvi_cinn_chemical.py:run_perturbnet_scvi_cinn_chemical
  dependencies:
  - PerturbNet
  - scvi-tools
  - torch
  - rdkit
  - anndata
  - scipy
  - pandas
  - numpy
  verification: verification/perturbnet-scvi-cinn-chemical.json
figure_relations: []
next_steps:
- direction: 去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）
  when: 完成未见化合物单细胞表达分布预测后，在 Systema 坐标系下评估相对简单基线的净增益
  analysis_templates:
  - methods/perturbation-benchmark-eval
  intermediate_interface: perturbation-benchmark-score-table
  viz_templates: []
---
# 条件可逆神经网络化学扰动分布生成（PerturbNet）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：GPL-3.0
- 引用：Yu H, Qian W, Song Y, Welch JD. PerturbNet predicts single-cell responses to unseen chemical and genetic perturbations. Molecular Systems Biology, 2025.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]（ready）
- 代码模板：[methods/perturbnet-cinn-perturbation/code/perturbnet_scvi_cinn_chemical.py](/files/wiki/methods/perturbnet-cinn-perturbation/code/perturbnet_scvi_cinn_chemical.py)
- 下一步分析导航（Step N → Step N+1）：
  - **去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）**（触发条件：完成未见化合物单细胞表达分布预测后，在 Systema 坐标系下评估相对简单基线的净增益；中间表：perturbation-benchmark-score-table；分析模版：methods/perturbation-benchmark-eval；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

通过条件可逆神经网络（cINN：`ConditionalFlatCouplingFlow`）在连续化学结构表征与单细胞 `scVI` 细胞状态潜空间之间建立可逆概率映射，从标准高斯先验反向采样并经 `scVI` 负二项生成解码器重构未见小分子药物诱导的单细胞转录组分布。

## 适用

- 具备单细胞药物扰动计数矩阵（如 Sci-Plex）与标准 SMILES 分子结构，需预测训练集中未曾测定的新候选小分子响应分布。
- 需同时获得药物响应均值（`pred_mean`）与单细胞异质性标准差（`pred_std`）。

## 不适用

- 缺乏原始/非负计数的已中心化负值矩阵（`scVI` 要求非负计数输入，本封装严格报错拦截）。
- 含有 RDKit 无法解析的非法 SMILES 字符串或存在 `train`/`test` 化合物泄漏。

## 输入

`adata_input` 为含非负计数、`condition_col`（须含 `control_key`）与 `smiles_col` 的 `AnnData` 或 `.h5ad` 路径；`query_compounds` 为含 `perturbation` 与有效 `SMILES` 的字典列表；可选 `custom_split` 严禁跨 `train`/`val`/`test` 重叠。

## 怎么做

1. 校验计数非负性、无 NaN、唯一 ID、RDKit 合法 SMILES 与无泄漏划分，并按字典序重排细胞与基因保证洗牌不变性。
2. 仅在训练集细胞上拟合原生 `scvi.model.SCVI`（生产默认 `scvi_n_latent=10, scvi_n_hidden=128, scvi_max_epochs=100`）提取细胞潜空间表征 `z`。
3. 以 RDKit Morgan 分子指纹为条件输入，在 CUDA 上经原生 `perturbnet.net2net.modules.flow.flatflow.ConditionalFlatCouplingFlow` 与 `NLL` 损失训练 cINN（生产默认 `cinn_n_flows=16, cinn_hidden_dim=128, cinn_epochs=100`）。
4. 对每个查询/未见化合物，通过 `flow.reverse(v, c_query)` 生成潜向量并经 `scvi_model.module.generative` 解码为期望表达后取 `log1p` 汇总均值与标准差，写出标准 `perturbation-response-profile-table` 与 `params_used.json`。

## 代码

入口为 `code/perturbnet_scvi_cinn_chemical.py:run_perturbnet_scvi_cinn_chemical`。封装直接调用原生 `PerturbNet 0.0.3` 的 PyTorch cINN 模块耦合现代 `scvi-tools 1.1.2`（绕开上游已废弃的 Python 3.7 / TensorFlow 1.15 `data_vae` 路径），已在 `big-ram` WSL2 RTX 3080 Ti CUDA 上通过全部 8 项负面反例验证。

## 输出

产出符合 `perturbation-response-profile-table` 契约的 `perturbation_response_profile.csv/.tsv`（`log1p_expected_counts` 尺度）与 `params_used.json`。

## 参数

- `scvi_n_latent` / `scvi_n_hidden` / `scvi_max_epochs`：生产默认 `10` / `128` / `100`。
- `cinn_n_flows` / `cinn_hidden_dim` / `cinn_epochs` / `fp_bits`：生产默认 `16` / `128` / `100` / `256`。
- `n_gen_samples` / `seed`：每化合物采样细胞数与随机种子，生产默认 `200` / `42`。

## 上一步 / 下一步

上一步：Sci-Plex 计数质控与 SMILES 标准化。下一步：送入 `perturbation-benchmark-eval` 完成 Systema 去偏移评估，或与 `PRnet`、`CellFlow` 交叉比对。

## 知识关联检查

输出接口 `perturbation-response-profile-table` 直接对接 `perturbation-benchmark-eval` 与 `templates/perturbation-response-gi-panel`；注意本方法输出为 `log1p_expected_counts` 尺度，与外部基准比对时须保持同一变换尺度。

## 使用记录

<!-- user:start -->
<!-- user:end -->
