---
type: method
id: celcomen-spatial-counterfactual
title: 空间微环境因果图神经网络反事实扰动（Celcomen）
status: ready
tags:
- single-cell
- machine-learning
data_domains:
- virtual-cell
inputs:
- scrna-annotated-cells
outputs:
- spatial-perturbation-comm-table
render_bridges: []
source:
  kind: written
  license: GPL-3.0
license: GPL-3.0
cite:
- 'Megas S, et al. Celcomen: causal graph neural networks for spatial transcriptomics
  and tissue counterfactuals (Teichlab/celcomen), 2024–2026.'
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 调用原生 celcomen 0.0.2（PyTorch Geometric CUDA）因果空间图神经网络（GCNConv 细胞间基因互作 + Linear
  细胞内调控与平均场配分函数 MFT），并通过 simcomen 模拟局部空间基因敲除反事实响应及邻域配受体通讯重塑与空间置换 BH-FDR，输出标准 spatial-perturbation-comm-table。
data_contract:
  input: 含非负表达矩阵、细胞类型/微环境注释（cell_type）与二维组织坐标（obsm['spatial']）的空间转录组 AnnData（.h5ad
    或内存对象），目标敲除基因 ko_gene 与可选施扰细胞类型及配受体对列表。
  output: 符合 spatial-perturbation-comm-table 契约的 spatial_perturbation_comm.tsv/.csv（含
    spatial_x/y、source/target_cell_type、feature_or_lr、baseline/perturbed/delta_score
    与空间置换 p_adj）及 params_used.json 收据。
keywords:
- Celcomen
- simcomen
- spatial transcriptomics
- virtual tissue
- counterfactual perturbation
- causal GNN
- cell-cell communication
- paracrine remodeling
implementations:
- id: celcomen-causal-spatial-gnn
  title: 原生 Celcomen 0.0.2 因果空间图神经网络与 simcomen 局部空间敲除反事实模拟
  impl_tier: default
  language: Python
  modality: Spatial transcriptomics (Visium / Xenium)
  source_paper: virtual-cell-wave2-frontier
  entrypoint: code/celcomen_causal_spatial_gnn.py:run_celcomen_causal_spatial_gnn
  dependencies:
  - celcomen
  - torch
  - torch-geometric
  - anndata
  - scipy
  - scikit-learn
  - pandas
  - numpy
  verification: verification/celcomen-causal-spatial-gnn.json
figure_relations: []
next_steps: []
---
# 空间微环境因果图神经网络反事实扰动（Celcomen）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：GPL-3.0
- 引用：Megas S, et al. Celcomen: causal graph neural networks for spatial transcriptomics and tissue counterfactuals (Teichlab/celcomen), 2024–2026.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/spatial-perturbation-comm-table|空间微环境扰动与细胞通讯重塑表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/spatial-perturbation-comm-dualslice|空间反事实扰动双切片热点与细胞间通讯重塑三联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/celcomen-spatial-counterfactual/code/celcomen_causal_spatial_gnn.py](/files/wiki/methods/celcomen-spatial-counterfactual/code/celcomen_causal_spatial_gnn.py)

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

面向空间转录组组织切片（Visium / Xenium 等），利用因果空间图神经网络（`celcomen`）分离**细胞间旁分泌基因互作矩阵（`GCNConv` `g2g`）**与**细胞内调控矩阵（`Linear` `g2g_intra`）**，并在局部组织微环境或特定细胞类型中执行反事实基因敲除模拟（`simcomen`），量化邻域 Spot/细胞间配受体通讯与空间表达的净重塑量（`delta_score`）及空间邻域置换显著性（`p_adj`）。

## 适用

- 具备带二维空间坐标（`obsm["spatial"]`）、细胞类型/生态位注释与非负基因表达矩阵的空间转录组数据。
- 需预测在特定微环境生态位（如肿瘤边缘 CAF 基质）敲除关键配体后，邻近免疫或肿瘤细胞的旁分泌通讯重塑热点。

## 不适用

- 缺乏空间坐标的纯解离 scRNA-seq 数据（请改用 `scTenifoldKnk`、`GenKI` 或 `GEARS`）。
- 存在全零表达 Spot、负值或 NaN 表达矩阵（本封装严格拦截并抛 `ValueError`，严禁静默填零）。
- 直接将平均场能量反事实偏移等同于体内湿实验干预 fold change（需结合空间扰动实验验证）。

## 输入

`adata_input` 为含非负表达、唯一 Spot/细胞 ID、细胞类型列（默认 `cell_type`）与二维空间坐标（默认 `obsm["spatial"]`）的 `AnnData` 或 `.h5ad` 路径；`ko_gene` 必须存在于 `var_names`；可选 `source_cell_type` 指定局部敲除施扰生态位，`lr_pairs` 指定待追踪配受体对列表。

## 怎么做

1. 校验表达矩阵非负有限、每 Spot 范数严格大于 0、二维坐标无缺失、ID 唯一性及 `ko_gene`/`lr_pairs` 存在性，并按字典序规范排序 Spot 与基因确保严格洗牌不变性。
2. 通过原生 `celcomen.datareaders.datareader.get_dataset_loaders` 构建空间 kNN 图并实例化 `celcomen`（生产默认 `train_epochs=200, train_lr=0.1, n_neighbors=6, zmft_scalar=0.1`），在 CUDA 上经原生 `celcomen.training_plan.train` 拟合细胞间/细胞内调控权重。
3. 冻结学得的 `g2g` 与 `g2g_intra` 注入原生 `simcomen`，在施扰生态位 Spot 将 `ko_gene` 置零并映射至球面坐标 `calc_sphex` 后执行平均场能量松弛（生产默认 `sim_epochs=50, sim_lr=1e-3`），经 `calc_gex` 恢复反事实空间表达矩阵。
4. 基于空间邻接图与 `g2g` 互作强度计算每 Spot、每配受体对的基线与反事实通讯分数及净变化 `delta_score = perturbed_score - baseline_score`，执行空间邻域置换 BH-FDR（`p_adj`），导出标准 `spatial-perturbation-comm-table` 与 `params_used.json`。

## 代码

入口为 `code/celcomen_causal_spatial_gnn.py:run_celcomen_causal_spatial_gnn`。在 `big-ram` 独立隔离环境（RTX 3080 Ti CUDA、`celcomen 0.0.2` + `torch-geometric 2.8.1` + `torch 2.6.0+cu124`）通过全部 8 项负面反例验证；当用户传入非默认 `spatial_key` 时，封装在临时 DataLoader 拷贝中自动镜像至 `obsm["spatial"]` 而不污染原对象。

## 输出

产出符合 `spatial-perturbation-comm-table` 契约的 `spatial_perturbation_comm.csv/.tsv`（与 `example/spatial-perturbation-comm-table.csv` 字节级一致）及 `params_used.json`。

## 参数

- `train_epochs` / `train_lr` / `zmft_scalar`：生产默认 `200` / `0.1` / `0.1`。
- `sim_epochs` / `sim_lr`：反事实 `simcomen` 松弛步数与学习率，生产默认 `50` / `1e-3`。
- `n_neighbors` / `neighbor_distance`：空间 kNN 邻居数与距离阈值，生产默认 `6` / `50.0`。
- `n_perm` / `seed`：空间置换次数与随机种子，生产默认 `100` / `42`。

## 上一步 / 下一步

上一步：空间转录组质控、生态位注释与二维坐标对齐。下一步：将 `spatial_perturbation_comm.csv` 送入骨架 5 空间扰动热点与微环境通讯重塑图模板可视化。

## 知识关联检查

无图原因：对应 `spatial-perturbation-comm-table` 的第 5 套空间扰动可视化骨架模板已排期由 `Viz-Director` 基于本方法产出的真实样例 CSV 打造，待模板 `ready` 后自动结构关联。

## 使用记录

<!-- user:start -->
<!-- user:end -->
