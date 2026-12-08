---
type: method
id: sctenifoldknk-virtual-knockout
title: 野生型单细胞调控网络虚拟敲除（scTenifoldKnk）
status: ready
tags:
- single-cell
data_domains:
- virtual-cell
inputs:
- scrna-annotated-cells
outputs:
- virtual-ko-gene-rank-table
render_bridges: []
source:
  kind: written
  license: GPL-2
license: GPL-2
cite:
- 'Osorio D, Zhong Y, Li G, Xu Q, Yang Y, Tian Y, Chapkin RS, Huang JZ, Cai JJ. scTenifoldKnk:
  An efficient virtual knockout tool for gene function predictions via single-cell
  gene regulatory network perturbation. Patterns, 2022.'
favorite: false
method_kind: analysis
purposes:
- 虚拟基因敲除与扰动预测
summary: 仅基于野生型单细胞计数矩阵，调用原生 R 包 scTenifoldKnk 2.0.0 构建多子采样主成分回归网络（PCNet）、CANDECOMP/PARAFAC
  张量去噪、虚拟清零靶基因调控边并执行拉普拉斯流形对齐与卡方检验，输出标准 virtual-ko-gene-rank-table。
data_contract:
  input: 野生型单细胞非负计数矩阵（matrix/dgCMatrix 或首列为唯一基因符号的 CSV/TSV）及单个目标敲除基因 ko_gene。
  output: 符合 virtual-ko-gene-rank-table 契约的 virtual_ko_gene_rank.tsv/.csv 与 params_used.json
    收据。
keywords:
- scTenifoldKnk
- virtual knockout
- in silico knockout
- PCNet
- GRN
- manifold alignment
- CP tensor decomposition
- wild-type scRNA-seq
implementations:
- id: sctenifoldknk-wt-grn-ko
  title: 原生 scTenifoldKnk 2.0.0 野生型 PCNet 张量去噪与流形对齐虚拟敲除
  impl_tier: default
  language: R
  modality: wild-type scRNA-seq
  source_paper: virtual-cell-wave1-core
  entrypoint: code/sctenifoldknk_wt_grn_ko.R:run_sctenifoldknk_wt_grn_ko
  dependencies:
  - scTenifoldKnk
  - scTenifoldNet
  - Matrix
  - jsonlite
  verification: verification/sctenifoldknk-wt-grn-ko.json
figure_relations: []
next_steps:
- direction: 转录因子虚拟敲除信号传播流场验证（CellOracle）
  when: 野生型虚拟敲除锁定关键 TF 候选后，进一步评估敲除该 TF 对分化轨迹方向的影响
  analysis_templates:
  - methods/celloracle-tf-knockout
  intermediate_interface: perturbation-vector-field-table
  viz_templates: []
---
# 野生型单细胞调控网络虚拟敲除（scTenifoldKnk）

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：GPL-2
- 引用：Osorio D, Zhong Y, Li G, Xu Q, Yang Y, Tian Y, Chapkin RS, Huang JZ, Cai JJ. scTenifoldKnk: An efficient virtual knockout tool for gene function predictions via single-cell gene regulatory network perturbation. Patterns, 2022.
- 标签：single-cell
- 分析用途：虚拟基因敲除与扰动预测
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/virtual-ko-gene-rank-table|虚拟敲除扰动基因排序表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/virtual-ko-gene-rank-lollipop|野生型虚拟敲除受扰动基因排序棒棒糖与FDR双联图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/sctenifoldknk-virtual-knockout/code/sctenifoldknk_wt_grn_ko.R](/files/wiki/methods/sctenifoldknk-virtual-knockout/code/sctenifoldknk_wt_grn_ko.R)
- 下一步分析导航（Step N → Step N+1）：
  - **转录因子虚拟敲除信号传播流场验证（CellOracle）**（触发条件：野生型虚拟敲除锁定关键 TF 候选后，进一步评估敲除该 TF 对分化轨迹方向的影响；中间表：perturbation-vector-field-table；分析模版：methods/celloracle-tf-knockout；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

在**完全没有 Perturb-seq 或 CRISPR 敲除实验数据**的前提下，仅凭野生型（WT）单细胞转录组计数矩阵预测虚拟敲除（in silico KO）指定靶基因后受重塑最显著的下游基因与功能模块，用于零扰动实验阶段的靶点机制假设筛选。

## 适用

- 仅有野生型 scRNA-seq 数据、希望快速探索敲除关键基因（尤其非 TF 信号/代谢/结构基因）的网络下游影响。
- 已完成单细胞类型注释与提纯，能够在同质谱系上下文内构建稳定共表达/PCNet 调控网络。

## 不适用

- 将流形对齐距离或 `Z`/`FC` 直接宣称为真实湿实验敲除后的上下调 log2FC。
- 未拆分细胞类型直接把全组织异质混合矩阵喂入构网（易产生由细胞比例驱动的虚假共表达边）。
- 需要同时模拟双基因组合非加性协同（GI）或小分子药物剂量响应的场景（应选 `GEARS` / Wave 2 化学扰动模型）。

## 输入

`count_matrix` 为基因×细胞非负计数矩阵（R `matrix`、`Matrix::dgCMatrix` 或首列为基因名的 CSV/TSV 文件），基因名与细胞名均须唯一且无 NaN/负值；`ko_gene` 必须存在于基因行名中，缺失即显式报错不做静默回退。

## 怎么做

1. 校验矩阵非负性、唯一基因/细胞标识与 `ko_gene` 存在性，并按规范字典序重排基因与细胞确保严格洗牌不变性。
2. 调用原生 `scTenifoldKnk::scTenifoldKnk()` 在野生型矩阵上多次随机子采样构建 PCNet 基因调控网络并经 CANDECOMP/PARAFAC 张量分解去噪。
3. 复制去噪后的野生型 GRN 并将靶基因 `ko_gene` 的出边置零构造虚拟敲除网络。
4. 用拉普拉斯特征映射执行双网络非线性流形对齐，计算各基因对齐欧氏距离 `distance`、标准化 `z_score`、`fc` 与卡方/BH FDR（`p_value`, `p_adj`）。
5. 写出 `virtual_ko_gene_rank.tsv/.csv` 与 `params_used.json`（含 `n_genes_input/effective`、`n_cells_input/effective`、精确包版本与边界说明）。

## 代码

入口为 `code/sctenifoldknk_wt_grn_ko.R:run_sctenifoldknk_wt_grn_ko`。遵循《条约 v2.0》，函数默认锁死 `n_cores = 1L`（严禁默认 `detectCores()`），同时保留顶刊生产口径（`qc = TRUE, nc_n_net = 10L, nc_n_cells = 500L, nc_n_comp = 3L, nc_q = 0.9, seed = 42L`）。

## 输出

产出符合 `virtual-ko-gene-rank-table` 契约的排序表与 `params_used.json` 收据。

## 参数

- `ko_gene`：目标虚拟敲除基因符号。
- `qc` / `nc_n_net` / `nc_n_cells` / `nc_n_comp`：生产默认 `TRUE` / `10` / `500` / `3`。
- `n_cores`：默认 `1L`（上 `big-ram` 运行大矩阵时可显式上调，本机严禁 `>2`）。
- `seed`：随机种子，默认 `42L`。

## 上一步 / 下一步

上一步：单细胞质控与细胞类型注释提纯。下一步：对排序前列基因开展通路富集，或进入 `celloracle-tf-knockout` 评估分化流场偏移。

## 知识关联检查

与 `genki-vgae-knockout`（Python PyG VGAE 潜空间敲除）互为野生型零扰动虚拟敲除的跨算法独立交叉验证；两者数学估计量不同，按三层边界法则分列独立方法页，不可混用打分。

## 使用记录

<!-- user:start -->
<!-- user:end -->
