---
type: method
id: paper-2025-sun-hcc-cacnb1-workflow
title: HCC-CACNB1 代谢障碍分型与靶向重定位复刻流程
status: ready
method_kind: workflow
tags:
- single-cell
- transcriptomics
- multi-omics
- machine-learning
- computational-drug-design
data_domains:
- bulk-transcriptomics
- single-cell
- multi-omics
- clinical-prognosis
- drug-design
inputs: []
outputs: []
source:
  kind: written
license: LicenseRef-Literature-Workflow
cite:
- 'Identification of CACNB1 protein as an actionable therapeutic target for hepatocellular
  carcinoma via metabolic dysfunction analysis in liver diseases: An integrated bioinformatics
  and machine learning approach for precise therapy (International Journal of Biological
  Macromolecules, 2025) DOI: 10.1016/j.ijbiomac.2025.142315'
favorite: false
summary: 文献《Identification of CACNB1 protein as an actionable therapeutic target for
  hepatocellular carcinoma via metabolic dysfunction analysis in liver diseases》全量生信与计算药物重定位复刻组合流程（Fig.
  1–10 共 95 个计算面板 + 1 个剥离示意图 Fig. 2A；已剔除湿实验，含双份源码存档与 4 项 Phase 1 药敏/CADD 落地方法）。
keywords:
- 文献复刻
- HCC
- NAFLD
- CACNB1
- MBDS
- pRRophetic
- CTRP
- DepMap
- CERES
- AutoDock Vina
- ProLIF
- WGCNA
- Monocle2
- CellChat
- TCGA-LIHC
- GSE135251
- GSE162694
- GSE83452
- GSE136103
- GSE14520
data_contract:
  input: 公开多队列组学与结构数据（NAFLD 发现/验证队列 GSE135251、GSE162694、GSE83452、GSE59045、GSE167523、GSE48452、GSE61260、GSE49541、GSE130970、E-MEXP-3291；肝硬化单细胞
    GSE136103；TCGA-LIHC 多组学及 32 实体瘤泛癌；ICGC-LIRI-JP；GSE14520；MSK/INSERM WES；CTRP v2.0；DepMap
    21Q1；CACNB1 PDB 7VFS chain C）。
  output: 复用与新增方法分枝（bulk-expression-preprocessing, gene-set-scoring, gene-set-enrichment,
    binary-ml-benchmark, batch-integration, cell-cell-communication, trajectory-inference,
    drug-sensitivity-repositioning, survival-prognosis-analysis, depmap-ceres-target-screen,
    admet-druglikeness-filter, protein-ligand-docking）、本地 `src/` 与 Wiki `methods/paper-2025-sun-hcc-cacnb1-workflow/code/`
    源码及新建可视化模板 `docking-3d-2d-panel`。
derived_methods:
- bulk-expression-preprocessing
- gene-set-scoring
- gene-set-enrichment
- binary-ml-benchmark
- batch-integration
- cell-cell-communication
- trajectory-inference
- drug-sensitivity-repositioning
- survival-prognosis-analysis
- depmap-ceres-target-screen
- admet-druglikeness-filter
- protein-ligand-docking
derived_templates:
- docking-3d-2d-panel
---
# HCC-CACNB1 代谢障碍分型与靶向重定位复刻流程

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：LicenseRef-Literature-Workflow
- 引用：Identification of CACNB1 protein as an actionable therapeutic target for hepatocellular carcinoma via metabolic dysfunction analysis in liver diseases: An integrated bioinformatics and machine learning approach for precise therapy (International Journal of Biological Macromolecules, 2025) DOI: 10.1016/j.ijbiomac.2025.142315
- 标签：single-cell、transcriptomics、multi-omics、machine-learning、computational-drug-design
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/paper-2025-sun-hcc-cacnb1-workflow/code/00_download_datasets.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/00_download_datasets.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/01_nafld_mbc_mbds_gmm.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/01_nafld_mbc_mbds_gmm.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/04_scrna_gm_cellchat_monocle.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/04_scrna_gm_cellchat_monocle.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/06_tcga_wgcna_multiomics.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/06_tcga_wgcna_multiomics.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/08a_tcga_mbds_ctrp_handoff.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/08a_tcga_mbds_ctrp_handoff.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/09_survival_77ml_dualtrack.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/09_survival_77ml_dualtrack.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/10_pancancer_32cancers_emt_rf.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/10_pancancer_32cancers_emt_rf.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/99_t2_readiness_audit.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/99_t2_readiness_audit.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/check_cadd_env.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/check_cadd_env.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/fetch_depmap_fast.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/fetch_depmap_fast.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/prepare_receptor_and_control.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/prepare_receptor_and_control.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/render_fig08j_panels.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/render_fig08j_panels.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/render_pymol_preview.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/render_pymol_preview.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/run_10drug_docking_pipeline.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/run_10drug_docking_pipeline.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/run_fig8_target_screen.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/run_fig8_target_screen.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/compose_figure.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/compose_figure.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/compose_prototype_calibration.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/compose_prototype_calibration.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/panel_spec.yaml](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/panel_spec.yaml) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/run_prototype_calibration.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/run_prototype_calibration.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave2.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave2.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave3.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave3.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave4.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave4.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/README.md](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/README.md) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/runtime.json](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/runtime.json) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave2.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave2.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave3.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave3.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave4.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave4.R) · 独立 Panel 脚本：共 95 个（见前端「论文复刻」面板）
- 面板覆盖清单：10 张图 / 96 条面板条目（实测/补表 0、本地重算 94、代理 1、剔除湿实验 0、剔除示意图 1），引用 9 套去重模板

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

复刻文献《Identification of CACNB1 protein as an actionable therapeutic target for hepatocellular carcinoma via metabolic dysfunction analysis in liver diseases: An integrated bioinformatics and machine learning approach for precise therapy》的纯生信分析链路与全量可复刻发表级图表；已明确剔除动物/细胞湿实验部分。

## 适用

- 原文开源代码仓库：无（按 Methods 重建）
- 关联数据编号：TCGA-HCC, GSE135251, GSE162694, GSE83452, GSE14520, TCGA-LIHC, GSE136103, GSE59045, GSE167523, GSE48452, GSE61260, GSE49541, GSE130970
- 附加材料：见正文/补充引用

## 不适用

- 全量复刻 10 张计算主图（95 个计算面板；Fig. 2A 示意图按 Stage 3/Gate 1 剥离，不复刻动物/细胞湿实验）。方法学边界、非 NAFLD 剔除与 Kiel 去重口径（Fig. 2K）、5 Mb SNP6 CNV 代理（Fig. 7I）、`ICOSLG` 0 探针 NA（Fig. 7N）、AutoDock Vina + ProLIF 互作规则（Fig. 8J）与 Track A 锁模生存口径（Fig. 9）均于 `notes/fig01_notes.md`–`notes/fig10_notes.md` 诚实披露。

## 输入

详见各关联分析方法与衍生模板数据契约。

## 怎么做

- **步骤 1 · NAFLD 多队列整合、MBC1/MBC2 共识聚类、MBDS 构建与 GMM 诊断（Fig. 1–3）**：`code/01_nafld_mbc_mbds_gmm.R`，串联 ComBat 去批次、114 代谢/28 免疫/16 基因 MBDS ssGSEA、按 `Combined_NASH` 基因-MBDS Pearson 相关排序执行 `clusterProfiler::gseGO(BP)` + `aPEAR` 聚类，以及 `GSE49541` 5 折 OOF（各训练折内重做标准化与 65,535 组合特征筛选）GMM 诊断建模。
- **步骤 2 · 肝硬化单细胞整合、CellChat 与 Monocle2 拟时序（Fig. 4–5）**：`code/04_scrna_gm_cellchat_monocle.R`，串联 `GSE136103` `Cirrhotic1` 3 份分选文库 `library_gsm` Harmony 校正（`Cirrhotic4` 单列敏感性）、114 代谢随机森林、CellChat 配受体推断（Fig. 4E `SPP1`、Fig. 4F/G `ANNEXIN`/`PARs`，`TGFb` 无显著信号）、Monocle2 DDRTree 轨迹与 Mfuzz 6 动态模式。
- **步骤 3 · TCGA-LIHC WGCNA 与多组学/免疫微环境景观（Fig. 6–7）**：`code/06_tcga_wgcna_multiomics.R`，串联 `WGCNA::blockwiseModules()` + Pearson MM/GS、`clusterProfiler::enrichGO(BP)`、3 队列 WES 互斥、Sigminer 4 特征、5 Mb CNV 有符号幅度代理（`amp_proxy_score` / `del_proxy_score`）、450K 组内甲基化、CIBERSORT 22 免疫网络与 Thorsson 12 性状。
- **步骤 4 · CTRP v2.0 `pRRophetic` 药敏、DepMap CERES 靶点筛查与 CACNB1 10 药结构对接（Fig. 8）**：`code/08a_tcga_mbds_ctrp_handoff.R` + `code/cadd/`，串联原生 `pRRophetic::calcPhenotype()`、DepMap CERES + 临床表达锁定 CACNB1、RDKit ADMET/PAINS、AutoDock Vina 对接与 ProLIF/PyMOL 渲染（10 个展示构象中 3 药检出 4 个 ProLIF 真氢键，盐桥均为 `none`）。
- **步骤 5 · 77-ML 展示矩阵、Track A 锁模预后与泛癌 32 实体瘤 MBDS-EMT 关联（Fig. 9–10）**：`code/09_survival_77ml_dualtrack.R` + `code/10_pancancer_32cancers_emt_rf.R`，Fig. 9A 展示 Track A 的 77 个模型且全部有效（231/231 C-index 单元格有限；探索性 Track B 另有 75 个有效、2 个 NA），Track A 在 `GSE14520` 训练集内基于 20 个预注册候选模型、5 折 OOF 锁定 GBM 用于 `GSE14520` 训练集分层（Fig. 9B）及 `TCGA-LIHC` 与 `HCCDB18（LIRI-JP）` 外部验证（Fig. 9C–D），附 Cox PH/EPV 诊断与 9,676 例泛癌 500 树随机森林及分癌种 EMT 关联。

## 代码

- **本地工程工作区**：`<sources_root>/papers/2025-sun-hcc-cacnb1/`（`src/` 分步源码 + `01_analysis/panel_data_contract.yaml`）
- **Wiki 固定代码存档**：`methods/paper-2025-sun-hcc-cacnb1-workflow/source/`（已归档原文脚本 0 个，见 `source-manifest.json`）与 `methods/paper-2025-sun-hcc-cacnb1-workflow/code/`（已归档复刻脚本 124 个，含 95 个独立计算面板脚本）
- 关联分析家族：[[methods/bulk-expression-preprocessing]] · [[methods/gene-set-scoring]] · [[methods/gene-set-enrichment]] · [[methods/binary-ml-benchmark]] · [[methods/batch-integration]] · [[methods/cell-cell-communication]] · [[methods/trajectory-inference]] · [[methods/drug-sensitivity-repositioning]] · [[methods/survival-prognosis-analysis]] · [[methods/depmap-ceres-target-screen]] · [[methods/admet-druglikeness-filter]] · [[methods/protein-ligand-docking]]
- 衍生可视化模板：[[templates/docking-3d-2d-panel]]

## 输出

各阶段分析中间表（`01_analysis/panel_data_contract.yaml` 108/108 项冻结资产）、95 个计算面板收据（`panel-receipts.json`）、逐图方法披露档案（`notes/README.md`）与画廊预览（`gallery/2025-sun-hcc-cacnb1/`）。

## 知识关联检查

workflow 页仅记录跨方法串联流程，不声明 `figure_relations` 主记录；已挂载 12 个衍生/复用方法家族（含本篇 Phase 1 落地 4 项：`drug-sensitivity-repositioning/ctrp-prrophetic-bulk-drug`、`depmap-ceres-target-screen`、`admet-druglikeness-filter`、`protein-ligand-docking`）与 1 套新建金标模板 `templates/docking-3d-2d-panel`；95/95 计算面板脚本与 15/15 分析步骤脚本实现 100% 双向覆盖。

## 使用记录

<!-- user:start -->
<!-- user:end -->
