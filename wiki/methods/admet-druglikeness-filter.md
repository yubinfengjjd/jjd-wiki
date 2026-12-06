---
type: method
id: admet-druglikeness-filter
title: 小分子 ADMET 药物相似性与结构警示过滤
status: ready
tags:
- computational-drug-design
data_domains:
- drug-design
inputs:
- ligand-library-table
outputs:
- ligand-library-table
render_bridges: []
source:
  kind: written
license: none
cite:
- RDKit open-source cheminformatics toolkit.
- Baell JB, Holloway GA. New substructure filters for removal of pan assay interference
  compounds (PAINS) from screening libraries and for their exclusion in bioassays.
  Journal of Medicinal Chemistry, 2010.
- Brenk R, et al. Lessons learnt from assembling screening libraries for drug discovery
  for neglected diseases. ChemMedChem, 2008.
favorite: false
method_kind: analysis
purposes:
- 分子对接与结构药物设计
summary: 用 RDKit 计算小分子 MW、cLogP、HBD、HBA、TPSA、可旋转键、Lipinski 违例数与 QED，并用 FilterCatalog
  标注 PAINS/Brenk 结构警示；文献复刻模式保留全部药物透明披露，原创虚拟筛选模式可按预设阈值过滤并输出漏斗计数。
data_contract:
  input: ligand-library-table 或至少含 drug_name、isomeric_smiles 两列的小分子表。
  output: 追加 ADMET/PAINS/Brenk 字段后的 ligand-library-table；params_used.json 记录输入数、有效数、结构警示计数与过滤漏斗。
keywords:
- ADMET
- PAINS
- Brenk
- Lipinski
- QED
- RDKit
- drug-likeness
- virtual screening
implementations:
- id: rdkit-admet-pains-screen
  title: RDKit ADMET 与 PAINS/Brenk 结构警示筛查
  impl_tier: default
  language: Python
  modality: small-molecule table
  source_paper: 2025-sun-hcc-cacnb1
  entrypoint: code/rdkit_admet_pains_screen.py:run_admet_pains_screen
  dependencies:
  - rdkit
  - pandas
  verification: verification/rdkit-admet-pains-screen.json
figure_relations: []
next_steps:
- direction: 三维构象准备与受体口袋分子对接
  when: 配体表完成 SMILES 校验和结构警示披露后进入结构药物设计对接
  analysis_templates:
  - methods/protein-ligand-docking
  intermediate_interface: ligand-library-table
  viz_templates: []
---
# 小分子 ADMET 药物相似性与结构警示过滤

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：RDKit open-source cheminformatics toolkit.；Baell JB, Holloway GA. New substructure filters for removal of pan assay interference compounds (PAINS) from screening libraries and for their exclusion in bioassays. Journal of Medicinal Chemistry, 2010.；Brenk R, et al. Lessons learnt from assembling screening libraries for drug discovery for neglected diseases. ChemMedChem, 2008.
- 标签：computational-drug-design
- 分析用途：分子对接与结构药物设计
- 输入接口：[[interfaces/ligand-library-table|小分子配体库 ADMET 与三维构象表]]
- 输出接口：[[interfaces/ligand-library-table|小分子配体库 ADMET 与三维构象表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/admet-druglikeness-filter|小分子 ADMET 药物相似性与结构警示过滤]]（ready）
- 代码模板：[methods/admet-druglikeness-filter/code/rdkit_admet_pains_screen.py](/files/wiki/methods/admet-druglikeness-filter/code/rdkit_admet_pains_screen.py)
- 下一步分析导航（Step N → Step N+1）：
  - **三维构象准备与受体口袋分子对接**（触发条件：配体表完成 SMILES 校验和结构警示披露后进入结构药物设计对接；中间表：ligand-library-table；分析模版：methods/protein-ligand-docking；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

在分子对接或虚拟筛选前统一小分子配体表的化学信息学卫生检查：校验异构 SMILES，计算常用 ADMET/药物相似性描述符，并用 RDKit `FilterCatalog` 标注 PAINS 与 Brenk 结构警示。

## 适用

- 文献复刻中需要透明披露老药或候选药是否命中 PAINS/Brenk，但不能擅自删除原文药物。
- 原创虚拟筛选中需要按预先声明的 PAINS 或 Lipinski 阈值过滤并报告漏斗计数。

## 不适用

- 把 QED、Lipinski 或 PAINS 警示单独当作药效、毒性或临床安全性结论。
- 输入 SMILES 缺少关键立体化学而又要求解释手性选择性结合。
- 用本方法替代实验 ADME/Tox 测定。

## 输入

`ligands_df` 为 pandas DataFrame 或 CSV/TSV 路径，至少包含 `drug_name` 与 `isomeric_smiles`；`drug_name` 必须唯一，SMILES 必须能被 RDKit 解析。空表、缺失列或畸形 SMILES 均直接报错，不做静默丢弃。

## 怎么做

1. 逐行用 RDKit 解析并校验异构 SMILES。
2. 计算 `MW`、`cLogP`、`HBD`、`HBA`、`TPSA`、`RotBonds`、`Lipinski_Violations` 与 `QED`。
3. 用 PAINS 与 Brenk 两个 `FilterCatalog` 分别标注结构警示。
4. `filter_pains=False` 时保留全部有效输入药物，仅透明披露警示；`filter_pains=True` 时剔除 PAINS 命中。`max_lipinski_violations` 可追加 Ro5 漏斗阈值。
5. 写出 `admet_pains.tsv` 与 `params_used.json`；后者记录 `n_ligands_input`、`n_ligands_effective`、`n_pains_flagged`、`n_brenk_flagged` 与过滤漏斗。

## 代码

入口为 `code/rdkit_admet_pains_screen.py:run_admet_pains_screen`。

## 输出

输出符合 `ligand-library-table` 契约的 TSV；过滤模式只写有效保留行，透明披露模式保留全部有效输入行。

## 参数

- `filter_pains`：是否剔除 PAINS 命中；默认 `False`。
- `max_lipinski_violations`：允许的 Lipinski 违例数上限；默认不过滤。

## 上一步 / 下一步

上一步：汇集含唯一名称和异构 SMILES 的小分子库。下一步：将透明披露或过滤后的 `ligand-library-table` 送入三维构象准备与分子对接。

## 知识关联检查

本 draft 只负责化学信息学卫生过滤，不把 PAINS/Brenk 命中解释为药效证据；下游对接必须另行执行三维构象检查、口袋定义与红对接控制。

## 使用记录

<!-- user:start -->
<!-- user:end -->
