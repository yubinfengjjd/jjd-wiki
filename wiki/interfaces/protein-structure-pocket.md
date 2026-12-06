---
type: interface
slug: protein-structure-pocket
title: 受体结构清洗与对接口袋参数表
columns:
  target_gene:
    type: str
    description: 目标蛋白编码基因符号
    required: true
  uniprot_id:
    type: str
    description: 目标蛋白 UniProt 登录号；无可靠映射时留空并说明原因
    required: false
  pdb_id:
    type: str
    description: 实验结构 RCSB PDB ID；使用 AlphaFoldDB 时填写 AF 预测标识
    required: true
  chain_id:
    type: str
    description: 保留并用于对接的受体链 ID
    required: true
  clean_pdb:
    type: str
    description: 清洗、修复并完成质子化后的受体 PDB 文件路径（相对项目目录）
    required: true
  clean_pdbqt:
    type: str
    description: 由清洗受体转换得到的 AutoDock PDBQT 文件路径（相对项目目录）
    required: true
  center_x:
    type: float
    description: 对接盒中心 X 坐标（Å）
    required: true
  center_y:
    type: float
    description: 对接盒中心 Y 坐标（Å）
    required: true
  center_z:
    type: float
    description: 对接盒中心 Z 坐标（Å）
    required: true
  size_x:
    type: float
    description: 对接盒 X 方向边长（Å，必须为正数）
    required: true
  size_y:
    type: float
    description: 对接盒 Y 方向边长（Å，必须为正数）
    required: true
  size_z:
    type: float
    description: 对接盒 Z 方向边长（Å，必须为正数）
    required: true
  pocket_basis:
    type: str
    description: 口袋定义依据（共晶配体质心、文献功能位点或 fpocket/P2Rank 等计算口袋）
    required: true
  native_ligand:
    type: str
    description: 原生共晶配体残基名或标识；无共晶配体时为空
    required: false
  redock_applicable:
    type: str
    description: 是否存在可用于红对接 RMSD 控制的原生小分子配体
    required: true
  af_pocket_mean_plddt:
    type: float
    description: AlphaFold 口袋残基平均 pLDDT；实验结构为空，低于 70 必须显著告警
    required: false
---
# 受体结构清洗与对接口袋参数表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| target_gene | str | 必需 | 目标蛋白编码基因符号 |
| uniprot_id | str | 可选 | 目标蛋白 UniProt 登录号；无可靠映射时留空并说明原因 |
| pdb_id | str | 必需 | 实验结构 RCSB PDB ID；使用 AlphaFoldDB 时填写 AF 预测标识 |
| chain_id | str | 必需 | 保留并用于对接的受体链 ID |
| clean_pdb | str | 必需 | 清洗、修复并完成质子化后的受体 PDB 文件路径（相对项目目录） |
| clean_pdbqt | str | 必需 | 由清洗受体转换得到的 AutoDock PDBQT 文件路径（相对项目目录） |
| center_x | float | 必需 | 对接盒中心 X 坐标（Å） |
| center_y | float | 必需 | 对接盒中心 Y 坐标（Å） |
| center_z | float | 必需 | 对接盒中心 Z 坐标（Å） |
| size_x | float | 必需 | 对接盒 X 方向边长（Å，必须为正数） |
| size_y | float | 必需 | 对接盒 Y 方向边长（Å，必须为正数） |
| size_z | float | 必需 | 对接盒 Z 方向边长（Å，必须为正数） |
| pocket_basis | str | 必需 | 口袋定义依据（共晶配体质心、文献功能位点或 fpocket/P2Rank 等计算口袋） |
| native_ligand | str | 可选 | 原生共晶配体残基名或标识；无共晶配体时为空 |
| redock_applicable | str | 必需 | 是否存在可用于红对接 RMSD 控制的原生小分子配体 |
| af_pocket_mean_plddt | float | 可选 | AlphaFold 口袋残基平均 pLDDT；实验结构为空，低于 70 必须显著告警 |

- 产出方法：无
- 读取方法：[[methods/protein-ligand-docking|RDKit/Meeko 三维配体准备与确定性 Vina 分子对接]]
- 使用的模板：无
<!-- facts:end -->

## 含义

面向结构药物设计的受体与口袋契约：记录目标基因、结构来源、链选择、清洗后受体文件、对接盒中心与尺寸、口袋定锚依据以及是否可执行原生配体红对接。所有结构文件路径必须写成项目内相对路径；坐标单位一律为 Å。

## 边界

实验晶体/冷冻电镜结构优先；无实验结构时才使用 AlphaFoldDB，并显式记录口袋残基局部 pLDDT。对接盒不得凭目测填写；有原生共晶配体时以其几何质心定锚并外扩，无配体时以文献功能残基或可复现口袋检测输出定锚。

<!-- user:start -->
<!-- user:end -->
