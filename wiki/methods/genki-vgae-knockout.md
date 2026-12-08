---
type: method
id: genki-vgae-knockout
title: 野生型变分图自编码器虚拟敲除（GenKI）
status: draft
tags:
- single-cell
- machine-learning
data_domains:
- virtual-cell
inputs:
- scrna-annotated-cells
outputs:
- virtual-ko-gene-rank-table
render_bridges: []
source:
  kind: written
  license: MIT
license: MIT
cite:
- Yang Y, Li G, Zhong Y, Xu Q, Lin YT, Roman-Campos D, Murry CE, Cai JJ. Gene knockout
  inference with variational graph autoencoder learning single-cell gene regulatory
  networks. Nucleic Acids Research, 2023.
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 仅基于野生型 scRNA-seq 数据，调用原生 GenKI 在 pcNet 调控图上训练 PyTorch Geometric 变分图自编码器（VGAE），虚拟移除靶基因节点调控边并比较
  WT vs KO 潜空间高斯分布 KL 散度与置换零分布，输出标准 virtual-ko-gene-rank-table。
data_contract:
  input: 野生型单细胞非负计数 AnnData（.h5ad 或内存对象）或基因×细胞 CSV/TSV 矩阵及目标敲除基因 ko_gene。
  output: 符合 virtual-ko-gene-rank-table 契约的 virtual_ko_gene_rank.tsv/.csv 与 params_used.json
    收据。
keywords:
- GenKI
- VGAE
- variational graph autoencoder
- virtual knockout
- in silico knockout
- PyTorch Geometric
- wild-type scRNA-seq
- KL divergence
implementations:
- id: genki-wt-vgae-ko
  title: 原生 GenKI PyTorch/PyG 野生型 VGAE 虚拟敲除与潜空间 KL 排序
  impl_tier: default
  language: Python
  modality: wild-type scRNA-seq
  source_paper: virtual-cell-wave1-core
  entrypoint: code/genki_wt_vgae_ko.py:run_genki_wt_vgae_ko
  dependencies:
  - GenKI
  - torch
  - torch-geometric
  - scanpy
  - anndata
  - scipy
  - pandas
  - numpy
  verification: verification/genki-wt-vgae-ko.json
figure_relations: []
next_steps:
- direction: 与 scTenifoldKnk 交叉验证或进入 TF 扰动流场（CellOracle）
  when: 野生型 VGAE 虚拟敲除锁定高耦合下游靶点后，验证其与流形对齐排序的一致性或分析发育流场偏移
  analysis_templates:
  - methods/sctenifoldknk-virtual-knockout
  - methods/celloracle-tf-knockout
  intermediate_interface: virtual-ko-gene-rank-table
  viz_templates: []
---
# 野生型变分图自编码器虚拟敲除（GenKI）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：MIT
- 引用：Yang Y, Li G, Zhong Y, Xu Q, Lin YT, Roman-Campos D, Murry CE, Cai JJ. Gene knockout inference with variational graph autoencoder learning single-cell gene regulatory networks. Nucleic Acids Research, 2023.
- 标签：single-cell、machine-learning
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/virtual-ko-gene-rank-table|虚拟敲除扰动基因排序表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/virtual-ko-gene-rank-lollipop|野生型虚拟敲除受扰动基因排序棒棒糖与FDR双联图]]（draft）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/genki-vgae-knockout/code/genki_wt_vgae_ko.py](/files/wiki/methods/genki-vgae-knockout/code/genki_wt_vgae_ko.py)
- 下一步分析导航（Step N → Step N+1）：
  - **与 scTenifoldKnk 交叉验证或进入 TF 扰动流场（CellOracle）**（触发条件：野生型 VGAE 虚拟敲除锁定高耦合下游靶点后，验证其与流形对齐排序的一致性或分析发育流场偏移；中间表：virtual-ko-gene-rank-table；分析模版：methods/sctenifoldknk-virtual-knockout、methods/celloracle-tf-knockout；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

在无任何 Perturb-seq 扰动训练数据时，利用深度图生成模型（变分图自编码器 VGAE）从野生型单细胞表达矩阵学习基因节点在调控网络中的高斯潜在表征；虚拟切除靶基因调控边后计算各基因潜空间分布偏移（KL 散度 / Wasserstein 距离），实现零扰动实验条件下的虚拟敲除靶基因排序。

## 适用

- 仅有野生型 scRNA-seq 表达矩阵、需要与 `scTenifoldKnk`（流形对齐）形成跨范式独立交叉验证。
- 具备 GPU CUDA 环境（如 `big-ram` RTX 3080 Ti）以加速大型基因调控图上的 VGAE 训练与置换零分布评估。

## 不适用

- 把潜空间 KL 散度直接解释为真实 CRISPR 敲除后的 log2FC 或绝对上/下调表达量。
- 在混合多种差异巨大细胞类型的全组织矩阵上未分群直接构网训练。

## 输入

`wt_input` 为非负计数/归一化 `AnnData`（内存或 `.h5ad`）或基因×细胞 CSV/TSV；`ko_gene` 必须存在于基因列表中。空矩阵、重复基因/细胞名、负值、NaN 或缺失 `ko_gene` 均直接抛 `ValueError`。

## 怎么做

1. 校验输入矩阵非负性、唯一基因/细胞名并按字典序重排保证严格洗牌不变性。
2. 构造 GenKI 规范的 `layers["norm"]`（log1p）与稀疏标准化 `X` 矩阵，调用原生 `GenKI.dataLoader.DataLoader` 构建野生型 pcNet 调控图（`wt_data`）与靶基因断边图（`ko_data`）。
3. 在 CUDA/CPU 上用原生 `GenKI.train.VGAE_trainer` 训练变分图自编码器（生产默认 `epochs=100, out_channels=2, lr=0.0007, beta=0.0001, grn_cutoff=85, n_perm=100`）。
4. 提取 WT 与 KO 潜空间均值方差 `(z_m0, z_S0)` / `(z_m1, z_S1)`，调用原生 `GenKI.utils.get_distance` 计算潜空间散度并运行 `trainer.pmt` 置换零分布，经 BH FDR 校正后排序输出标准 `virtual-ko-gene-rank-table`。

## 代码

入口为 `code/genki_wt_vgae_ko.py:run_genki_wt_vgae_ko`。

## 输出

产出 `virtual_ko_gene_rank.tsv/.csv`（符合 `virtual-ko-gene-rank-table` 接口）与 `params_used.json`（含 `n_wt_edges`、`n_ko_edges`、`device_used`、精确包版本与边界说明）。

## 参数

- `epochs`：VGAE 训练轮数，生产默认 `100`。
- `grn_cutoff`：pcNet 调控边百分位截断阈值，生产默认 `85`。
- `n_perm`：置换零分布抽样次数，生产默认 `100`。
- `distance_metric`：潜空间距离度量，默认 `'KL'`（可选 `'W2'` / `'t'`）。

## 上一步 / 下一步

上一步：单细胞质控与谱系提纯。下一步：与 `sctenifoldknk-virtual-knockout` 结果交叉比对，或送入 `virtual-ko-gene-rank-table` 可视化骨架绘制显著受扰动基因排序图。

## 知识关联检查

本方法采用 PyTorch Geometric VGAE 潜空间 KL 散度估计量，与 `sctenifoldknk-virtual-knockout`（R PCNet+CP 张量+拉普拉斯流形对齐）属不同数学估计量，故按三层边界法则独立建页。

## 使用记录

<!-- user:start -->
<!-- user:end -->
