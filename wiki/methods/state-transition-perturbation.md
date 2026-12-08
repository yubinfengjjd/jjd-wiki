---
type: method
id: state-transition-perturbation
title: 细胞集 Transformer 扰动状态转移预测（Arc Institute STATE）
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
  license: NOASSERTION
license: NOASSERTION
cite:
- Adduri A, Roohani Y, Teyssier N, et al. Predicting cellular responses to perturbation
  across diverse contexts with State (ArcInstitute/state). Cell / bioRxiv, 2025–2026.
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 调用官方 Arc Institute arc-state 0.11.3 原生状态转移细胞集 Transformer（StateTransitionPerturbationModel）与
  geomloss 能量距离（Energy OT）分布损失，在 RTX 3080 Ti 12 GB CUDA 上对基线细胞集执行集合级扰动分布转移预测，输出标准
  perturbation-response-profile-table。
data_contract:
  input: 含非负表达、扰动标签列（condition，含 ctrl）的 AnnData（.h5ad 或内存对象），扰动连续嵌入字典 pert_embeddings
    与待预测扰动列表 query_perturbations。
  output: 符合 perturbation-response-profile-table 契约的 perturbation_response_profile.tsv/.csv（含
    pred_mean、ctrl_mean、delta_pred、pred_std 与可选留出真值）及 params_used.json 收据（含实测 peak_vram_mb）。
keywords:
- STATE
- Arc Institute
- State Transition
- cell-set Transformer
- energy distance
- geomloss
- virtual cell foundation model
implementations:
- id: state-tx-transformer-perturbation
  title: 原生 arc-state 0.11.3 StateTransitionPerturbationModel 细胞集 Transformer 扰动转移
  impl_tier: default
  language: Python
  modality: Single-cell perturbation (CRISPR / drug set-level transition)
  source_paper: virtual-cell-wave2-frontier
  entrypoint: code/state_tx_transformer_perturbation.py:run_state_tx_transformer_perturbation
  dependencies:
  - arc-state
  - geomloss
  - torch
  - anndata
  - scipy
  - pandas
  - numpy
  verification: verification/state-tx-transformer-perturbation.json
figure_relations: []
next_steps:
- direction: 去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）
  when: 完成细胞集扰动转移预测后，在 Systema 坐标系下验证相对 ctrl_mean/pert_mean/linear_additive 的真实净增益
  analysis_templates:
  - methods/perturbation-benchmark-eval
  intermediate_interface: perturbation-benchmark-score-table
  viz_templates: []
---
# 细胞集 Transformer 扰动状态转移预测（Arc Institute STATE）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：NOASSERTION
- 引用：Adduri A, Roohani Y, Teyssier N, et al. Predicting cellular responses to perturbation across diverse contexts with State (ArcInstitute/state). Cell / bioRxiv, 2025–2026.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]（ready）
- 代码模板：[methods/state-transition-perturbation/code/state_tx_transformer_perturbation.py](/files/wiki/methods/state-transition-perturbation/code/state_tx_transformer_perturbation.py)
- 下一步分析导航（Step N → Step N+1）：
  - **去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）**（触发条件：完成细胞集扰动转移预测后，在 Systema 坐标系下验证相对 ctrl_mean/pert_mean/linear_additive 的真实净增益；中间表：perturbation-benchmark-score-table；分析模版：methods/perturbation-benchmark-eval；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

将单细胞扰动建模为**细胞集合到细胞集合的分布转移（Set-to-Set State Transition）**：通过双向细胞集 Transformer（`StateTransitionPerturbationModel` / `GPT2BidirectionalModel`）让同一微批内多个基线对照细胞与扰动嵌入相互注意，并以分布级最优传输能量距离（`geomloss.SamplesLoss(loss="energy")`）直接对齐预测与观测扰动细胞集合，外推未见基因敲除或跨上下文扰动响应。

## 适用

- 具备多扰动单细胞数据及扰动嵌入向量，需在集合分布层面捕捉细胞群体异质性转移。
- 适合 `big-ram` RTX 3080 Ti 12 GB 显存轻量训练与推理；经 `big-ram` 实测，Arc Institute HuggingFace 公开的非门控检查点（`ST-HVG-Replogle` 471 MB、`SE-100M` 869 MB、`ST-HVG-Tahoe` 1.07 GB）均可在 12 GB 显存内加载推理，本实现支持直接在自定义 Perturb-seq 数据上训练原生 ST 模型（实测验证峰值显存仅 `33.33 MB`）。

## 不适用

- 企图在单卡 12 GB 显存上从零全量预训练亿级细胞 `SE-600M`（`se600m_epoch16.ckpt` 约 11.5 GB，需 A100/H100 节点）。
- 在存在 `train`/`test` 扰动泄漏或未运行 `perturbation-benchmark-eval` 的情况下宣称跨细胞系泛化优势。

## 输入

`adata_input` 为非负、无 NaN、含 `condition_col`（须含 `control_key`）的 `AnnData` 或 `.h5ad` 路径；`pert_embeddings` 覆盖所有训练与查询扰动且等维有限；`hidden_dim` 必须能被 `n_heads` 整除；`custom_split` 严禁跨臂重叠。

## 怎么做

1. 校验非负性、无 NaN、唯一 ID、嵌入一致性、`hidden_dim % n_heads == 0` 及无泄漏划分，并按字典序排序细胞、基因与嵌入键保证洗牌不变性。
2. 实例化原生 `state.tx.models.state_transition.StateTransitionPerturbationModel`（生产默认 `hidden_dim=256, n_layers=4, n_heads=4, cell_set_len=64, n_epochs=100, lr=1e-3, energy_blur=0.05`）与 `geomloss.SamplesLoss(loss="energy")`。
3. 按 `cell_set_len` 采样配对对照细胞集与受扰动细胞集（`padded=True` 对齐位置编码表），在 CUDA 上最小化集合能量距离损失。
4. 在推理态向模型输入对照细胞集与每个查询扰动嵌入，汇总预测基因表达均值 `pred_mean`、标准差 `pred_std` 与净变化 `delta_pred`，记录实测 `peak_vram_mb` 并导出标准 `perturbation-response-profile-table` 与 `params_used.json`。

## 代码

入口为 `code/state_tx_transformer_perturbation.py:run_state_tx_transformer_perturbation`。在 `big-ram` WSL2 Ubuntu CUDA 12.6 隔离环境（`arc-state 0.11.3` + `torch 2.9.1+cu126` + `geomloss 0.3.1` + `transformers 4.57.6`）实跑并通过 8 项负面反例验证（验证峰值显存 `33.33 MB`）。

## 输出

产出符合 `perturbation-response-profile-table` 契约的 `perturbation_response_profile.csv/.tsv` 与 `params_used.json`。

## 参数

- `hidden_dim` / `n_layers` / `n_heads` / `cell_set_len`：生产默认 `256` / `4` / `4` / `64`。
- `n_epochs` / `sets_per_pert` / `lr` / `energy_blur`：生产默认 `100` / `8` / `1e-3` / `0.05`。
- `seed`：随机种子，默认 `42`。

## 上一步 / 下一步

上一步：Perturb-seq 质控与基因/扰动嵌入准备。下一步：送入 `perturbation-benchmark-eval` 完成 Systema 去偏移与强制基线对照评估。

## 知识关联检查

输出接口 `perturbation-response-profile-table` 直接对接 `perturbation-benchmark-eval` 与 `templates/perturbation-response-gi-panel`；建议与 `GEARS`、`CellFlow`、`dbDiffusion` 同台在 Systema 坐标系下评估。

## 使用记录

<!-- user:start -->
<!-- user:end -->
