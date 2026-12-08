---
type: method
id: gears-perturbation-prediction
title: 单基因与组合扰动转录组图神经网络预测（GEARS）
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
  license: MIT
license: MIT
cite:
- Roohani Y, Huang K, Leskovec J. Predicting transcriptional outcomes of novel multigene
  perturbations with GEARS. Nature Biotechnology, 2024.
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 调用原生 cell-gears（PyTorch Geometric CUDA）双图神经网络（基因共表达图 + Gene Ontology 生物学知识图），基于
  Perturb-seq 单细胞扰动数据预测未见单基因与双基因组合扰动表达谱及相对加性模型的遗传互作（GI）协同分数，输出标准 perturbation-response-profile-table。
data_contract:
  input: 含 condition（必须含 ctrl 对照组）、cell_type 与 gene_name 的 Perturb-seq AnnData（.h5ad
    或内存对象）或 CSV/TSV，以及待预测单/双基因扰动查询列表。
  output: 符合 perturbation-response-profile-table 契约的 perturbation_response_profile.tsv/.csv（含
    pred_mean、ctrl_mean、delta_pred、可选 obs_mean/delta_obs 与组合 GI 协同分 gi_synergy_score）与
    params_used.json 收据。
keywords:
- GEARS
- Perturb-seq
- combinatorial perturbation
- genetic interaction
- GI synergy
- Graph Neural Network
- PyTorch Geometric
- Gene Ontology
implementations:
- id: gears-pyg-perturbation
  title: 原生 cell-gears PyTorch/PyG 单与双基因组合扰动预测与 GI 协同分析
  impl_tier: default
  language: Python
  modality: Perturb-seq single-cell perturbation
  source_paper: virtual-cell-wave1-core
  entrypoint: code/gears_pyg_perturbation.py:run_gears_pyg_perturbation
  dependencies:
  - cell-gears
  - torch
  - torch-geometric
  - anndata
  - scipy
  - pandas
  - numpy
  verification: verification/gears-pyg-perturbation.json
figure_relations: []
next_steps:
- direction: 去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）
  when: 完成留出测试集扰动预测后，核验 GEARS 在 Systema 坐标系下是否真实超越 ctrl_mean/pert_mean/linear_additive
    简单基线
  analysis_templates:
  - methods/perturbation-benchmark-eval
  intermediate_interface: perturbation-benchmark-score-table
  viz_templates: []
---
# 单基因与组合扰动转录组图神经网络预测（GEARS）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：MIT
- 引用：Roohani Y, Huang K, Leskovec J. Predicting transcriptional outcomes of novel multigene perturbations with GEARS. Nature Biotechnology, 2024.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]（ready）
- 代码模板：[methods/gears-perturbation-prediction/code/gears_pyg_perturbation.py](/files/wiki/methods/gears-perturbation-prediction/code/gears_pyg_perturbation.py)
- 下一步分析导航（Step N → Step N+1）：
  - **去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）**（触发条件：完成留出测试集扰动预测后，核验 GEARS 在 Systema 坐标系下是否真实超越 ctrl_mean/pert_mean/linear_additive 简单基线；中间表：perturbation-benchmark-score-table；分析模版：methods/perturbation-benchmark-eval；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

在拥有部分 Perturb-seq 单基因或组合基因扰动单细胞数据时，利用基因共表达图与 Gene Ontology（GO）先验知识双图神经网络，外推**训练集中未曾实验测定的单基因敲除**以及**双基因组合敲除转录组响应**，并量化双基因组合偏离线性加性预期的遗传互作（GI）协同或拮抗强度。

## 适用

- 具备真实 Perturb-seq 扰动矩阵（含 `ctrl` 对照细胞与多条单/组合基因扰动）与 GPU CUDA 算力（如 `big-ram` RTX 3080 Ti）。
- 需要预测未见双基因组合协同效应（epistasis / GI synergy）以缩小湿实验组合筛选空间。

## 不适用

- 仅有野生型 scRNA-seq、无任何扰动实验训练数据（请改用 `scTenifoldKnk` 或 `GenKI`）。
- 跨全新未见细胞系或小分子药物剂量外推（请查阅全景雷达中的 Wave 2 化学/跨细胞系模型）。
- 未通过 `perturbation-benchmark-eval`（Systema + 线性基线对照）直接宣称预测优于简单均值/线性模型。

## 输入

`adata_input` 为非负、无 NaN、含唯一基因/细胞名的 `AnnData`（内存或 `.h5ad`）或 CSV/TSV，且必须包含 `ctrl` 对照细胞；`query_perturbations` 为 1 基因或 2 基因查询列表（所有查询基因必须存在于输入基因集中）。自定义 `custom_split` 严禁非对照扰动跨 `train`/`val`/`test` 重叠泄漏。

## 怎么做

1. 校验矩阵非负性、唯一标识、`ctrl` 存在性与无泄漏划分支，并按字典序重排细胞与基因确保严格洗牌不变性。
2. 通过原生 `gears.PertData` 完成差异基因预计算、PyG 细胞图构建、划分切分与 DataLoader 封装。
3. 实例化原生 `gears.GEARS` 双图 GNN（生产默认 `epochs=20, hidden_size=64, batch_size=32, lr=1e-3, use_local_graphs=False`）并在 CUDA 上完成训练。
4. 调用 `gm.predict()` 预测所有目标单/双基因组合，自动补算组合各单基因预测并按 `gi_synergy_score = delta_pred(A+B) - (delta_pred(A) + delta_pred(B))` 计算遗传互作协同分数，导出标准 `perturbation-response-profile-table` 与 `params_used.json`。

## 代码

入口为 `code/gears_pyg_perturbation.py:run_gears_pyg_perturbation`。内置零侵入 `_SeriesIndexableCSR` 兼容层，使原生 `cell-gears 0.1.2` 在 `scipy >= 1.14` 与 `pandas >= 2.2` 下无需修改第三方库即可无缝运行。注意：当前入库离线合成验证运行于 `use_local_graphs=True`（严格仅基于训练集细胞构建局部共表达图，无测试集泄漏）；生产默认 `use_local_graphs=False`（原生 Gene Ontology + 共表达双图路径）需外网下载或预置本地 GO 图缓存文件。

## 输出

产出符合 `perturbation-response-profile-table` 契约的 `perturbation_response_profile.tsv/.csv` 与 `params_used.json`。

## 参数

- `epochs` / `hidden_size` / `batch_size`：生产默认 `20` / `64` / `32`。
- `use_local_graphs`：生产默认 `False`（原生 GO + 共表达双图路径，需外网或预置 GO 图缓存）；当前入库离线合成验证运行于 `True`（仅在训练集细胞上无泄漏构建局部共表达图）。
- `seed`：随机种子，默认 `42`。

## 上一步 / 下一步

上一步：Perturb-seq 质控与 log1p 归一化。下一步：将预测与留出观测表送入 `perturbation-benchmark-eval` 执行 Systema 去系统偏移评测。

## 知识关联检查

GEARS 的预测必须在 `perturbation-benchmark-eval` 下与 `ctrl_mean`/`pert_mean`/`linear_additive` 基线同台验证，防止因共享应激偏移造成虚假高相关性。

## 使用记录

<!-- user:start -->
<!-- user:end -->
