---
type: interface
slug: ligand-library-table
title: 小分子配体库 ADMET 与三维构象表
columns:
  drug_name:
    type: str
    description: 配体/药物唯一名称或项目内唯一标识
    required: true
  pubchem_cid:
    type: int
    description: PubChem CID；非 PubChem 来源时为空并记录来源
    required: false
  isomeric_smiles:
    type: str
    description: 标准化异构 SMILES，保留已确定手性信息
    required: true
  mw:
    type: float
    description: 分子量 MW（Da）
    required: true
  clogp:
    type: float
    description: RDKit Crippen 计算分配系数 cLogP
    required: true
  hbd:
    type: int
    description: 氢键供体数 HBD
    required: true
  hba:
    type: int
    description: 氢键受体数 HBA
    required: true
  tpsa:
    type: float
    description: 拓扑极性表面积 TPSA（Å²）
    required: true
  rot_bonds:
    type: int
    description: 可旋转键数
    required: true
  lipinski_violations:
    type: int
    description: Lipinski 五规则违例计数
    required: true
  qed:
    type: float
    description: RDKit QED 药物相似性评分
    required: true
  pains_alert:
    type: str
    description: 是否命中 PAINS 结构警示
    required: true
  brenk_alert:
    type: str
    description: 是否命中 Brenk 结构警示
    required: true
  conformer_3d_sdf:
    type: str
    description: 经三维构象嵌入与能量最小化后的配体 SDF 路径（相对项目目录）
    required: false
  pdbqt_path:
    type: str
    description: Meeko 或等效流程生成的配体 PDBQT 路径（相对项目目录）
    required: false
---
# 小分子配体库 ADMET 与三维构象表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| drug_name | str | 必需 | 配体/药物唯一名称或项目内唯一标识 |
| pubchem_cid | int | 可选 | PubChem CID；非 PubChem 来源时为空并记录来源 |
| isomeric_smiles | str | 必需 | 标准化异构 SMILES，保留已确定手性信息 |
| mw | float | 必需 | 分子量 MW（Da） |
| clogp | float | 必需 | RDKit Crippen 计算分配系数 cLogP |
| hbd | int | 必需 | 氢键供体数 HBD |
| hba | int | 必需 | 氢键受体数 HBA |
| tpsa | float | 必需 | 拓扑极性表面积 TPSA（Å²） |
| rot_bonds | int | 必需 | 可旋转键数 |
| lipinski_violations | int | 必需 | Lipinski 五规则违例计数 |
| qed | float | 必需 | RDKit QED 药物相似性评分 |
| pains_alert | str | 必需 | 是否命中 PAINS 结构警示 |
| brenk_alert | str | 必需 | 是否命中 Brenk 结构警示 |
| conformer_3d_sdf | str | 可选 | 经三维构象嵌入与能量最小化后的配体 SDF 路径（相对项目目录） |
| pdbqt_path | str | 可选 | Meeko 或等效流程生成的配体 PDBQT 路径（相对项目目录） |

- 产出方法：[[methods/admet-druglikeness-filter|小分子 ADMET 药物相似性与结构警示过滤]]
- 读取方法：[[methods/admet-druglikeness-filter|小分子 ADMET 药物相似性与结构警示过滤]] · [[methods/protein-ligand-docking|RDKit/Meeko 三维配体准备与确定性 Vina 分子对接]]
- 使用的模板：无
<!-- facts:end -->

## 含义

结构药物设计配体库的核心表：一行一个配体，记录标准化异构 SMILES、RDKit ADMET/药物相似性描述符、PAINS/Brenk 结构警示，以及可选三维构象和 PDBQT 文件位置。

## 边界

文献复刻模式下即使命中 PAINS 或 Lipinski 违例也不得擅自删药，必须在结果表和分析记录中透明披露；原创虚拟筛选模式可按预先声明阈值过滤，并输出漏斗计数。二维平面结构不得直接当作三维构象进入对接。

<!-- user:start -->
<!-- user:end -->
