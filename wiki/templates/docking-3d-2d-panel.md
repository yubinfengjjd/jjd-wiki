---
type: template
id: docking-3d-2d-panel
title: 分子对接三维口袋与二维互作组合图
status: draft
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

### docking_poses（docking-affinity-poses.csv）：分子对接亲和能、ProLIF 残基级真氢键/极性/疏水互作与 Top-1 复合物 PDB 路径汇总表 [[interfaces/docking-affinity-poses|分子对接亲和能与构象互作汇总表]]

除 `docking-affinity-poses` 全部必需列外，本模板**强制要求**同时提供 `complex_pdb_path`（Top-1 蛋白-配体复合物 PDB）与 `ligand_sdf_path`（或 `ligand_mol2_path`，保留键级/芳香性与三维坐标的匹配配体结构；严禁静默回退到纯 PDB 猜键），渲染前自动核验重原子数、元素分子式及原地重原子 RMSD（`≤ 0.20 Å`、最大原子对 `≤ 0.35 Å`），拦截任何跨药错挂；可选读取 `display_name`（展示标题）与 `best_enantiomer`（`R`/`S` 构型标记）。

2D 框渲染遵循三项确定性化学与清晰度规则：（1）**按链号+残基名+残基号 `(chain, resname, resnum)` 去重**，多链复合物自动在图面显式标注链号（如 `C:Asn392` / `D:Asn392`），同残基多重互作按 `ProLIF 真化学氢键 > 最短距离非氢键极性接触 > ProLIF 疏水接触` 合并；（2）**原生 ProLIF 疏水阈值透传**，`hydrophobic_max_dist_a` 直接透传给 `prolif.Fingerprint(..., count=True, parameters={"Hydrophobic": {"distance": ...}})`；（3）**外围残基上限**：默认最多显示 `max_2d_residues = 8` 项（按上述优先级确定性截断），全部未合并/未截断原始原子对明细完整保留在上游 `interactions_10drugs.tsv` 或方法输出表中。

### 可覆盖的 style

- `n_cols`：`null`（`N=1` 自动 1 列、`N≥2` 自动 2 列；可设为 `1` 或 `2`）
- `card_width_in` / `card_height_in`：`5.1` / `1.48`（单药卡片物理尺寸，英寸）
- `dpi`：`300`（示例默认；期刊投稿可覆写为 `600`）
- `helix_color` / `sheet_color` / `loop_color` / `ligand_color`：`"#00CCD9"` / `"#C705B8"` / `"#CC8F8F"` / `"#CC0F14"`
- `hbond_3d_color` / `hbond_2d_color` / `polar_2d_color` / `hydrophobic_2d_color`：`"#D97706"` / `"#15803D"` / `"#2563EB"` / `"#C82333"`
- `cartoon_transparency`：`0.78`
- `overview_turn_y` / `overview_turn_x` / `overview_zoom_buffer` / `overview_cyan_fill_ratio`：`8.0` / `-8.0` / `0.4` / `0.72`
- `max_2d_residues`：`8`
- `sort_order`：`"input"`（可选 `"affinity"` 或 `"alphabetical"`）
- `show_score_badge` / `show_outer_frame` / `show_legend_strip`：`true` / `true` / `true`
- `hbond_max_dist_a` / `hbond_min_angle_deg` / `polar_max_dist_a` / `hydrophobic_max_dist_a`：`3.5` / `130.0` / `3.5` / `4.5`
- `export_atomic_panels`：`false`（设为 `true` 时同步输出逐药 `atomic_panels/fig_<drug>.{pdf,png}`）
- `title`：`""`（默认留空守铁律 7A 图面纯净）

## 使用记录

2026-12-07：从 `2025-sun-hcc-cacnb1` T3-PASS Fig 8J 提炼入隔离 worktree，以 `cadd-python` 实跑真实 PyMOL + ProLIF 2.2.3 渲染验证与 8 项负面反例 + 确定性自测矩阵全部通过；待 T4 终审合入。

<!-- user:start -->
<!-- user:end -->
