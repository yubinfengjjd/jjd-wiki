---
type: method
id: paper-2025-sun-hcc-cacnb1-workflow
title: HCC-CACNB1 代谢障碍分型与靶向重定位复刻流程
status: draft
method_kind: workflow
tags:
- single-cell
data_domains:
- single-cell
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
summary: 文献《Identification of CACNB1 protein as an a》纯生信方法拆解与复刻组合流程（已剔除湿实验，含正文-附加材料映射与双份代码存档）。
keywords:
- 文献复刻
- TCGA-HCC
- GSE135251
- GSE162694
- GSE83452
data_contract:
  input: 原始数据/抽样子集（TCGA-HCC, GSE135251, GSE162694, GSE83452, GSE14520, TCGA-LIHC,
    GSE136103, GSE59045, GSE167523, GSE48452, GSE61260, GSE49541, GSE130970）与文献 Methods/附加材料流程。
  output: 复用方法分支（待关联）、本地 `src/` 与 Wiki `methods/paper-2025-sun-hcc-cacnb1-workflow/code/`
    源码及复刻可视化模板。
derived_methods: []
derived_templates: []
---
# HCC-CACNB1 代谢障碍分型与靶向重定位复刻流程

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：LicenseRef-Literature-Workflow
- 引用：Identification of CACNB1 protein as an actionable therapeutic target for hepatocellular carcinoma via metabolic dysfunction analysis in liver diseases: An integrated bioinformatics and machine learning approach for precise therapy (International Journal of Biological Macromolecules, 2025) DOI: 10.1016/j.ijbiomac.2025.142315
- 标签：single-cell
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/paper-2025-sun-hcc-cacnb1-workflow/code/00_download_datasets.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/00_download_datasets.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/01_nafld_mbc_mbds_gmm.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/01_nafld_mbc_mbds_gmm.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/04_scrna_gm_cellchat_monocle.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/04_scrna_gm_cellchat_monocle.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/06_tcga_wgcna_multiomics.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/06_tcga_wgcna_multiomics.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/08a_tcga_mbds_ctrp_handoff.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/08a_tcga_mbds_ctrp_handoff.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/09_survival_77ml_dualtrack.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/09_survival_77ml_dualtrack.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/10_pancancer_32cancers_emt_rf.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/10_pancancer_32cancers_emt_rf.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/99_t2_readiness_audit.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/99_t2_readiness_audit.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/check_cadd_env.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/check_cadd_env.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/fetch_depmap_fast.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/fetch_depmap_fast.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/prepare_receptor_and_control.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/prepare_receptor_and_control.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/render_fig08j_panels.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/render_fig08j_panels.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/render_pymol_preview.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/render_pymol_preview.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/run_10drug_docking_pipeline.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/run_10drug_docking_pipeline.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/run_fig8_target_screen.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/cadd/run_fig8_target_screen.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/compose_figure.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/compose_figure.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/compose_prototype_calibration.py](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/compose_prototype_calibration.py) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/panel_spec.yaml](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/panel_spec.yaml) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/run_prototype_calibration.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/figures/run_prototype_calibration.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave2.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave2.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave3.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave3.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave4.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/primitives_wave4.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/README.md](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/README.md) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/runtime.json](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/runtime.json) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave2.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave2.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave3.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave3.R) · [methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave4.R](/files/wiki/methods/paper-2025-sun-hcc-cacnb1-workflow/code/theme_tokens_wave4.R) · 独立 Panel 脚本：共 95 个（见前端「论文复刻」面板）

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

- 受本机算力限制，采用小规模抽样/降维子集验证算法链路与出图模板（{"max_cells": 20000, "max_samples": 400, "include_supp_figures": false, "priority": ["1. 优先从原文公开 GEO/Zenodo/作者仓库抽样小规模真实子集（按分组分层抽样 <= max_cells 或单癌种队列）", "2. 若无公开原始数据或受限，停止并由作者决定使用公开同类小样本还是合成视觉近似数据"], "seed": 42}），不冒充原论文全队列统计检验。

## 输入

详见各关联分析方法与衍生模板数据契约。

## 怎么做

- **步骤 1 · 机器学习特征筛选与模型评价**：关键词 `random forest` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Fig. 10`

## 代码

- **本地工程工作区**：`<sources_root>/papers/2025-sun-hcc-cacnb1/`（`upstream_repo/` 原始镜像 + `src/` 分步源码）
- **Wiki 固定代码存档**：`methods/paper-2025-sun-hcc-cacnb1-workflow/source/`（已归档原文脚本 0 个，见 `source-manifest.json`）与 `methods/paper-2025-sun-hcc-cacnb1-workflow/code/`（已归档复刻脚本 124 个）
- 关联分析家族：待补充
- 衍生可视化模板：待补充

## 输出

各阶段分析中间表与复刻图表产物。

## 知识关联检查

workflow 页仅记录跨方法串联流程，不声明 `figure_relations` 主记录；已挂载衍生方法：待补充；衍生模板：待补充。

## 使用记录

<!-- user:start -->
<!-- user:end -->
