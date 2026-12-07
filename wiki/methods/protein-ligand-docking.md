---
type: method
id: protein-ligand-docking
title: RDKit/Meeko 三维配体准备与确定性 Vina 分子对接
status: ready
tags:
- computational-drug-design
- network-pharmacology
data_domains:
- drug-design
inputs:
- protein-structure-pocket
- ligand-library-table
outputs:
- docking-affinity-poses
render_bridges: []
source:
  kind: written
license: none
cite:
- 'Trott O, Olson AJ. AutoDock Vina: improving the speed and accuracy of docking with
  a new scoring function, efficient optimization, and multithreading. Journal of Computational
  Chemistry, 2010.'
- 'Eberhardt J, et al. AutoDock Vina 1.2.0: new docking methods, expanded force field,
  and Python bindings. Journal of Chemical Information and Modeling, 2021.'
- RDKit open-source cheminformatics toolkit.
favorite: false
method_kind: analysis
purposes:
- 分子对接与结构药物设计
summary: 对接前严格校验受体、非空配体表、合法 SMILES、三维非平面构象、正尺寸对接盒与显式随机种子；用 RDKit ETKDGv3 加 MMFF/UFF
  生成三维构象、Meeko 写 PDBQT，并以固定 seed、CPU=1 的 AutoDock Vina 输出构象、打分、几何互作摘要和参数收据。
data_contract:
  input: protein-structure-pocket 给出受体 PDBQT 与中心/尺寸均为 Å 的正尺寸对接盒；ligand-library-table
    给出唯一 drug_name 与合法 isomeric_smiles，可选合规三维 SDF。
  output: docking-affinity-poses 所需的 docking_scores.tsv、Top-1 复合物 PDB、配体构象与 params_used.json。
keywords:
- AutoDock Vina
- Meeko
- RDKit
- molecular docking
- redocking
- RMSD
- PDBQT
- deterministic seed
- protein-ligand interaction
implementations:
- id: autodock-vina-meeko
  title: RDKit/Meeko 配体准备与确定性 AutoDock Vina 对接
  impl_tier: default
  language: Python
  modality: protein-ligand structure
  source_paper: 2025-sun-hcc-cacnb1
  entrypoint: code/autodock_vina_meeko.py:run_vina_meeko_docking
  dependencies:
  - rdkit
  - pandas
  - numpy
  - meeko
  - prolif
  verification: verification/autodock-vina-meeko.json
figure_relations: []
next_steps:
- direction: 对接复合物的二维/三维互作可视化
  when: 已取得有效 Top-1 复合物并核对红对接 RMSD 与互作残基
  analysis_templates: []
  intermediate_interface: docking-affinity-poses
  viz_templates: []
---
# RDKit/Meeko 三维配体准备与确定性 Vina 分子对接

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Trott O, Olson AJ. AutoDock Vina: improving the speed and accuracy of docking with a new scoring function, efficient optimization, and multithreading. Journal of Computational Chemistry, 2010.；Eberhardt J, et al. AutoDock Vina 1.2.0: new docking methods, expanded force field, and Python bindings. Journal of Chemical Information and Modeling, 2021.；RDKit open-source cheminformatics toolkit.
- 标签：computational-drug-design、network-pharmacology
- 分析用途：分子对接与结构药物设计
- 输入接口：[[interfaces/protein-structure-pocket|受体结构清洗与对接口袋参数表]] · [[interfaces/ligand-library-table|小分子配体库 ADMET 与三维构象表]]
- 输出接口：[[interfaces/docking-affinity-poses|分子对接亲和能与构象互作汇总表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/docking-3d-2d-panel|分子对接三维口袋与二维互作组合图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/protein-ligand-docking/code/autodock_vina_meeko.py](/files/wiki/methods/protein-ligand-docking/code/autodock_vina_meeko.py)
- 下一步分析导航（Step N → Step N+1）：
  - **对接复合物的二维/三维互作可视化**（触发条件：已取得有效 Top-1 复合物并核对红对接 RMSD 与互作残基；中间表：docking-affinity-poses；分析模版：无；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

在已经定义受体结构和对接口袋后，对配体库执行可复现的 AutoDock Vina 分子对接，输出每个配体的最优 docking score、构象数、可选红对接 RMSD、残基级几何互作摘要与 Top-1 复合物文件。

## 适用

- 受体已经是清洗、质子化并转换为 PDBQT 的单链或明确多链结构。
- 对接盒中心与尺寸来自共晶配体、文献功能位点或可复现口袋检测，而不是目测填写。
- 配体具有合法异构 SMILES；若直接给预建坐标，必须是真实三维坐标而不是经平移不变奇异值证据判定的二维平面构象。
- 需要显式固定随机种子并记录 `exhaustiveness`、`num_modes`、`energy_range` 与盒子参数。

## 不适用

- 把 Vina docking score 当作实验 ΔG、Ki、IC50 或体内药效证据。
- 缺失受体 PDBQT、对接盒尺寸非正、`seed=None` 或配体 SMILES 非法时仍试图继续运行。
- 未做原生配体红对接控制却声称对接姿势已被实验结构验证。
- 把几何接触摘要替代完整 PLIP/ProLIF 互作审查或结构可视化人工复核。

## 输入

- `receptor_pdbqt`：受体 PDBQT 文件，必须存在且非空。
- `ligands_csv_or_df`：含唯一 `drug_name` 与 `isomeric_smiles` 的 DataFrame 或 CSV/TSV；可选 `conformer_3d_sdf`、`sdf_path`、`conformer_sdf` 或 `mol_block` 提供预建三维坐标。
- `pocket_box`：含 `center_x/y/z` 与正数 `size_x/y/z` 的字典，单位 Å。

## 怎么做

1. 先验失败：空配体表、非法 SMILES、缺失受体、非正盒尺寸、非正搜索参数、`seed=None`、缺失预建坐标文件或SDF 2D 标志或重原子奇异值证据支持的二维平面坐标均显式抛错，不静默丢行。
2. 无预建坐标时，用 RDKit `ETKDGv3(randomSeed=seed)` 嵌入三维构象，并优先用 MMFF94、失败时用 UFF 做能量最小化。
3. 写单配体 SDF，调用相对当前 Python 环境解析到的 `mk_prepare_ligand` 生成 PDBQT。
4. 调用相对当前 Python 环境优先解析、PATH 兜底的 `vina`；固定 `--seed`、`--cpu 1`、`exhaustiveness`、`num_modes` 与 `energy_range`。
5. 解析 `VINA RESULT` 打分和 Top-1 MODEL，严格区分真氢键（D-A ≤ 3.5 Å 且 D-H...A ≥ 130°）与其他 N/O/S 极性接触（≤ 3.5 Å），并提取疏水碳接触（≤ 4.0 Å）残基摘要，写 Top-1 复合物 PDB。
6. 写 `docking_scores.tsv` 与 `params_used.json`；参数收据记录 `seed`、`exhaustiveness`、`n_ligands_input`、`n_ligands_effective` 与完整 `pocket_box`。

## 代码

入口为 `code/autodock_vina_meeko.py:run_vina_meeko_docking`。外部 `vina` 可执行文件按“当前 Python 环境 Scripts/bin 优先、PATH 兜底”的顺序解析，不在代码或收据中写入机器绝对路径。

## 输出

输出符合 `docking-affinity-poses` 契约的 TSV；`complex_pdb_path` 为相对 `out_dir` 的可移植路径。红对接未执行时 `redock_rmsd_angstrom` 为空；若执行，要求原生配体为配体-only PDB 且分子图同构；RMSD 为原位、对称性感知重原子 RMSD，不做平移、旋转或 Kabsch 叠合。

## 参数

- `seed`：显式正整数随机种子（>=1），默认 42，禁止 `None`、布尔值、0 和负数。
- `exhaustiveness`：Vina 搜索强度，生产默认 16；小型验证可显式降低并写入收据。
- `num_modes`：输出构象数，默认 9。
- `energy_range`：输出构象能量范围，默认 3。
- `redock_native_pdb`：可选原生配体-only PDB，用于红对接 RMSD 控制。
- `require_3d_nonzero_z`：默认要求预建坐标不是全零 Z 轴二维平面构象。

## 上一步 / 下一步

上一步：完成 `protein-structure-pocket` 受体/口袋定标与 `ligand-library-table` 化学信息学校验。下一步：对 `docking-affinity-poses` 中的 Top-1 复合物进行独立互作复核和结构可视化。

## 知识关联检查

本 draft 将 docking score 限定为排序假设，不把它解释为实验亲和力；几何互作摘要使用明示阈值，正式论文图面前仍需用 PLIP/ProLIF 或结构可视化流程复核关键氢键与疏水相互作用。

## 使用记录

<!-- user:start -->
<!-- user:end -->
