---
type: method
id: arthritis-cnbp-myeloid-workflow
title: 泛关节炎外周血与滑膜单细胞-空转 CNBP+ 髓系细胞全流程
status: draft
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
  url: https://doi.org/10.1186/s12967-026-08075-4
license: LicenseRef-Literature-Workflow
cite:
- 'Wang L, Qi H, Zhang Y, Wei G, Pan Z, Li X, Ma F, Zhang H. Single-cell and spatial
  profiling of peripheral blood and synovium unveils pro-arthritis CNBP+ myeloid cells.
  Journal of Translational Medicine. 2026. DOI: 10.1186/s12967-026-08075-4'
favorite: false
summary: 文献《Single-cell and spatial profiling of peripheral blood and synovium unveils
  pro-arthritis CNBP+ myeloid cells》（Wang et al., JTM 2026, PMC13169754）全原生 R/Python
  复刻流程，覆盖 Fig. 1–8 与 Supp. Fig. S1–S13 共 21 张计算图（145 个计算面板 + 21 个严格诚实排除面板，含 S14 概念图整图排除）。
keywords:
- Arthritis
- RA
- PsA
- AS
- OA
- JIA
- CNBP+ monocyte
- CNBP+ macrophage
- CD56+CD16- NK
- ANXA1-FPR3
- CD86-CD28
- MYC
- DoubletFinder
- Harmony
- ROGUE
- AUCell
- GseaVis
- DoRothEA
- CytoTRACE2
- Slingshot
- CellChat
- RCTD
- SpottedPy
- GSVA
- paper-replication
- 文献复刻
data_contract:
  input: 公开实测多中心抽样集（seed=42）：7 套 GEO PB/滑膜 scRNA-seq（PB 2,284 细胞、滑膜 2,207 细胞）、GSE243917
    snRNA（1,500 细胞）、小鼠 K/BxN GSE134420（1,680 细胞）、PsA Visium 切片 GSM7146857 与 GSM7146858（各
    1,000 spots）、以及 6 套临床 Bulk 队列（GSE89408/225731/55235/82107/46750/93272，共 543 例）。
  output: 3 套新建已验证原生 R/Python 算法实现（spottedpy-gi-hotspot、doubletfinder-seurat、clusterprofiler-gseavis）、20
    套新建 JTM 2026 真实数据绘图模板（含 11 套默认槽位与 9 套顶刊变体）、21 组 1:1 视觉对照画廊及 145 个原子面板脚本。
scale_down_boundary: 固定种子 seed=42 从公开 GEO 数据分层抽样单细胞 <=2,500 细胞/组织、Visium 1,000 spots/切片，完整保留全部关键标志基因与代谢/免疫通路基因；未下载的
  ArrayExpress/外部队列与登录受限 ImmPort SDY2213 RA 切片均诚实标注为 excluded_external_cohort，零伪造零复制。
derived_methods:
- batch-integration
- cell-cell-communication
- cell-clustering
- cell-proportion-composition
- cell-quality-control
- cell-type-annotation
- coexpression-ppi-network
- differential-expression
- dimensionality-reduction
- doublet-detection
- gene-set-enrichment
- gene-set-scoring
- spatial-transcriptomics-microenvironment
- trajectory-inference
derived_templates:
- cell-prop-radar
- cellchat-bubble-highlight-grid
- cellchat-signaling-role-scatter
- circos-tf-pathway-ring
- cluster-similarity-phylo
- condition-contour-density-umap
- curved-hub-pathway-net
- diffusion-trajectory-overlay
- gseavis-tri-track
- kde-contour-cluster-umap
- lodo-pr-prevalence-grid
- marginal-hist-scatter
- marker-bubble-dotplot
- metabolism-lollipop-dotplot
- mosaic-marginal-corr-grid
- multicluster-deg-manhattan
- paired-donut-slopegraph
- pathway-stat-violin
- pathway-zscore-heatmap
- permutation-null-hist-vline
- pseudotime-branch-curves
- radial-arc-cor-track
- raincloud-box-combo
- roe-composition-tri-heatmap
- scp-comp-pie
- scp-comp-trend
- scrna-celltype-umap
- scrna-feature-umap-grid
- set-upset
- set-venn
- spatial-he-coexpr-raincloud-card
- spatial-hotspot-ternary
- spectral-density-ridgeline
- split-category-receptor-heatmap
- split-condition-umap
- spottedpy-distance-halfviolin
- stage-boxplot-jitter-sig
- stage-stacked-prop-bar
- subgroup-hazard-forest
- tf-activity-corr-combo
---
# 泛关节炎外周血与滑膜单细胞-空转 CNBP+ 髓系细胞全流程

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：LicenseRef-Literature-Workflow
- 引用：Wang L, Qi H, Zhang Y, Wei G, Pan Z, Li X, Ma F, Zhang H. Single-cell and spatial profiling of peripheral blood and synovium unveils pro-arthritis CNBP+ myeloid cells. Journal of Translational Medicine. 2026. DOI: 10.1186/s12967-026-08075-4
- 标签：single-cell、transcriptomics、multi-omics
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/arthritis-cnbp-myeloid-workflow/code/00_sample_data.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/00_sample_data.py) · [methods/arthritis-cnbp-myeloid-workflow/code/00_sample_data.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/00_sample_data.R) · [methods/arthritis-cnbp-myeloid-workflow/code/01_scrna_qc_doublet_harmony.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/01_scrna_qc_doublet_harmony.R) · [methods/arthritis-cnbp-myeloid-workflow/code/02_clustering_rogue_annotation.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/02_clustering_rogue_annotation.R) · [methods/arthritis-cnbp-myeloid-workflow/code/03_proportion_roe_chi2.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/03_proportion_roe_chi2.R) · [methods/arthritis-cnbp-myeloid-workflow/code/04_pathway_aucell_gsea_enrich.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/04_pathway_aucell_gsea_enrich.R) · [methods/arthritis-cnbp-myeloid-workflow/code/05_tf_regulon_dorothea_viper.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/05_tf_regulon_dorothea_viper.R) · [methods/arthritis-cnbp-myeloid-workflow/code/06_trajectory_cytotrace_monocle_slingshot.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/06_trajectory_cytotrace_monocle_slingshot.R) · [methods/arthritis-cnbp-myeloid-workflow/code/07_cellchat_crosstalk.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/07_cellchat_crosstalk.R) · [methods/arthritis-cnbp-myeloid-workflow/code/08_spatial_deconv_spottedpy.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/08_spatial_deconv_spottedpy.py) · [methods/arthritis-cnbp-myeloid-workflow/code/08_spatial_deconv_spottedpy.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/08_spatial_deconv_spottedpy.R) · [methods/arthritis-cnbp-myeloid-workflow/code/09_bulk_ssgsea_clinical_glm.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/09_bulk_ssgsea_clinical_glm.R) · [methods/arthritis-cnbp-myeloid-workflow/code/09b_gse243917_snrna_validation.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/09b_gse243917_snrna_validation.py) · [methods/arthritis-cnbp-myeloid-workflow/code/10_wave1_qa_audit.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/10_wave1_qa_audit.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/_fig_common.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/_fig_common.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/_fig_common.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/_fig_common.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig01.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig01.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig02.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig02.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig03.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig03.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig04.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig04.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig05.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig05.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig06.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig06.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig07.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig07.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig08.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_fig08.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig01.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig01.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig02.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig02.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig03.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig03.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig04.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig04.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig05.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig05.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig06.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig06.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig07.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig07.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig08.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig08.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig09.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig09.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig10.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig10.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig11.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig11.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig12.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig12.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig13.R](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/compose_sfig13.R) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/extract_layout_spec.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/extract_layout_spec.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/extract_palette.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/extract_palette.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/make_side_by_side.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/make_side_by_side.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/palette.json](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/palette.json) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave2_fig1_4.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave2_fig1_4.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave3_fig5_8.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave3_fig5_8.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave3b_polish.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave3b_polish.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave4_sfig1_7.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave4_sfig1_7.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave5_sfig8_13.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave5_sfig8_13.py) · [methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave7_upgrade.py](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/figures/run_wave7_upgrade.py) · [methods/arthritis-cnbp-myeloid-workflow/code/README.md](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/README.md) · [methods/arthritis-cnbp-myeloid-workflow/code/runtime.json](/files/wiki/methods/arthritis-cnbp-myeloid-workflow/code/runtime.json) · 独立 Panel 脚本：共 145 个（见前端「论文复刻」面板）
- 面板覆盖清单：22 张图 / 166 条面板条目（实测/补表 0、本地重算 145、代理 0、剔除湿实验 0、剔除示意图 2、剔除显微影像 3、剔除外部队列 16），引用 36 套去重模板

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

复刻 Wang et al. (*Journal of Translational Medicine*, 2026, `PMC13169754`) 整合外周血（PB）与关节滑膜单细胞转录组、10x Visium 空间转录组、小鼠关节炎模型与多中心 Bulk 临床队列，鉴定泛关节炎促炎 **`CNBP+` 髓系群体（外周血 `CNBP+` 单核细胞与滑膜 `CNBP+` 巨噬细胞）**，并系统阐明其糖酵解/丙酮酸代谢重编程（`MYC` 驱动 `PKM`/`LDHA`/`ENO1`）、与 `CD56+CD16- NK` 细胞的 **`ANXA1–FPR3`** 互作轴及与 `RGS10+ CD4+ T` 细胞的 **`CD86–CD28`** 免疫共刺激网络的完整计算链路。

- **所属专题分支树**：[[scenarios/arthritis-pan-disease-myeloid-playbook|泛关节炎外周血-滑膜跨组织单细胞与空间髓系免疫互作分支树（Playbook）]]
- **课题走线实录卡**：[[projects/2026-wang-arthritis-cnbp|泛关节炎外周血与滑膜 CNBP+ 髓系细胞及 NK-巨噬细胞-T 互作解析（Wang et al., 2026）]]
- **1:1 视觉对照画廊**：[21 张计算主附图 1:1 视觉对比画廊（21/21 PASS）](../../gallery/2026-11-23-wang-arthritis-cnbp/source.md)

## 数据诚实边界与排除清单

1. **真实公开数据低内存抽样（`scale_down_boundary`, `seed=42`）**：PB 整合图谱 2,284 细胞（`GSE159117`、`GSE205095`、`GSE216883`），滑膜整合图谱 2,207 细胞（`GSE152805`、`GSE161500`、`GSE181082`、`GSE216883`），独立 snRNA `GSE243917` 1,500 细胞，小鼠 K/BxN `GSE134420` 1,680 细胞，公开 PsA Visium 切片 `GSM7146857` 与 `GSM7146858` 各 1,000 spots，以及 6 套 Bulk 临床队列（`GSE89408`、`GSE225731`、`GSE55235`、`GSE82107`、`GSE46750`、`GSE93272`）。
2. **平台原生算法适配说明**：
   - 空间反卷积：因 Windows CPU 环境 `cell2location` 贝叶斯采样死锁，采用原生 `spacexr::RCTD`（经 `rwiki verify-method` 验签）在两张公开 PsA Visium 切片完成细胞丰度解卷积。
   - 拟时序推断：因 Windows R 4.5 环境 `Monocle3` C++ 依赖受限，采用原生 `Slingshot` + `CytoTRACE2` 完整重建 `EML4+` 单核至 `CNBP+` 巨噬细胞主谱系轨迹。
   - `SpottedPy` 热点分析：在本地封装 `statsmodels`/`loky` 兼容修复与独立 Getis-Ord Gi* 实现（`spottedpy-gi-hotspot`），并完成 1,000 次 `ANXA1_FPR3` 空间置换检验（`GSM7146857 P = 0.018`，`GSM7146858 P = 0.047`）。
3. **严格排除清单（零伪造、零复制）**：
   - `excluded_schematic`（2）：`Fig. 1A`（研究设计流程图）、`Supp. Fig. S14`（整图卡通机制示意图）。
   - `excluded_imaging`（3）：`Fig. 3I`、`Fig. 3J`、`Fig. 8B`（免疫荧光与多重免疫荧光组织显微影像）。
   - `excluded_external_cohort`（16 整面板 + 局部槽位）：未下载外部 ArrayExpress/GEO 队列（`E-MTAB-8322`/`11611`/`6141`、`GSE211584`/`277596`）及登录受限 ImmPort `SDY2213` RA Visium 切片（`RA3A/3B/6A/6B`），均以规范 `excluded_external_cohort` 卡片如实标注。

## 适用

适用于整合外周血（PB）与病灶靶组织（滑膜）多中心 scRNA-seq、10x Visium 空间转录组、独立小鼠关节炎模型与多套 Bulk 临床队列的系统免疫复刻研究，尤其适合追踪促炎髓系亚群（`CNBP+` 单核/巨噬细胞）及其跨组织代谢重编程与 NK–巨噬细胞–T 细胞互作轴。

## 不适用

- **不可将小样本分层抽样结果直接等价于原论文 173 例全量队列的绝对效应量**：低内存复现用于验证算法链路、方向一致性与 1:1 视觉版式，临床阈值推断须在完整样本队列复核。
- **不可在未取得 ImmPort `SDY2213` 授权数据时将 PsA Visium 切片冒充 RA 切片**：所有受限 RA 切片位点必须保留透明缺失声明。
- **不可跳过按样本独立运行 `DoubletFinder` 直接跨样本混合判别双细胞**。

## 输入

公开实测多中心抽样集（`seed=42`，位于 `<sources_root>/papers/pmc13169754/`）：7 套 GEO 外周血/滑膜 scRNA-seq（PB 2,284 细胞、滑膜 2,207 细胞）、独立滑膜 snRNA `GSE243917`（1,500 细胞）、小鼠 K/BxN 关节炎 `GSE134420`（1,680 细胞）、公开 PsA Visium 空间切片 `GSM7146857` 与 `GSM7146858`（各 1,000 spots），以及 6 套临床 Bulk 队列（`GSE89408`/`GSE225731`/`GSE55235`/`GSE82107`/`GSE46750`/`GSE93272`，共 543 例）。

## 怎么做

1. **Step 00（`code/00_sample_data.py`）**：多源 GEO 公开单细胞、Visium 空转与 Bulk 队列固定种子抽样。
2. **Step 01（`code/01_scrna_qc_doublet_harmony.R`）**：原生 `DoubletFinder 2.0.6` 双细胞过滤 + `Harmony` 去批次整合 + LISI 评估。
3. **Step 02（`code/02_clustering_rogue_annotation.R`）**：原生 `ROGUE` 分辨率扫描 + PB/滑膜髓系与 T/NK 精细亚群注释及转录组相似度树。
4. **Step 03（`code/03_proportion_roe_chi2.R`）**：跨病种细胞比例、Ro/e 组织偏好与样本级 `CNBP+` 巨噬细胞–`CD56+CD16- NK` 相关性。
5. **Step 04（`code/04_pathway_aucell_gsea_enrich.R`）**：`AUCell` 通路打分、`clusterProfiler::GSEA` + `GseaVis::gseaNb`、GO BP 富集及 LODO ROC/PR 验证。
6. **Step 05（`code/05_tf_regulon_dorothea_viper.R`）**：`DoRothEA + VIPER` 转录因子活性推断与 `MYC` 糖酵解/丙酮酸靶基因超几何检验。
7. **Step 06（`code/06_trajectory_cytotrace_monocle_slingshot.R`）**：`CytoTRACE2` 分化潜能与 `Slingshot` 拟时序动态基因（`ENO1`/`PKM`/`LDHA`）。
8. **Step 07（`code/07_cellchat_crosstalk.R`）**：`CellChat 2.2` 捕获 `ANXA1–FPR3` 与 `CD86–CD28` 跨谱系通讯轴。
9. **Step 08（`code/08_spatial_deconv_spottedpy.R` & `.py`）**：`spacexr::RCTD` 空间反卷积、`SpottedPy` Getis-Ord Gi* 热点距离/三元坐标与 1,000 次置换检验。
10. **Step 09 & 09b（`code/09_bulk_ssgsea_clinical_glm.R` & `code/09b_gse243917_snrna_validation.py`）**：6 套 Bulk `GSVA` 临床验证、`GSE225731` 年龄性别校正多因素 `lm`、5 队列 `UpSetR` 风险基因及 `GSE243917` 独立 snRNA 验证。

## 代码

工作流代码归档于 `methods/arthritis-cnbp-myeloid-workflow/code/`（含 10 步主分析脚本、21 张主附图 R 拼图脚本、`runtime.json` 及 `code/panels/` 下 145 个原子面板入口脚本）；上游作者 7 套原始参考脚本归档于 `source/` 并附 `source-manifest.json`。

## 输出

输出覆盖 21 张 1:1 复刻计算图（Main Fig. 1–8 + Supp. Fig. S1–S13；S14 为 `excluded_schematic`）、`panel-manifest.yaml`（Schema v2, 166 面板条目）、`method-manifest.yaml`（Schema v1, 15 分析步骤映射）、3 套已验签原生算法实现及 20 套新建 JTM 2026 原生绘图模板。

## 知识关联检查

2026-11-23：已完成全量方法映射（`method-manifest.yaml`）、全量面板映射（`panel-manifest.yaml` 与 `gallery/2026-11-23-wang-arthritis-cnbp/meta.json` 100% 面板字母一致）、双向 `figure_relations` 关联及课题实录卡（[[projects/2026-wang-arthritis-cnbp]]）与决策树（[[scenarios/arthritis-pan-disease-myeloid-playbook]]）双向链接。

## 复现记录

<!-- user:start -->
<!-- user:end -->
