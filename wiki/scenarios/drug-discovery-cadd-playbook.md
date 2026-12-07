---
type: scenario
id: drug-discovery-cadd-playbook
title: 计算药物设计与结构药理全链路决策树（CADD Phase 1 Playbook）
status: ready
data_domains:
- drug-design
picks:
- id: methods/drug-sensitivity-repositioning
  note: Step 1：体外药敏重定位与单细胞/Bulk 药物反应趋势筛查
- id: methods/depmap-ceres-target-screen
  note: Step 2：临床表达相关性与 DepMap CERES 依赖性联合可成药靶点筛选
- id: methods/admet-druglikeness-filter
  note: Step 3：RDKit 理化 ADMET、Lipinski Ro5/QED 与 PAINS/Brenk 假阳性卫生筛查
- id: methods/protein-ligand-docking
  note: Step 4：RDKit/Meeko 三维配体准备、确定性 AutoDock Vina 对接、原地 RMSD 红对接与 ProLIF 2.2.3 真氢键解析
- id: templates/docking-3d-2d-panel
  note: Step 5（gold 模板）：PyMOL 三维口袋特写 + ProLIF/RDKit 矢量二维互作多药组合图（铁律 7A 图面纯净，待 T4 终审转
    ready）
tags:
- computational-drug-design
- network-pharmacology
keywords:
- CADD
- SBDD
- 药物设计
- 分子对接
- AutoDock Vina
- DepMap
- CERES
- ADMET
- PAINS
- ProLIF
- 靶点筛选
- 药物重定位
summary: 计算药物设计与结构药理（Phase 1）端到端决策树：串联药敏重定位、临床表达∩DepMap CERES 可成药靶点发现、RDKit ADMET/PAINS
  卫生过滤到确定性 AutoDock Vina 对接、原地对称 RMSD 红对接对照与 ProLIF 真氢键解析，并明确本机 cadd-python 与 Phase
  2 算力/科学边界。
steps:
- id: cadd-step-1-repositioning
  step: 1
  title: 药敏重定位与候选药物初筛
  method_id: drug-sensitivity-repositioning
  when: 已有分子分型、风险分组或差异表达特征，需评估体外细胞系药敏趋势（CTRP/GDSC/beyondcell）并提出候选药物假设时
  inputs:
  - bulk-de-table
  - candidate-biomarker-list
  outputs:
  - subgroup-effect-table
  interface: subgroup-effect-table
  templates:
  - methods/drug-sensitivity-repositioning
  next_steps:
  - cadd-step-2-target-screen
  preconditions:
  - 细胞系药敏回归预测（AUC/IC50）仅反映体外增殖敏感性趋势，严禁宣称为真实临床疗效或给药剂量
  - CTRP/GDSC 口径须显式标注方向（CTRP 高 AUC = 低敏感性）并记录训练集与测试队列基因交集覆盖度
- id: cadd-step-2-target-screen
  step: 2
  title: 临床表达与 DepMap CERES 联合靶点筛选
  method_id: depmap-ceres-target-screen
  when: 需联合临床队列基因表达与表型/风险评分的正 Pearson 相关、DepMap CRISPR 基因效应 CERES 与表型/风险评分的负 Pearson
    相关（同时 CERES 基因效应值 < 0 提示体外细胞系增殖依赖性线索，候选是否过筛遵循方法阈值口径）并交叉可成药基因库（如 DGIdb）锁定候选靶蛋白时
  inputs:
  - candidate-biomarker-list
  outputs:
  - candidate-biomarker-list
  interface: candidate-biomarker-list
  templates:
  - methods/depmap-ceres-target-screen
  next_steps:
  - cadd-step-3-admet
  preconditions:
  - 肿瘤侧与 DepMap 侧必须先在各自完整可检验基因家族上独立计算 BH FDR，再与可成药基因集求交集，禁止子集后验压缩分母
  - 明确披露 DepMap CERES 仅反映体外肿瘤细胞系增殖依赖性，不等同于体内安全性、治疗窗或临床获益
- id: cadd-step-3-admet
  step: 3
  title: 化合物 ADMET、成药性与 PAINS/Brenk 卫生过滤
  method_id: admet-druglikeness-filter
  when: 在三维构象生成与分子对接前，对候选化合物库执行标准异构 SMILES 校验、Lipinski Ro5/QED 计算及 PAINS/Brenk 结构警示审查时
  inputs:
  - ligand-library-table
  outputs:
  - ligand-library-table
  interface: ligand-library-table
  templates:
  - methods/admet-druglikeness-filter
  next_steps:
  - cadd-step-4-docking
  preconditions:
  - 文献复刻模式（filter_pains=False）保留全部指定老药并透明披露 PAINS/Brenk/Ro5 警示；原创虚拟筛选模式（filter_pains=True）记录完整漏斗计数
  - 未指定手性中心的消旋体药物在进入对接前应显式枚举 (R)/(S) 对映体，避免单构型随机偏倚
- id: cadd-step-4-docking
  step: 4
  title: 受体准备、确定性 Vina 对接、原地红对接与 ProLIF 真氢键解析
  method_id: protein-ligand-docking
  when: 已完成靶蛋白高分辨实验结构（RCSB PDB）或高置信 AlphaFold 结构清洗加氢（OpenMM 局部松弛补建侧链并确认零非键重原子冲突、RDKit
    sanitize=True 通过）及口袋盒子定锚后，执行确定性分子对接时
  inputs:
  - protein-structure-pocket
  - ligand-library-table
  outputs:
  - docking-affinity-poses
  interface: docking-affinity-poses
  templates:
  - methods/protein-ligand-docking
  - templates/docking-3d-2d-panel
  next_steps: []
  preconditions:
  - 严禁使用二维平面配体（经去中心 SVD 校验拦截，含沿 Z 轴平移构象）直接对接；必须经 ETKDGv3 + MMFF94/UFF 最小化并核验手性守恒
  - 存在原生共晶小分子配体时必跑无叠合原地对称重原子 RMSD 红对接对照（标准 <= 2.0 Å，严禁使用 Kabsch 对齐掩盖错位）；无原生配体时须透明披露口袋依据、AF
    局部 pLDDT 及独立共晶管线对照
  - 必须锁定正整数随机种子（seed >= 1，拒收 seed=0）并通过跨进程字节一致复跑验证；真实化学氢键须由 ProLIF 2.2.3（D-A <= 3.50
    Å、DHA_angle >= 130°）判定并与非氢键 polar_contacts 严格分离
  - 严禁将 AutoDock Vina 打分（kcal/mol）宣称为实验测定结合自由能 ΔG、Ki 或 IC50
---
# 计算药物设计与结构药理全链路决策树（CADD Phase 1 Playbook）

## 什么时候用

- 课题已产出差异表达、风险评分或分子分型特征，希望沿「药敏重定位 → 可成药靶点验证 → 化合物 ADMET/PAINS 过滤 → 确定性分子对接与残基互作解析」闭环推进结构药理假设验证。
- 需要复用 `2025-sun-hcc-cacnb1` 实测验真的隔离 `cadd-python` 工具栈（RDKit、Meeko、OpenBabel、PDBFixer、OpenMM、ProLIF 2.2.3、PyMOL offscreen、AutoDock Vina v1.2.7 CLI）并满足独立 QA 门禁。

## 首选组合

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]] | L2 | ready · 可用 | Step 1：体外药敏重定位与单细胞/Bulk 药物反应趋势筛查 |
| [[methods/depmap-ceres-target-screen|DepMap CERES 依赖性与临床表达联合靶点筛选]] | L2 | ready · 可用 | Step 2：临床表达相关性与 DepMap CERES 依赖性联合可成药靶点筛选 |
| [[methods/admet-druglikeness-filter|小分子 ADMET 药物相似性与结构警示过滤]] | L2 | ready · 可用 | Step 3：RDKit 理化 ADMET、Lipinski Ro5/QED 与 PAINS/Brenk 假阳性卫生筛查 |
| [[methods/protein-ligand-docking|RDKit/Meeko 三维配体准备与确定性 Vina 分子对接]] | L2 | ready · 可用 | Step 4：RDKit/Meeko 三维配体准备、确定性 AutoDock Vina 对接、原地 RMSD 红对接与 ProLIF 2.2.3 真氢键解析 |
| [[templates/docking-3d-2d-panel|分子对接三维口袋与二维互作组合图]] | L2 | ready · 可用 | Step 5（gold 模板）：PyMOL 三维口袋特写 + ProLIF/RDKit 矢量二维互作多药组合图（铁律 7A 图面纯净，待 T4 终审转 ready） |
<!-- facts:end -->

## 算力路由与 Phase 2 扩展边界

- **本机隔离环境（`cadd-python`）**：仅用于受体局部能量最小化、`< 50` 配体的小规模对接、ADMET/PAINS、ProLIF 2.2.3 互作解析与出图（严禁在本机硬跑 MD；严禁混装入 `bio-python`、`wiki-python` 或系统 R 环境）。
- **远程算力机（`big-ram`）**：按 2026-12-06 定规，`>= 50` 配体多核批量对接，以及 OpenMM / GROMACS 显式水分子动力学长轨迹与 MM-PBSA/MM-GBSA 结合自由能计算一律路由远程算力机 `big-ram` 执行（严禁在本机硬跑 MD），完成后及时释放终端。
- **Phase 2 预留能力（尚未入库，勿虚标 ready）**：无共晶盲口袋检测（`fpocket`/`P2Rank`）、`big-ram` 远程 OpenMM / GROMACS 显式水分子动力学长轨迹与 MM-PBSA/MM-GBSA 结合自由能计算；Google Colab 仅用于高显存 AI 结构共折叠大模型（Boltz / Chai-1 / GNINA；严禁上传未脱敏私有数据或保密分子）。

## 科学红线摘要

1. **Vina 打分 ≠ 实验 ΔG / Ki / IC50**：所有对接分值仅可表述为 *in silico predicted docking score* 用于候选排序。
2. **DepMap / CTRP ≠ 临床疗效**：细胞系依赖性与药敏预测反映体外增殖脆弱性，不能外推为体内治疗窗或安全给药剂量。
3. **真氢键 ≠ 极性近接**：残基级氢键报告必须基于 `ProLIF 2.2.3` 显式供体-H···受体几何，并与非氢键 `polar_contacts` 严格区分。
4. **原地对称 RMSD 禁 Kabsch 叠合**：红对接 RMSD 必须在同一受体坐标系下原地计算，防止平移/旋转对齐掩盖构象漂移。

## 备注

<!-- user:start -->
<!-- user:end -->
