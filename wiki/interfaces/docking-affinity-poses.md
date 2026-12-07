---
type: interface
slug: docking-affinity-poses
title: 分子对接亲和能与构象互作汇总表
columns:
  receptor_id:
    type: str
    description: 受体结构唯一标识（建议含 PDB ID、链 ID 与清洗版本）
    required: true
  drug_name:
    type: str
    description: 配体/药物唯一名称或项目内唯一标识
    required: true
  vina_seed:
    type: int
    description: AutoDock Vina 显式随机种子；严禁为空
    required: true
  exhaustiveness:
    type: int
    description: Vina 搜索 exhaustiveness 参数
    required: true
  best_affinity_kcal_mol:
    type: float
    description: 最优 Vina docking score（kcal/mol 口径）
    required: true
  mode_count:
    type: int
    description: 成功解析到的 Vina 输出构象数
    required: true
  redock_rmsd_angstrom:
    type: float
    description: 原生配体红对接重原子 RMSD（Å）；未执行红对接时为空
    required: false
  n_hbonds:
    type: int
    description: 严格满足供体-H...受体几何（D-A ≤3.5 Å，D-H...A ≥130°）的真氢键数量
    required: true
  hbond_residues:
    type: str
    description: 真氢键相关受体残基列表，按链、残基名与残基号记录
    required: true
  hbond_atom_pairs:
    type: str
    description: 真氢键配体原子-受体原子对及距离/角度明细，分号分隔
    required: true
  n_polar_contacts:
    type: int
    description: 不满足真氢键几何的 N/O/S 重原子极性接触（≤3.5 Å）数量
    required: true
  polar_contacts:
    type: str
    description: 非氢键极性接触相关受体残基列表，按链、残基名与残基号记录
    required: true
  hydrophobic_residues:
    type: str
    description: 疏水接触相关受体残基列表，按链、残基名与残基号记录
    required: true
  complex_pdb_path:
    type: str
    description: 受体与 Top-1 配体构象合并复合物文件路径（相对项目目录）
    required: false
---
# 分子对接亲和能与构象互作汇总表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| receptor_id | str | 必需 | 受体结构唯一标识（建议含 PDB ID、链 ID 与清洗版本） |
| drug_name | str | 必需 | 配体/药物唯一名称或项目内唯一标识 |
| vina_seed | int | 必需 | AutoDock Vina 显式随机种子；严禁为空 |
| exhaustiveness | int | 必需 | Vina 搜索 exhaustiveness 参数 |
| best_affinity_kcal_mol | float | 必需 | 最优 Vina docking score（kcal/mol 口径） |
| mode_count | int | 必需 | 成功解析到的 Vina 输出构象数 |
| redock_rmsd_angstrom | float | 可选 | 原生配体红对接重原子 RMSD（Å）；未执行红对接时为空 |
| n_hbonds | int | 必需 | 严格满足供体-H...受体几何（D-A ≤3.5 Å，D-H...A ≥130°）的真氢键数量 |
| hbond_residues | str | 必需 | 真氢键相关受体残基列表，按链、残基名与残基号记录 |
| hbond_atom_pairs | str | 必需 | 真氢键配体原子-受体原子对及距离/角度明细，分号分隔 |
| n_polar_contacts | int | 必需 | 不满足真氢键几何的 N/O/S 重原子极性接触（≤3.5 Å）数量 |
| polar_contacts | str | 必需 | 非氢键极性接触相关受体残基列表，按链、残基名与残基号记录 |
| hydrophobic_residues | str | 必需 | 疏水接触相关受体残基列表，按链、残基名与残基号记录 |
| complex_pdb_path | str | 可选 | 受体与 Top-1 配体构象合并复合物文件路径（相对项目目录） |

- 产出方法：[[methods/protein-ligand-docking|RDKit/Meeko 三维配体准备与确定性 Vina 分子对接]]
- 读取方法：无
- 使用的模板：[[templates/docking-3d-2d-panel|分子对接三维口袋与二维互作组合图]]
<!-- facts:end -->

## 含义

记录同一受体口袋下多个配体的 AutoDock Vina 对接结果：搜索参数、最优 docking score、输出构象数、可选红对接 RMSD、残基级互作摘要以及 Top-1 复合物文件位置。

## 边界

**Vina docking score 不等于实验 ΔG、Ki 或 IC50，也不能单独证明体内药效、选择性或安全性。** 对接结果必须与红对接 RMSD 控制、口袋定义依据、互作几何阈值、配体 ADMET/PAINS 警示及独立的药理或文献证据一起解释。

<!-- user:start -->
<!-- user:end -->
