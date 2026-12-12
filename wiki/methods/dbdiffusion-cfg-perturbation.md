---
type: method
id: dbdiffusion-cfg-perturbation
title: 无分类器引导潜空间扩散与预测赋能去偏扰动预测（dbDiffusion）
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
  license: NOASSERTION
license: NOASSERTION
cite:
- 'Shang E, et al. Predicting the unseen: a diffusion-based debiasing framework for
  transcriptional response prediction at single-cell resolution (ergan-shang/dbDiffusion).
  PNAS, 2025.'
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 调用官方 ergan-shang/dbDiffusion 原生潜空间 VAE 与无分类器引导扩散 U-Net（Cell_Unet_classifier_free
  + SpacedDiffusion），结合严格仅限训练集的预测赋能推理（PPI）去偏校正器外推未见扰动单细胞表达谱，输出标准 perturbation-response-profile-table。
data_contract:
  input: 含非负表达、扰动标签列（condition，含 ctrl）的 AnnData（.h5ad 或内存对象），各扰动连续特征嵌入字典 pert_embeddings，以及待预测未见扰动列表
    query_perturbations。
  output: 符合 perturbation-response-profile-table 契约的 perturbation_response_profile.tsv/.csv（含
    PPI 去偏后的 pred_mean、ctrl_mean、delta_pred 与 pred_std）及 params_used.json 收据。
keywords:
- dbDiffusion
- classifier-free guidance
- latent diffusion
- Prediction-Powered Inference
- debiasing
- unseen perturbation
implementations:
- id: dbdiffusion-vae-cfg-debiasing
  title: 原生 dbDiffusion 潜空间 VAE + CFG 高斯扩散与训练集 PPI 去偏扰动预测
  impl_tier: default
  language: Python
  modality: Single-cell genetic / unseen perturbation
  source_paper: virtual-cell-wave2-frontier
  entrypoint: code/dbdiffusion_vae_cfg_debiasing.py:run_dbdiffusion_vae_cfg_debiasing
  dependencies:
  - torch
  - einops
  - anndata
  - scipy
  - pandas
  - numpy
  verification: verification/dbdiffusion-vae-cfg-debiasing.json
figure_relations: []
next_steps:
- direction: 去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）
  when: 完成未见扰动去偏预测后，在 Systema 坐标系下验证相对简单基线的净提升
  analysis_templates:
  - methods/perturbation-benchmark-eval
  intermediate_interface: perturbation-benchmark-score-table
  viz_templates: []
---
# 无分类器引导潜空间扩散与预测赋能去偏扰动预测（dbDiffusion）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：NOASSERTION
- 引用：Shang E, et al. Predicting the unseen: a diffusion-based debiasing framework for transcriptional response prediction at single-cell resolution (ergan-shang/dbDiffusion). PNAS, 2025.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]（ready）
- 代码模板：[methods/dbdiffusion-cfg-perturbation/code/dbdiffusion_vae_cfg_debiasing.py](/files/wiki/methods/dbdiffusion-cfg-perturbation/code/dbdiffusion_vae_cfg_debiasing.py)
- 下一步分析导航（Step N → Step N+1）：
  - **去系统偏移基准评测与强制简单基线对照（perturbation-benchmark-eval）**（触发条件：完成未见扰动去偏预测后，在 Systema 坐标系下验证相对简单基线的净提升；中间表：perturbation-benchmark-score-table；分析模版：methods/perturbation-benchmark-eval；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

面向**训练集中从未实验测定过的未见遗传扰动**，先在单细胞表达上训练潜空间变分自编码器（`VAE`），再在潜空间训练基于扰动相似性嵌入的无分类器引导（Classifier-Free Guidance, CFG）高斯扩散网络（`Cell_Unet_classifier_free`），最后利用仅在训练集扰动上估计的预测赋能推理（Prediction-Powered Inference, PPI）偏差校正项消除生成模型系统漂移。

## 适用

- 具备多条单细胞扰动数据及扰动语义/通路相似性嵌入向量（如效应量 PCA 或基因共调控嵌入），需预测未见扰动表达谱并抑制扩散模型系统生成偏差。
- 适合作为不依赖超大规模单细胞预训练 LLM 的轻量扩散生成路线（RTX 3080 Ti 12 GB 流畅运行）。

## 不适用

- 缺乏任何跨扰动共享语义嵌入表征（无法为未见扰动提供条件向量 `class_emb`）。
- 使用测试集真值估计 PPI 去偏校正量（本封装严格仅在训练集已观测扰动上计算 `ppi_rectifier`，杜绝任何信息泄漏）。

## 输入

`adata_input` 为非负、无 NaN、含 `condition_col`（须含 `control_key`）的 `AnnData` 或 `.h5ad` 路径；`pert_embeddings` 为覆盖全部训练及查询扰动的等维有限向量字典；`query_perturbations` 为非空无重复待预测扰动名列表。

## 怎么做

1. 校验矩阵非负性、嵌入维度一致性、无重复查询及 `custom_split` 零跨臂泄漏，并按字典序重排细胞、基因与嵌入键保证洗牌不变性。
2. 仅在训练集细胞上调用官方 `dbDiffusion` 原生 `VAE.VAE_model.VAE`（`vae.train(xb)`，生产默认 `latent_dim=128, vae_epochs=100`）学习低维潜空间编码与解码器。
3. 实例化原生 `Cell_Unet_classifier_free` 与 `SpacedDiffusion`（生产默认 `hidden_num=(512,512,256,128), diffusion_steps=1000, eta=1.5, diff_epochs=100`），在 CUDA 上经 `diffusion.training_losses` 训练条件扩散去噪器。
4. 经原生 `diffusion.p_sample_loop` 与 `vae(..., return_decoded=True)` 先在训练集已见扰动上估计无泄漏 `ppi_rectifier`，再采样解码所有查询扰动并施加去偏校正，输出标准 `perturbation-response-profile-table` 与 `params_used.json`。

## 代码

入口为 `code/dbdiffusion_vae_cfg_debiasing.py:run_dbdiffusion_vae_cfg_debiasing`。通过 `repo_dir` 或环境变量 `DBDIFFUSION_REPO_DIR` 加载官方 `ergan-shang/dbDiffusion` 核心模块（零硬编码作者路径、零 `mpi4py` 单卡阻碍），已在 `big-ram` Windows CUDA 隔离环境（`torch 2.6.0+cu124` + `einops 0.8.2`）实跑并通过 8 项负面反例验证。

## 输出

产出符合 `perturbation-response-profile-table` 契约的 `perturbation_response_profile.csv/.tsv` 与 `params_used.json`（含 `ppi_rectifier_l2_norm` 审计字段）。

## 参数

- `latent_dim` / `hidden_num` / `diffusion_steps` / `eta`：生产默认 `128` / `(512, 512, 256, 128)` / `1000` / `1.5`。
- `vae_epochs` / `diff_epochs` / `batch_size` / `n_gen_samples`：生产默认 `100` / `100` / `128` / `200`。
- `use_ppi_debiasing` / `seed`：生产默认 `True` / `42`。

## 上一步 / 下一步

上一步：Perturb-seq 质控与扰动相似性嵌入构建。下一步：送入 `perturbation-benchmark-eval` 完成 Systema 去偏移与线性基线对照评测。

## 知识关联检查

输出接口 `perturbation-response-profile-table` 直接对接 `perturbation-benchmark-eval` 与 `templates/perturbation-response-gi-panel`；建议同时打开与关闭 `use_ppi_debiasing` 对比去偏净收益。

## 使用记录

<!-- user:start -->
<!-- user:end -->
