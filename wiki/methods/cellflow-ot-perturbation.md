---
type: method
id: cellflow-ot-perturbation
title: 最优传输流匹配单细胞扰动分布生成（CellFlow）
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
  license: PolyForm-Noncommercial-1.0.0
license: PolyForm-Noncommercial-1.0.0
cite:
- Klein D, Fleck JS, Bobrovskiy D, et al. CellFlow enables generative single-cell
  phenotype modeling with flow matching (theislab/CellFlow). bioRxiv / Nature Methods,
  2025–2026.
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 在 WSL2 Ubuntu CUDA 12.6 上调用原生 Theis Lab cellflow-tools（JAX 0.12.1 + OTT-JAX
  0.6.0）最优传输流匹配模型（CellFlow solver='otfm'），在严格仅限训练集拟合的 PCA 空间将对照分布连续传输至未见扰动分布并反投影回基因空间，输出标准
  perturbation-response-profile-table。
data_contract:
  input: 含非负表达与条件列（condition，含 ctrl）的 AnnData（.h5ad 或内存对象），扰动连续嵌入字典 pert_embeddings
    与待预测查询扰动列表 query_perturbations。
  output: 符合 perturbation-response-profile-table 契约的 perturbation_response_profile.tsv/.csv（含
    pred_mean、ctrl_mean、delta_pred、pred_std 与可选留出真值）及 params_used.json 收据。
keywords:
- CellFlow
- flow matching
- optimal transport
- OTT-JAX
- JAX CUDA
- distributional perturbation prediction
implementations:
- id: cellflow-otfm-jax-perturbation
  title: 原生 CellFlow (JAX CUDA + OTT-JAX) 最优传输流匹配扰动分布预测
  impl_tier: default
  language: Python
  modality: Single-cell perturbation (chemical / genetic / combinatorial)
  source_paper: virtual-cell-wave2-frontier
  entrypoint: code/cellflow_otfm_jax_perturbation.py:run_cellflow_otfm_jax_perturbation
  dependencies:
  - cellflow-tools
  - jax
  - ott-jax
  - anndata
  - scipy
  - scikit-learn
  - pandas
  - numpy
  verification: verification/cellflow-otfm-jax-perturbation.json
figure_relations: []
next_steps:
- direction: 去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）
  when: 完成流匹配分布外推后，在 Systema 坐标系下与简单均值/线性基线比较分布距离（E-distance/MMD）与相关性
  analysis_templates:
  - methods/perturbation-benchmark-eval
  intermediate_interface: perturbation-benchmark-score-table
  viz_templates: []
---
# 最优传输流匹配单细胞扰动分布生成（CellFlow）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：PolyForm-Noncommercial-1.0.0
- 引用：Klein D, Fleck JS, Bobrovskiy D, et al. CellFlow enables generative single-cell phenotype modeling with flow matching (theislab/CellFlow). bioRxiv / Nature Methods, 2025–2026.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]（ready）
- 代码模板：[methods/cellflow-ot-perturbation/code/cellflow_otfm_jax_perturbation.py](/files/wiki/methods/cellflow-ot-perturbation/code/cellflow_otfm_jax_perturbation.py)
- 下一步分析导航（Step N → Step N+1）：
  - **去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）**（触发条件：完成流匹配分布外推后，在 Systema 坐标系下与简单均值/线性基线比较分布距离（E-distance/MMD）与相关性；中间表：perturbation-benchmark-score-table；分析模版：methods/perturbation-benchmark-eval；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

基于最优传输流匹配（Optimal Transport Flow Matching, OTFM / `ott-jax`），学习条件连续速度场将未扰动对照细胞分布连续传输到单/组合化学或遗传扰动分布，在分布层面预测未见扰动诱导的单细胞转录组均值与异质性。

## 适用

- 拥有多条件单细胞扰动数据及扰动连续特征嵌入（如药物指纹、基因嵌入或细胞因子表征），关注预测完整扰动分布（而非仅均值）。
- 具备 Linux / WSL2 + NVIDIA CUDA 12.x GPU 算力（如 `big-ram` WSL2 Ubuntu + RTX 3080 Ti 12 GB + `jax[cuda12]`）。

## 不适用

- 原生 Windows 无 WSL2 的环境（JAX CUDA 官方对原生 Windows GPU 支持极弱，必须运行于 Linux / WSL2）。
- 商业闭源用途需注意上游 `cellflow-tools` 许可证为 `PolyForm-Noncommercial-1.0.0`（学术科研友好）。

## 输入

`adata_input` 为非负、无 NaN、含唯一细胞/基因 ID 与 `condition_col`（须含 `control_key`）的 `AnnData` 或 `.h5ad` 路径；`pert_embeddings` 须覆盖所有训练及查询扰动且等维有限；`custom_split` 严禁跨 `train`/`val`/`test` 泄漏。

## 怎么做

1. 校验非负性、无 NaN、唯一 ID、嵌入一致性及无泄漏划分，并按字典序重排细胞、基因与嵌入键确保洗牌不变性。
2. 仅在训练集细胞上拟合 `PCA`（生产默认 `n_pcs=50`）构造低维连续表示 `X_pca`（杜绝测试细胞参与 PCA 方差估计泄漏），并使用非碰撞内部列注入 `CellFlow` DataManager。
3. 实例化原生 `cellflow.model.CellFlow(train_adata, solver='otfm')`，调用 `prepare_data`、`prepare_model` 与 `train`（生产默认 `condition_embedding_dim=64, hidden_dims=(256,256), decoder_dims=(256,256), num_iterations=2000, batch_size=256`）在 JAX CUDA GPU 上优化流匹配速度场。
4. 调用原生 `cf.predict` 将对照细胞分布传输至各查询扰动，经训练集 PCA `inverse_transform` 重构基因空间表达均值与标准差，输出标准 `perturbation-response-profile-table` 与 `params_used.json`。

## 代码

入口为 `code/cellflow_otfm_jax_perturbation.py:run_cellflow_otfm_jax_perturbation`。在 `big-ram` WSL2 Ubuntu CUDA 12.6 隔离环境（`cellflow-tools 0.0.11.dev0` + `jax 0.12.1 [cuda:0]` + `ott-jax 0.6.0`）实跑并通过 8 项负面反例验证。

## 输出

产出符合 `perturbation-response-profile-table` 契约的 `perturbation_response_profile.csv/.tsv` 与 `params_used.json`。

## 参数

- `solver` / `n_pcs` / `condition_embedding_dim`：生产默认 `'otfm'` / `50` / `64`。
- `hidden_dims` / `decoder_dims` / `pool_dims`：生产默认 `(256, 256)` / `(256, 256)` / `(128, 128)`。
- `num_iterations` / `batch_size` / `seed`：生产默认 `2000` / `256` / `42`。

## 上一步 / 下一步

上一步：单细胞扰动矩阵 log1p 归一化与扰动嵌入构建。下一步：送入 `perturbation-benchmark-eval` 完成 Systema 去偏移与 E-distance/MMD 分布评测。

## 知识关联检查

输出接口 `perturbation-response-profile-table` 直接对接 `perturbation-benchmark-eval` 与 `templates/perturbation-response-gi-panel`；得益于 JAX GPU 最优传输流匹配，适合与 `STATE`、`PerturbNet`、`PRnet` 同台基准评测。

## 使用记录

<!-- user:start -->
<!-- user:end -->
