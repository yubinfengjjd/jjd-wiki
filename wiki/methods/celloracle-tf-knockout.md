---
type: method
id: celloracle-tf-knockout
title: 转录因子虚拟敲除信号传播流场（CellOracle）
status: draft
tags:
- single-cell
data_domains:
- virtual-cell
inputs:
- scrna-annotated-cells
outputs:
- perturbation-vector-field-table
render_bridges: []
source:
  kind: written
  license: Apache-2.0
license: Apache-2.0
cite:
- Kamimoto K, Stringa B, Hoffmann CM, Jindal K, Solnica-Krezel L, Morris SA. Dissecting
  cell identity via network inference and in silico gene perturbation. Nature, 2023.
favorite: false
method_kind: analysis
purposes:
- 调控网络、动力学与跨模态虚拟细胞
summary: 调用原生 CellOracle 0.20.0 在单细胞转录组与基础 TF-target 调控网络上拟合细胞群特异 Ridge/Bagging GRN，执行多步线性信号传播（simulate_shift）并将转移概率投影至二维分化流场及拟时序梯度内积（Perturbation
  Score），输出标准 perturbation-vector-field-table。
data_contract:
  input: '含原始非负计数、细胞群注释与二维嵌入坐标的 AnnData（.h5ad 或内存对象）、基础 TF-target 调控网络（tf/target 边表或
    {target: [TFs]} 字典）及目标敲除转录因子 ko_tf。'
  output: 符合 perturbation-vector-field-table 契约的 perturbation_vector_field.tsv/.csv（含
    embed_1/2、delta_1/2、pseudotime 与 inner_product）与 params_used.json 收据。
keywords:
- CellOracle
- TF knockout
- in silico perturbation
- GRN
- signal propagation
- perturbation vector field
- Perturbation Score
- developmental trajectory
implementations:
- id: celloracle-tf-ko-field
  title: 原生 CellOracle 0.20.0 细胞群特异 GRN 信号传播与二维扰动流场
  impl_tier: default
  language: Python
  modality: scRNA-seq + base GRN / scATAC-seq
  source_paper: virtual-cell-wave1-core
  entrypoint: code/celloracle_tf_ko_field.py:run_celloracle_tf_ko_field
  dependencies:
  - celloracle
  - anndata
  - scanpy
  - scipy
  - scikit-learn
  - pandas
  - numpy
  - velocyto
  verification: verification/celloracle-tf-ko-field.json
figure_relations: []
next_steps:
- direction: 与 RegVelo 剪接动力学流场交叉验证或进入 Perturb-seq 组合外推（GEARS）
  when: CellOracle 发育梯度内积锁定阻滞/促进分化的关键 TF 后，结合剪接动力学或 Perturb-seq 组合模型验证
  analysis_templates:
  - methods/regvelo-grn-knockout
  - methods/gears-perturbation-prediction
  intermediate_interface: perturbation-vector-field-table
  viz_templates: []
---
# 转录因子虚拟敲除信号传播流场（CellOracle）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：Apache-2.0
- 引用：Kamimoto K, Stringa B, Hoffmann CM, Jindal K, Solnica-Krezel L, Morris SA. Dissecting cell identity via network inference and in silico gene perturbation. Nature, 2023.
- 标签：single-cell
- 分析用途：调控网络、动力学与跨模态虚拟细胞
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/perturbation-vector-field-table|扰动流场与细胞命运偏移表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/perturbation-fate-vector-triptych|虚拟扰动发育流场与内积命运偏移三联图]]（draft）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/celloracle-tf-knockout/code/celloracle_tf_ko_field.py](/files/wiki/methods/celloracle-tf-knockout/code/celloracle_tf_ko_field.py)
- 下一步分析导航（Step N → Step N+1）：
  - **与 RegVelo 剪接动力学流场交叉验证或进入 Perturb-seq 组合外推（GEARS）**（触发条件：CellOracle 发育梯度内积锁定阻滞/促进分化的关键 TF 后，结合剪接动力学或 Perturb-seq 组合模型验证；中间表：perturbation-vector-field-table；分析模版：methods/regvelo-grn-knockout、methods/gears-perturbation-prediction；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

结合单细胞转录组与基础转录因子-靶基因调控网络（可来自 scATAC-seq motif 扫描或先验物种基础 GRN），拟合细胞群特异线性 Ridge/Bagging GRN 并在网络上进行多步信号传播，模拟虚拟敲除或过表达指定转录因子后细胞在二维发育流形上的转移方向与发育梯度内积（Perturbation Score）。

## 适用

- 具备常规单细胞转录组原始计数、明确二维发育轨迹嵌入（UMAP / ForceAtlas2）与拟时序，即使**没有** `spliced`/`unspliced` 剪接层亦可运行。
- 需要识别驱动或阻滞特定谱系分化的主控转录因子（Master TF）。

## 不适用

- 目标敲除基因为非转录因子或不在基础 GRN 调控因子集合中（本封装严格拦截并抛 `ValueError`，严禁静默降级）。
- 在不同二维嵌入投影之间混算发育梯度与扰动流场内积。
- 将线性信号传播预测的流场箭头直接宣称为体内真实分化命运改变（须配合实验验证）。

## 输入

`adata_input` 为含非负原始计数、细胞群注释（`cluster_col`）与二维嵌入（`embedding_key`）的 `AnnData` 或 `.h5ad` 路径；`base_grn` 为含 `tf`/`target` 两列的边表（DataFrame/CSV/TSV）或 `{target_gene: [TFs]}` 字典；`ko_tf` 必须存在于过滤后的基础 GRN 调控因子中。

## 怎么做

1. 校验原始计数非负性、唯一基因/细胞名、二维嵌入有限性及 `ko_tf` 在基础 GRN 中的存在性，并按字典序重排细胞与基因确保严格洗牌不变性。
2. 统一将基础 GRN 转换为 CellOracle 原生 `{target_gene: [TFs]}` 格式，调用 `Oracle.import_anndata_as_raw_count`、`import_TF_data`、`perform_PCA` 与 `knn_imputation`。
3. 经 `get_links` + `filter_links` + `fit_GRN_for_simulation` 拟合细胞群特异 Ridge/Bagging GRN（生产默认 `alpha=10.0, bagging_number=20, n_propagation=3, n_neighbors_tp=200, n_jobs=1, seed=42`）。
4. 调用 `simulate_shift`（置 `ko_tf` 为 `perturb_value`，默认 `0.0`）、`estimate_transition_prob` 与 `calculate_embedding_shift` 计算二维扰动位移 `(delta_1, delta_2)` 及与参考拟时序梯度的内积 `inner_product`，导出标准 `perturbation-vector-field-table` 与 `params_used.json`。

## 代码

入口为 `code/celloracle_tf_ko_field.py:run_celloracle_tf_ko_field`。遵循《条约 v2.0》，默认锁死 `n_jobs = 1`；需大数据集多核加速时可在 `big-ram` WSL2 隔离环境显式传入更高 `n_jobs`。

## 输出

产出符合 `perturbation-vector-field-table` 契约的 `perturbation_vector_field.tsv/.csv` 与 `params_used.json`。

## 参数

- `ko_tf` / `perturb_value`：目标 TF 与模拟目标表达值（`0.0` 为完全虚拟敲除）。
- `n_propagation`：GRN 线性信号传播步数，生产默认 `3`。
- `alpha` / `bagging_number`：Ridge 正则强度与 Bagging 次数，生产默认 `10.0` / `20`。
- `n_jobs` / `seed`：默认 `1` / `42`。

## 上一步 / 下一步

上一步：单细胞质控、聚类、2D 嵌入与拟时序计算（及可选 scATAC-seq motif 基础 GRN 构网）。下一步：送入 `perturbation-vector-field-table` 可视化骨架绘制扰动流线图与 Perturbation Score 内积图。

## 知识关联检查

与 `regvelo-grn-knockout` 共享 `perturbation-vector-field-table` 接口但数学模型独立（无剪接静态 GRN 信号传播 vs 剪接动力学 Neural ODE），二者可形成跨模型相互印证。

## 使用记录

<!-- user:start -->
<!-- user:end -->
