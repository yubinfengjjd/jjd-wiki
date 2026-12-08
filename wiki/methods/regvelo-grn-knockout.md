---
type: method
id: regvelo-grn-knockout
title: 剪接动力学与调控网络联合虚拟敲除（RegVelo）
status: draft
tags:
- single-cell
- machine-learning
data_domains:
- virtual-cell
inputs:
- scrna-annotated-cells
outputs:
- perturbation-vector-field-table
render_bridges: []
source:
  kind: written
  license: BSD-3-Clause
license: BSD-3-Clause
cite:
- 'Wang W, et al. RegVelo: gene-regulatory-informed dynamics of single cells. Cell,
  2026.'
favorite: false
method_kind: analysis
purposes:
- 调控网络、动力学与跨模态虚拟细胞
summary: 调用原生 RegVelo 1.0.0（PyTorch CUDA + scVelo）将剪接动力学（spliced/unspliced）神经常微分方程与先验
  TF-target 调控矩阵耦合，执行计算机内 TF 调控权重清零模拟（in_silico_block_simulation）并投影至二维扰动速度场与潜时间偏移，输出标准
  perturbation-vector-field-table。
data_contract:
  input: 含真实 spliced 与 unspliced 层的单细胞 AnnData（.h5ad 或内存对象）、先验 GRN 矩阵（genes×genes）及目标敲除调控因子
    ko_tf。
  output: 符合 perturbation-vector-field-table 契约的 perturbation_vector_field.tsv/.csv（含
    embed_1/2、delta_1/2、pseudotime、inner_product 与 fate_prob_delta）与 params_used.json
    收据。
keywords:
- RegVelo
- RNA velocity
- splicing kinetics
- Neural ODE
- in silico TF knockout
- GRN
- CellRank
- perturbation vector field
implementations:
- id: regvelo-splicing-grn-ko
  title: 原生 RegVelo 1.0.0 剪接动力学与先验 GRN 耦合虚拟敲除流场
  impl_tier: default
  language: Python
  modality: spliced/unspliced scRNA-seq + GRN
  source_paper: virtual-cell-wave1-core
  entrypoint: code/regvelo_splicing_grn_ko.py:run_regvelo_splicing_grn_ko
  dependencies:
  - regvelo
  - scvelo
  - torch
  - scanpy
  - anndata
  - scipy
  - pandas
  - numpy
  verification: verification/regvelo-splicing-grn-ko.json
figure_relations: []
next_steps:
- direction: 与 CellOracle 静态信号传播流场对比或进入 Perturb-seq 组合外推（GEARS）
  when: 剪接动力学虚拟敲除揭示关键命运决定 TF 后，交叉比对无剪接流场或预测双 TF 组合效应
  analysis_templates:
  - methods/celloracle-tf-knockout
  - methods/gears-perturbation-prediction
  intermediate_interface: perturbation-vector-field-table
  viz_templates: []
---
# 剪接动力学与调控网络联合虚拟敲除（RegVelo）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：BSD-3-Clause
- 引用：Wang W, et al. RegVelo: gene-regulatory-informed dynamics of single cells. Cell, 2026.
- 标签：single-cell、machine-learning
- 分析用途：调控网络、动力学与跨模态虚拟细胞
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-vector-field-table|扰动流场与细胞命运偏移表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-fate-vector-triptych|虚拟扰动发育流场与内积命运偏移三联图]]（draft）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/regvelo-grn-knockout/code/regvelo_splicing_grn_ko.py](/files/wiki/methods/regvelo-grn-knockout/code/regvelo_splicing_grn_ko.py)
- 下一步分析导航（Step N → Step N+1）：
  - **与 CellOracle 静态信号传播流场对比或进入 Perturb-seq 组合外推（GEARS）**（触发条件：剪接动力学虚拟敲除揭示关键命运决定 TF 后，交叉比对无剪接流场或预测双 TF 组合效应；中间表：perturbation-vector-field-table；分析模版：methods/celloracle-tf-knockout、methods/gears-perturbation-prediction；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

将连续时间 RNA 剪接动力学（spliced/unspliced Neural ODE）与先验转录因子-靶基因调控网络（GRN）联合建模，在不依赖 Perturb-seq 数据的前提下，在动力学层面模拟虚拟敲除指定 TF 调控权重后对细胞转录速度流场与发育潜时间/命运偏向的重塑效应。

## 适用

- 单细胞数据包含由 `velocyto` / `STARsolo` 产出的真实 `spliced` 与 `unspliced` 双层计数，且具备候选 TF 列表与先验调控骨架矩阵。
- 具备 Linux/WSL2 + NVIDIA CUDA 环境（如 `big-ram` WSL2 Ubuntu + RTX 3080 Ti 12 GB）。

## 不适用

- 仅有成熟 mRNA 总计数、把 total counts 复制充当 `spliced`/`unspliced` 两层（本封装主动校验并直接报错拒绝）。
- 缺乏任何先验调控边覆盖或基因集与先验 GRN 零交集。

## 输入

`adata_input` 为含 `layers["spliced"]` 与 `layers["unspliced"]` 的 `AnnData` 或 `.h5ad` 路径；`prior_grn` 为基因×基因先验调控矩阵（DataFrame、ndarray 或 CSV/TSV）；`regulators` 为候选 TF 列表；`ko_tf` 须在 `regulators` 中。

## 怎么做

1. 校验 `spliced`/`unspliced` 非负性、非 NaN 且互不相同（拦截复制假层），按字典序规范排序细胞与基因消除顺序依赖。
2. 经 `scvelo.pp.moments` 计算一阶平滑矩，将对齐后的先验调控骨架注入 `adata.uns["skeleton"]` 与 `adata.var["TF"]`。
3. 调用原生 `regvelo.REGVELOVI` 在 CUDA 上拟合剪接-调控耦合 ODE（生产默认 `max_epochs=1500, lr=0.01, lam=1.0, n_samples=30, batch_size=256`）并导出野生型速度场与潜时间。
4. 调用原生 `regvelo.tl.in_silico_block_simulation` 将目标 `ko_tf` 调控权重置为 `effects`（默认 `0.0`），计算敲除后二维嵌入速度场与野生型之差 `(delta_1, delta_2)`、参考拟时序梯度内积 `inner_product` 与潜时间偏移 `fate_prob_delta`（`params_used.fate_metric = "latent_time_shift_ko_minus_wt"`；缺失 `latent_time_velovi` 或 `latent_time_regvelo` 层时直接报错拒绝静默回退），写出标准 `perturbation-vector-field-table` 与 `params_used.json`。

## 代码

入口为 `code/regvelo_splicing_grn_ko.py:run_regvelo_splicing_grn_ko`。针对 PyTorch 2.6 `weights_only=True` 默认变更导致 `scvi-tools` 加载自身临时检查点失败的问题，在本地隔离临时目录重载期间以最小作用域启用 `TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1` 并在 `finally` 块恢复原环境变量。

## 输出

产出符合 `perturbation-vector-field-table` 契约的 `perturbation_vector_field.tsv/.csv` 与 `params_used.json`。

## 参数

- `ko_tf` / `effects`：目标虚拟敲除 TF 与保留比例（默认 `0.0` 代表完全敲除）。
- `max_epochs` / `n_samples` / `batch_size`：生产默认 `1500` / `30` / `256`。
- `soft_constraint` / `lam`：先验 GRN 软约束开关与正则强度，默认 `True` / `1.0`。

## 上一步 / 下一步

上一步：STARsolo/velocyto 剪接定量与基础单细胞聚类注释。下一步：送入 `perturbation-vector-field-table` 可视化骨架绘制扰动流线矢量场与内积偏移图。

## 知识关联检查

与 `celloracle-tf-knockout` 共同产出 `perturbation-vector-field-table`，但估计量本质不同（`RegVelo` 耦合连续时间剪接动力学 ODE 与先验 GRN；`CellOracle` 为静态 Ridge/Bagging GRN 线性信号传播），按三层边界法则独立建页。

## 使用记录

<!-- user:start -->
<!-- user:end -->
