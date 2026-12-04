---
type: method
id: paper-2026-wang-arthritis-cnbp-workflow
title: 泛关节炎外周血-滑膜CNBP+髓系与空间免疫互作复刻
status: ready
method_kind: workflow
tags:
- single-cell
- transcriptomics
- multi-omics
data_domains:
- single-cell
- spatial-omics
- bulk-transcriptomics
- clinical-prognosis
inputs: []
outputs: []
source:
  kind: written
license: LicenseRef-Literature-Workflow
cite:
- 'Single-cell and spatial profiling of peripheral blood and synovium unveils pro-arthritis
  CNBP+ myeloid cells (Journal of Translational Medicine, 2026) DOI: 10.1186/s12967-026-08075-4'
favorite: false
summary: 文献《Single-cell and spatial profiling of per》纯生信方法拆解与复刻组合流程（已剔除湿实验，含正文-附加材料映射与双份代码存档）。
keywords:
- 文献复刻
- spatial-transcriptomics
- arthritis
- myeloid
- cell2location
- E-MTAB-11791
- GSE155527
- GSE159117
- GSE194315
data_contract:
  input: 原始数据/抽样子集（E-MTAB-11791, GSE155527, GSE159117, GSE194315, GSE134420, GSE211584,
    E-MTAB-8322, GSE277596, GSE243917, E-MTAB-11611, E-MTAB-6141, GSE93272, GSE117769,
    GSE89408, GSE225731, GSE55235, GSE46750, GSE82107, GSE152805）与文献 Methods/附加材料流程。
  output: 复用方法分支（batch-integration, binary-ml-benchmark, trajectory-inference, regression-resampling-evaluation,
    spatial-transcriptomics-microenvironment, cell-cell-communication, cell-proportion-composition,
    differential-expression, gene-set-enrichment, gene-set-scoring, cell-type-annotation,
    doublet-detection）、本地 `src/` 与 Wiki `methods/paper-2026-wang-arthritis-cnbp-workflow/code/`
    源码及复刻可视化模板。
derived_methods:
- batch-integration
- binary-ml-benchmark
- trajectory-inference
- regression-resampling-evaluation
- spatial-transcriptomics-microenvironment
- cell-cell-communication
- cell-proportion-composition
- differential-expression
- gene-set-enrichment
- gene-set-scoring
- cell-type-annotation
- doublet-detection
derived_templates:
- ggtern-gradient-spatial-ternary
- circlize-quarterarc-multitrack-roe
- visium-compact-card-paired-box
- black-canvas-kde-umap-density
- unrooted-transcriptomic-tree-hull
- multi-cluster-strip-volcano
- functional-grouped-physical-cell-heatmap
- split-half-violin-raincloud-box
- multivar-lm-adjusted-forest
---
# 泛关节炎外周血-滑膜CNBP+髓系与空间免疫互作复刻

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：LicenseRef-Literature-Workflow
- 引用：Single-cell and spatial profiling of peripheral blood and synovium unveils pro-arthritis CNBP+ myeloid cells (Journal of Translational Medicine, 2026) DOI: 10.1186/s12967-026-08075-4
- 标签：single-cell、transcriptomics、multi-omics
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/paper-2026-wang-arthritis-cnbp-workflow/code/00_pii_gate.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/00_pii_gate.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/00b_update_cohort_manifest.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/00b_update_cohort_manifest.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/01_audit_dedup_biostudies.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/01_audit_dedup_biostudies.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/01b_fetch_biostudies.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/01b_fetch_biostudies.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/01b_fetch_ebi_complete.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/01b_fetch_ebi_complete.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/02a_fix_and_audit_qc.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/02a_fix_and_audit_qc.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/02a_sc_s1_s2_per_dataset.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/02a_sc_s1_s2_per_dataset.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/02b_sc_s3_s4_s5_atlas.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/02b_sc_s3_s4_s5_atlas.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/02c_rogue_sweep.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/02c_rogue_sweep.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/02d_rogue_gse243917.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/02d_rogue_gse243917.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/03_sc_s12_validation.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/03_sc_s12_validation.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/03b_val_gse243917_h5ad.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/03b_val_gse243917_h5ad.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/05_bulk_s12.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/05_bulk_s12.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/06_s6_s7_s8_s9_myeloid.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/06_s6_s7_s8_s9_myeloid.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/06b_s9_viper_full_only.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/06b_s9_viper_full_only.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/07_s10_s11_traj_cellchat.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/07_s10_s11_traj_cellchat.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/07b_run_cytotrace2.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/07b_run_cytotrace2.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/07b_s10_cytotrace2.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/07b_s10_cytotrace2.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/07c_s11_cellchat_only.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/07c_s11_cellchat_only.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/08_s12_clinical_closure.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/08_s12_clinical_closure.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/09_s13_s14_spatial_gpu.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/09_s13_s14_spatial_gpu.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/09a_export_syn_ref_for_c2l.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/09a_export_syn_ref_for_c2l.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/09b_s13_bayesspace_sce.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/09b_s13_bayesspace_sce.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/09c_s14_spottedpy_perm.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/09c_s14_spottedpy_perm.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/11_verify_t2_gates.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/11_verify_t2_gates.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/12_planA_backfill_r.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/12_planA_backfill_r.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/12a_visium_ssgsea_only.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/12a_visium_ssgsea_only.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/12b_spottedpy_ssgsea.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/12b_spottedpy_ssgsea.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/12c_assert_panel_contract.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/12c_assert_panel_contract.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/13_fig7j_21genes_extract.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/13_fig7j_21genes_extract.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_sfig11_fix_source_json.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_sfig11_fix_source_json.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_stage7a_curation_table.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_stage7a_curation_table.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave1_source_json.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave1_source_json.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave2_source_json.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave2_source_json.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave3_source_json.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave3_source_json.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave4a_source_json.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave4a_source_json.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave4b_fix_source_json.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave4b_fix_source_json.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave4b_source_json.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/build_wave4b_source_json.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig01.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig01.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig02.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig02.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig03.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig03.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig04.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig04.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig05.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig05.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig06.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig06.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig07.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig07.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig08.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_fig08.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig01.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig01.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig02.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig02.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig03.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig03.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig04.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig04.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig05.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig05.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig06.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig06.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig07.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig07.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig08.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig08.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig09.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig09.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig10.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig10.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig11.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig11.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig12.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig12.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig13.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/compose_sfig13.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/crop_wave4_orig_panels.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/crop_wave4_orig_panels.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/jtm_primitives.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/jtm_primitives.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/panel_spec.yaml](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/panel_spec.yaml) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/run_stage7a_templates_stress.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/run_stage7a_templates_stress.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/sync_stage7_source_contract.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/sync_stage7_source_contract.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/theme_tokens.R](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/theme_tokens.R) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/verify_batch2_fix.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/verify_batch2_fix.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/visual_fidelity_gate.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/visual_fidelity_gate.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/visual_fidelity_gate_v2.py](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/figures/visual_fidelity_gate_v2.py) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/README.md](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/README.md) · [methods/paper-2026-wang-arthritis-cnbp-workflow/code/runtime.json](/files/wiki/methods/paper-2026-wang-arthritis-cnbp-workflow/code/runtime.json) · 独立 Panel 脚本：共 153 个（见前端「论文复刻」面板）
- 面板覆盖清单：21 张图 / 153 条面板条目（实测/补表 0、本地重算 153、代理 0、剔除湿实验 0），引用 28 套去重模板

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

复刻文献《Single-cell and spatial profiling of peripheral blood and synovium unveils pro-arthritis CNBP+ myeloid cells》的纯生信分析链路与全量可复刻发表级图表；已明确剔除动物/细胞湿实验部分。

## 适用

- 原文开源代码仓库：https://github.com/hmudd33-lab/arthritis
- 关联数据编号：E-MTAB-11791, GSE155527, GSE159117, GSE194315, GSE134420, GSE211584, E-MTAB-8322, GSE277596, GSE243917, E-MTAB-11611, E-MTAB-6141, GSE93272, GSE117769, GSE89408, GSE225731, GSE55235, GSE46750, GSE82107, GSE152805
- 附加材料：12967_2026_8075_MOESM1_ESM.pdf, 12967_2026_8075_MOESM2_ESM.xlsx

## 不适用

- 冻结12发现队列615,986细胞全量复刻（外周血与滑膜单细胞图谱、2 张公开 GSE228972 PsA 切片实算 Visium Cell2location 与 SpottedPy 及掩膜 2D 环面平移置换——原刊另 4 张 SDY2213 RA 切片按 Gate 1 Option B 排除、Bulk 队列 OLS+HC3 与二项式 GLM EPV 筛查），方法学边界与外部队列缺口均于各图 notes 及 source.json 诚实披露。

## 输入

详见各关联分析方法与衍生模板数据契约。

## 怎么做

- **步骤 1 · 质控与标准化预处理**：关键词 `seurat, quality control, normalize` ｜ 附加材料：2 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 2 · 多样本整合与批次校正**：关键词 `harmony, integrate, batch` ｜ 附加材料：3 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Supplementary Figure 1`
- **步骤 3 · 降维（PCA/UMAP）与细胞聚类**：关键词 `umap, findclusters, clustering` ｜ 附加材料：3 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`Fig. 2, Fig. 3, Fig. 5, Fig. 7`
- **步骤 4 · 差异表达分析**：关键词 `volcano` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 5 · 功能通路富集与活性评分（GO/KEGG/GSEA/PROGENy/scMetabolism）**：关键词 `enrichment, gsea, gsva, pathway` ｜ 附加材料：3 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 6 · 共表达网络（WGCNA/hdWGCNA）与互作分析**：关键词 `co-expression` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 7 · 空间转录组反卷积与邻域定位**：关键词 `cell2location, visium, deconvolution, spatial` ｜ 附加材料：3 段补充说明 ｜ 参考脚本：`###Cell2location.r` ｜ 关联图：`Fig. 4, Fig. 8, Supplementary Figure 8`
- **步骤 8 · 细胞通讯分析**：关键词 `cellchat, cell-cell communication, ligand-receptor` ｜ 附加材料：正文主导 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 9 · 拟时序/细胞轨迹分析（Monocle2/3/DiffusionMap）**：关键词 `monocle3, slingshot, trajectory, pseudotime` ｜ 附加材料：1 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`
- **步骤 10 · 细胞比例与组织偏好分析（Ro/e）**：关键词 `ro/e, proportion, composition, chi-square` ｜ 附加材料：2 段补充说明 ｜ 参考脚本：`重建脚本` ｜ 关联图：`见图表清单`

## 代码

- **本地工程工作区**：`<sources_root>/papers/2026-wang-arthritis-cnbp/`（`upstream_repo/` 原始镜像 + `src/` 分步源码）
- **Wiki 固定代码存档**：`methods/paper-2026-wang-arthritis-cnbp-workflow/source/`（已归档原文脚本 7 个，见 `source-manifest.json`）与 `methods/paper-2026-wang-arthritis-cnbp-workflow/code/`（已归档复刻脚本 223 个）
- 关联分析家族：[[methods/batch-integration]]、[[methods/binary-ml-benchmark]]、[[methods/trajectory-inference]]、[[methods/regression-resampling-evaluation]]、[[methods/spatial-transcriptomics-microenvironment]]、[[methods/cell-cell-communication]]、[[methods/cell-proportion-composition]]、[[methods/differential-expression]]、[[methods/gene-set-enrichment]]、[[methods/gene-set-scoring]]、[[methods/cell-type-annotation]]、[[methods/doublet-detection]]
- 衍生可视化模板：[[templates/ggtern-gradient-spatial-ternary]]、[[templates/circlize-quarterarc-multitrack-roe]]、[[templates/visium-compact-card-paired-box]]、[[templates/black-canvas-kde-umap-density]]、[[templates/unrooted-transcriptomic-tree-hull]]、[[templates/multi-cluster-strip-volcano]]、[[templates/functional-grouped-physical-cell-heatmap]]、[[templates/split-half-violin-raincloud-box]]、[[templates/multivar-lm-adjusted-forest]]

## 输出

各阶段分析中间表与复刻图表产物。

## 知识关联检查

查重说明：9套金标新模板经去重落库，7项独立新分析方法实现挂靠5个既有方法家族并全部通过verify-method与check-entry，2棵既有场景树增量补齐。 workflow 页仅记录跨方法串联流程，不声明 `figure_relations` 主记录；已挂载衍生方法：[[methods/batch-integration]]、[[methods/binary-ml-benchmark]]、[[methods/trajectory-inference]]、[[methods/regression-resampling-evaluation]]、[[methods/spatial-transcriptomics-microenvironment]]、[[methods/cell-cell-communication]]、[[methods/cell-proportion-composition]]、[[methods/differential-expression]]、[[methods/gene-set-enrichment]]、[[methods/gene-set-scoring]]、[[methods/cell-type-annotation]]、[[methods/doublet-detection]]；衍生模板：[[templates/ggtern-gradient-spatial-ternary]]、[[templates/circlize-quarterarc-multitrack-roe]]、[[templates/visium-compact-card-paired-box]]、[[templates/black-canvas-kde-umap-density]]、[[templates/unrooted-transcriptomic-tree-hull]]、[[templates/multi-cluster-strip-volcano]]、[[templates/functional-grouped-physical-cell-heatmap]]、[[templates/split-half-violin-raincloud-box]]、[[templates/multivar-lm-adjusted-forest]]。

## 使用记录

<!-- user:start -->
<!-- user:end -->
