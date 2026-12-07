---
type: template
id: docking-3d-2d-panel
title: 分子对接三维口袋与二维互作组合图
status: ready
layouts: []
sources:
- methods/protein-ligand-docking
panels: []
language: python
primary_method: protein-ligand-docking
style_tier: default
craft_tier: gold
journal_style: IJBM 2025
data_domains:
- drug-design
tags:
- computational-drug-design
- network-pharmacology
chart_types:
- docking-interaction
keywords:
- molecular-docking
- PyMOL
- ProLIF
- 3D-pocket
- 2D-interaction
- LigPlot
- CACNB1
- 2025-sun-hcc-cacnb1
- 铁律7
favorite: false
---
# 分子对接三维口袋与二维互作组合图

![[templates/docking-3d-2d-panel/preview.png]]

<!-- facts:start -->
- 来源：[[methods/protein-ligand-docking|RDKit/Meeko 三维配体准备与确定性 Vina 分子对接]]
- 语言：python
- 标签：computational-drug-design、network-pharmacology
- 图型：[[chart-types/docking-interaction]]
- 输入接口：[[interfaces/docking-affinity-poses|分子对接亲和能与构象互作汇总表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/protein-ligand-docking|RDKit/Meeko 三维配体准备与确定性 Vina 分子对接]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `1–N` 个蛋白-配体分子对接 Top-1 复合物的出版级三维 + 二维联合展示（自动适配 1 列或 2 列网格；10 药 5×2 网格精确匹配 `10.70 × 8.10 in` 标杆画幅）。每张单卡由三段组成：（左）PyMOL 无头渲染蛋白三维总览（青/品红/鲑粉二级结构 + 红色配体 + 黑色 ROI 框及双梯形放大线，左侧受体轮廓水平占比经确定性紧裁剪锁定 ~13.9% 对齐原刊体量）；（中）半透明卡通三维口袋特写 + 居中配体名称与真实负号（`−`）Vina 评分标；（右）LigPlot+ 风格纯矢量 RDKit + ProLIF 2.2.3 二维互作框。严格区分 ProLIF 真化学氢键（绿色虚线与 Å 标注，仅在满足 `D–A ≤ 3.50 Å` 且 `D–H···A ≥ 130°` 时绘制）、非氢键极性接触（钢蓝睫毛弧）与疏水接触（暗红睫毛弧），遵循铁律 7A 图面纯净准则（绝不在图面印制灰色方法学免责声明）。来源于 `2025-sun-hcc-cacnb1`（Sun et al., *IJBM* 2025）T3 终审通过的 Fig 8J 原子面板体系。

## 不适用

- 严禁将图中展示的 AutoDock Vina 评分（kcal/mol）解读或宣称为实验测定结合自由能（ΔG）、解离常数（Kd/Ki）或细胞 IC50。
- 不适用于无三维原子坐标（仅有二维平面配体或仅有打分表而缺失 `complex_pdb_path` 复合物结构）的数据集；严禁以未验证的近接极性接触冒充化学氢键。
- 不得直接混装进 `bio-python` 或 `wiki-python` 运行；需在独立隔离环境 `cadd-python`（含 `pymol-open-source`、`rdkit`、`prolif`、`pymupdf`）下以无头模式（`QT_QPA_PLATFORM=offscreen`）单核执行。
- 方法学边界（受体修补、红对接 RMSD、PAINS/Brenk/Ro5 警示、消旋体 R/S 枚举及 2D 截断规则）必须写入伴随实验/图注披露文件（`runs/<fig>_notes.md`），严禁印在图面上。

## 知识关联检查

2026-12-07：归属主方法 [[methods/protein-ligand-docking|RDKit/Meeko 三维配体准备与确定性 Vina 分子对接]]，绑定标准接口 [[interfaces/docking-affinity-poses|分子对接亲和能与构象互作汇总表]]，作为 `(protein-ligand-docking, docking-interaction)` 槽位的铁律 7 `default (gold)` 模板；示例夹具取自 `2025-sun-hcc-cacnb1` 冻结 T2-CADD 资产中的 2 组真实复合物（`gabapentin-enacarbil (R)` 含 2 条 ProLIF 真氢键 + `amlodipine (S)` 含 0 条真氢键与 2 项非氢键极性接触，总计 `< 450 KB`），并在 [[scenarios/drug-discovery-cadd-playbook|CADD Phase 1 Playbook]] 挂接；当前保持 `status: draft`，待 Reviewer-QA T4 终审通过后再由主责人按门禁 `mark-ready`。

## 数据要求

### docking_poses（docking-affinity-poses.csv）：分子对接亲和能、ProLIF 残基级真氢键/极性/疏水互作、Top-1 复合物 PDB（complex_pdb_path）与匹配键级配体 SDF/MOL2（ligand_sdf_path/ligand_mol2_path，必需）汇总表；可选 display_name、best_enantiomer 列 [[interfaces/docking-affinity-poses|分子对接亲和能与构象互作汇总表]]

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

### 可覆盖的 style

- `n_cols`：`null`
- `card_width_in`：`5.1`
- `card_height_in`：`1.48`
- `dpi`：`300`
- `font_family`：`"DejaVu Sans"`
- `helix_color`：`"#00CCD9"`
- `sheet_color`：`"#C705B8"`
- `loop_color`：`"#CC8F8F"`
- `ligand_color`：`"#CC0F14"`
- `hbond_3d_color`：`"#D97706"`
- `hbond_2d_color`：`"#15803D"`
- `polar_2d_color`：`"#2563EB"`
- `hydrophobic_2d_color`：`"#C82333"`
- `cartoon_transparency`：`0.78`
- `overview_turn_y`：`8.0`
- `overview_turn_x`：`-8.0`
- `overview_zoom_buffer`：`0.4`
- `overview_cyan_fill_ratio`：`0.72`
- `max_2d_residues`：`8`
- `show_score_badge`：`true`
- `show_outer_frame`：`true`
- `show_legend_strip`：`true`
- `sort_order`：`"input"`
- `hbond_max_dist_a`：`3.5`
- `hbond_min_angle_deg`：`130.0`
- `polar_max_dist_a`：`3.5`
- `hydrophobic_max_dist_a`：`4.5`
- `export_atomic_panels`：`false`
- `title`：`""`

## 使用记录

2026-12-07：从 `2025-sun-hcc-cacnb1` T3-PASS Fig 8J 提炼入隔离 worktree，以 `cadd-python` 实跑真实 PyMOL + ProLIF 2.2.3 渲染验证与 8 项负面反例 + 确定性自测矩阵全部通过；待 T4 终审合入。

<!-- user:start -->
<!-- user:end -->
