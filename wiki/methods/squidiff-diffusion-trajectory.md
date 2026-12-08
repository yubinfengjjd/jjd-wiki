---
type: method
id: squidiff-diffusion-trajectory
title: 条件扩散潜空间单细胞轨迹插值与流场偏移（Squidiff）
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
  license: MIT
license: MIT
cite:
- 'He S, et al. Squidiff: predicting cellular development and responses to perturbations
  using a diffusion model (siyuh/Squidiff). Nature Methods, 2025.'
favorite: false
method_kind: analysis
purposes:
- 调控网络、动力学与跨模态虚拟细胞
summary: 调用原生 Squidiff 1.0.8（PyTorch CUDA）语义编码器条件扩散模型与 DDIM 采样，在语义潜空间沿起点至目标态方向连续插值生成反事实状态并投影至共享二维参考流形，输出标准
  perturbation-vector-field-table。
data_contract:
  input: 含非负表达、状态/条件列（condition，含 ctrl_key 与 target_key）、细胞类型列（cell_type）、二维嵌入（obsm['X_umap']）与可选拟时序列的
    AnnData（.h5ad 或内存对象）。
  output: 符合 perturbation-vector-field-table 契约的 perturbation_vector_field.tsv/.csv（含
    embed_1/2、delta_1/2、pseudotime、inner_product 与 fate_prob_delta）及 params_used.json
    收据。
keywords:
- Squidiff
- diffusion model
- DDIM
- semantic encoder
- latent interpolation
- trajectory vector field
implementations:
- id: squidiff-ddim-latent-trajectory
  title: 原生 Squidiff 1.0.8 语义编码器 DDIM 潜空间插值与二维流场偏移
  impl_tier: default
  language: Python
  modality: Single-cell developmental / perturbation trajectory
  source_paper: virtual-cell-wave2-frontier
  entrypoint: code/squidiff_ddim_latent_trajectory.py:run_squidiff_ddim_latent_trajectory
  dependencies:
  - Squidiff
  - torch
  - anndata
  - scipy
  - scikit-learn
  - pandas
  - numpy
  verification: verification/squidiff-ddim-latent-trajectory.json
figure_relations: []
next_steps:
- direction: 与 CellOracle 或 RegVelo 扰动流场交叉验证分化方向
  when: 扩散轨迹插值给出状态转移矢量场后，与基于 GRN 或剪接动力学的流场方法进行独立交叉比对
  analysis_templates:
  - methods/celloracle-tf-knockout
  - methods/regvelo-grn-knockout
  intermediate_interface: perturbation-vector-field-table
  viz_templates: []
---
# 条件扩散潜空间单细胞轨迹插值与流场偏移（Squidiff）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：MIT
- 引用：He S, et al. Squidiff: predicting cellular development and responses to perturbations using a diffusion model (siyuh/Squidiff). Nature Methods, 2025.
- 标签：single-cell、machine-learning
- 分析用途：调控网络、动力学与跨模态虚拟细胞
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-vector-field-table|扰动流场与细胞命运偏移表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-fate-vector-triptych|虚拟扰动发育流场与内积命运偏移三联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/squidiff-diffusion-trajectory/code/squidiff_ddim_latent_trajectory.py](/files/wiki/methods/squidiff-diffusion-trajectory/code/squidiff_ddim_latent_trajectory.py)
- 下一步分析导航（Step N → Step N+1）：
  - **与 CellOracle 或 RegVelo 扰动流场交叉验证分化方向**（触发条件：扩散轨迹插值给出状态转移矢量场后，与基于 GRN 或剪接动力学的流场方法进行独立交叉比对；中间表：perturbation-vector-field-table；分析模版：methods/celloracle-tf-knockout、methods/regvelo-grn-knockout；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

利用语义编码器条件扩散模型（`Squidiff` `MLPModel` + DDIM 确定性采样）捕捉单细胞转录组在不同发育阶段或刺激条件间的连续概率流形，在语义潜空间沿 `delta_z = mean(z_target) - mean(z_ctrl)` 方向以可控插值步长 `interp_alpha` 生成过渡态细胞，并将表达位移投影至共享二维嵌入空间形成扰动流场与参考拟时序梯度内积。

## 适用

- 具备多时间点分化（如 `day0 → day4`）或对照-刺激双态单细胞数据与参考二维嵌入，希望在无 `spliced`/`unspliced` 剪接层条件下推演连续状态迁移流场。
- 需要通过调节 `interp_alpha` 探索中间过渡细胞态。

## 不适用

- 需要单基因 TF 敲除调控网络因果解释且缺乏目标扰动态观测数据（请改用 `CellOracle` 或 `RegVelo`）。
- 跨不同二维嵌入坐标系混算流场与梯度内积。

## 输入

`adata_input` 为非负、无 NaN、含唯一细胞/基因 ID、`condition_col`、`cell_type_col`、`obsm[embedding_key]` 及可选 `pseudotime_col` 的 `AnnData` 或 `.h5ad` 路径；`ctrl_key` 与 `target_key` 须互异且均存在于 `condition_col`。

## 怎么做

1. 校验表达矩阵非负有限、二维嵌入与拟时序有限性及 `ctrl_key`/`target_key` 合法性，按字典序重排细胞与基因确保洗牌不变性。
2. 对基因表达做标准化后实例化原生 `Squidiff.script_util.create_model_and_diffusion`（生产默认 `num_layers=3, num_channels=128, diffusion_steps=1000, timestep_respacing='ddim50', n_epochs=100, batch_size=64`），在 CUDA 上经 `diffusion.training_losses` 训练语义编码器与去噪网络。
3. 使用固定共享初始高斯噪声，分别以原始语义潜向量 `z_all` 与偏移潜向量 `z_mod = z_all + interp_alpha * (z_target - z_ctrl)` 执行原生 `diffusion.ddim_sample_loop` 生成基线与扰动反事实表达。
4. 在同一参考二维嵌入上以 Ridge 映射计算每细胞位移 `(delta_1, delta_2)`、拟时序梯度内积 `inner_product` 与沿目标轴投影位移 `fate_prob_delta`（`params_used.fate_metric` 显式声明），输出标准 `perturbation-vector-field-table` 与 `params_used.json`。

## 代码

入口为 `code/squidiff_ddim_latent_trajectory.py:run_squidiff_ddim_latent_trajectory`。在 `big-ram` Windows CUDA 隔离环境（`Squidiff 1.0.8` + `torch 2.6.0+cu124`）实跑并通过全部 8 项负面反例矩阵。

## 输出

产出符合 `perturbation-vector-field-table` 契约的 `perturbation_vector_field.csv/.tsv` 与 `params_used.json`。

## 参数

- `num_layers` / `num_channels` / `diffusion_steps` / `timestep_respacing`：生产默认 `3` / `128` / `1000` / `'ddim50'`。
- `n_epochs` / `batch_size` / `lr` / `interp_alpha`：生产默认 `100` / `64` / `1e-4` / `1.0`。
- `seed`：随机种子，默认 `42`。

## 上一步 / 下一步

上一步：单细胞质控、UMAP/FA2 降维与拟时序计算。下一步：使用 `templates/perturbation-fate-vector-triptych` 可视化二维扰动流线与内积偏移，并与 `CellOracle`/`RegVelo` 交叉比对。

## 知识关联检查

输出接口 `perturbation-vector-field-table` 直接匹配 `templates/perturbation-fate-vector-triptych`（ready）；须注意 `fate_prob_delta` 为 DDIM 表达位移沿目标轴投影标量（非 `CellRank` 吸收概率），已在 `params_used.fate_metric` 中透明声明。

## 使用记录

<!-- user:start -->
<!-- user:end -->
