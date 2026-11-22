---
type: method
id: pdac-liver-metastasis-spatiotemporal-workflow
title: 胰腺导管腺癌肝转移起始细胞（LMIC）时空多组学与 SEMA3A-NRP1 轴复刻流程
status: draft
method_kind: workflow
tags:
- single-cell
- transcriptomics
- multi-omics
- survival-analysis
- computational-drug-design
data_domains:
- single-cell
- spatial-omics
- bulk-transcriptomics
- clinical-prognosis
inputs: []
outputs: []
source:
  kind: written
  url: https://doi.org/10.1186/s12967-026-08451-0
license: LicenseRef-Literature-Workflow
cite:
- 'Li Y, Liu YD, Jiang ZY, Lu HX. Integrative spatiotemporal transcriptomics identifies
  a liver metastasis-related initial cell population associated with the SEMA3A-NRP1
  axis in pancreatic ductal adenocarcinoma. Journal of Translational Medicine. 2026;24(1):1096.
  DOI: 10.1186/s12967-026-08451-0'
favorite: false
summary: 文献《Integrative spatiotemporal transcriptomics identifies a liver metastasis-related
  initial cell population associated with the SEMA3A-NRP1 axis in pancreatic ductal
  adenocarcinoma》（Li et al., JTM 2026, PMC13508459）全原生 R/Python 25 套生信算法包实跑复刻流程（覆盖
  Fig. 1–8 + Supp. Fig. S1–S8 共 16 张计算图；剔除概念图 1A/S6A/S6C 与湿实验/IHC 8A–E/8G 及整张 Fig.
  S9）。
keywords:
- PDAC
- LMIC
- TSPAN1_MC2
- SEMA3A
- NRP1
- YY1
- GSE197177
- GSE274557
- GSM8452857
- TCGA-PAAD
- RCTD
- mistyR
- CellChat
- BayesPrism
- CytoTRACE2
- beyondcell
- scTour
- scFEA
- infercnvpy
- scMalignantFinder
- paper-replication
- 文献复刻
data_contract:
  input: 公开实测抽样集（GSE197177 原发/肝转移/正常胰腺 scRNA-seq 1,800 细胞、GSE274557/GSM8452857 肝转移与
    GSE235315/GSM7498817 原发 PDAC Visium 切片各 1,100 spots、UCSC Xena TCGA-PAAD n=183
    与官方 MOESM11 9 队列生存表）。
  output: 25 套跨 16 个标准方法家族的原生 R/Python 可执行实现、11 套去重 JTM 2026 真实数据绘图模板、16 组 1:1 视觉对照画廊及本流程归档脚本。
derived_methods:
- batch-integration
- bulk-expression-preprocessing
- cell-cell-communication
- cell-quality-control
- cell-type-annotation
- differential-expression
- doublet-detection
- drug-sensitivity-repositioning
- gene-set-enrichment
- gene-set-scoring
- genomic-epigenomic-landscape
- immune-infiltration-tme
- spatial-transcriptomics-microenvironment
- survival-prognosis-analysis
- trajectory-inference
derived_templates:
- beyondcell-quadrant-volcano
- cellchat-heatmap-count-bar
- cellchat-signaling-ring
- cluster-kegg-bars
- clustered-corr-boxes
- complexheatmap-split-corr
- curved-hub-pathway-net
- depmap-dual-scale-heatmap
- diffusion-trajectory-overlay
- drug-sensitivity-rank-lollipop
- gseavis-tri-track
- km-survival-curve
- lr-bubble-matrix
- marginal-hist-scatter
- marker-bubble-dotplot
- meta-forest-hr
- mirrored-prop-bar
- misty-community-network
- nebulosa-kde-umap
- nebulosa-white-kde-umap
- nmf-niche-dotbar-combo
- pathway-zscore-heatmap
- pheatmap-grouped-bordered
- raincloud-box-combo
- roe-cox-heatmap
- scrna-celltype-umap
- scrna-feature-umap-grid
- set-venn
- spatial-cooccurrence-matrix
- spatial-lr-coloc-dual
- split-condition-umap
- stage-boxplot-jitter-sig
- stage-stacked-prop-bar
- vector-flow-umap
- visium-hex-celldegree
---
# 胰腺导管腺癌肝转移起始细胞（LMIC）时空多组学与 SEMA3A-NRP1 轴复刻流程

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：LicenseRef-Literature-Workflow
- 引用：Li Y, Liu YD, Jiang ZY, Lu HX. Integrative spatiotemporal transcriptomics identifies a liver metastasis-related initial cell population associated with the SEMA3A-NRP1 axis in pancreatic ductal adenocarcinoma. Journal of Translational Medicine. 2026;24(1):1096. DOI: 10.1186/s12967-026-08451-0
- 标签：single-cell、transcriptomics、multi-omics、survival-analysis、computational-drug-design
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/pdac-liver-metastasis-spatiotemporal-workflow/code/00_sample_data.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/00_sample_data.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/01_scrna_qc_harmony_annotate.R](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/01_scrna_qc_harmony_annotate.R) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/02_malignant_subclusters_de_gsea.R](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/02_malignant_subclusters_de_gsea.R) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/03_spatial_rctd_misty_nmf.R](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/03_spatial_rctd_misty_nmf.R) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/04_cellchat_crosstalk.R](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/04_cellchat_crosstalk.R) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/05_r_specialized_algos.R](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/05_r_specialized_algos.R) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/06_python_specialized_algos.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/06_python_specialized_algos.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/07_repair_real_data_tables.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/07_repair_real_data_tables.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/08_run_monocle2_vector_real.R](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/08_run_monocle2_vector_real.R) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/_fig_common.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/_fig_common.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig01_scrna_atlas.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig01_scrna_atlas.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig02_malignant_evolution.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig02_malignant_evolution.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig03_spatial_niches.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig03_spatial_niches.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig04_lmic_characterization.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig04_lmic_characterization.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig05_sema3a_nrp1_crosstalk.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig05_sema3a_nrp1_crosstalk.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig06_yy1_regulatory_circuitry.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig06_yy1_regulatory_circuitry.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig07_metabolism_drug_sensitivity.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig07_metabolism_drug_sensitivity.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig08_clinical_validation.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/fig08_clinical_validation.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/sfig01_to_08.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/figures/sfig01_to_08.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/make_side_by_side.py](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/make_side_by_side.py) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/README.md](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/README.md) · [methods/pdac-liver-metastasis-spatiotemporal-workflow/code/runtime.json](/files/wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow/code/runtime.json) · 独立 Panel 脚本：共 111 个（见前端「论文复刻」面板）
- 面板覆盖清单：17 张图 / 122 条面板条目（实测/补表 0、本地重算 100、代理 11、剔除湿实验 8、剔除示意图 3），引用 35 套去重模板

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

复刻 Li et al. (*Journal of Translational Medicine*, 2026, `PMC13508459`) 整合单细胞转录组、10x Visium 空间转录组、Bulk 临床生存队列与单细胞代谢/药敏算法鉴定胰腺导管腺癌肝转移起始细胞群体（LMIC, `TSPAN1_MC2` 核心起源亚群）并揭示 CAF–LMIC `SEMA3A–NRP1` 轴与 `YY1` 转录调控网络的完整分析链路。

- **所属专题分支树**：[[scenarios/pdac-metastasis-spatiotemporal-playbook|胰腺癌肝转移时空演化、代谢重编程与单细胞药敏重定位分支树（Playbook）]]
- **课题走线实录卡**：[[projects/2026-li-pdac-lmic|胰腺导管腺癌肝转移起始细胞（LMIC）与 SEMA3A-NRP1 轴时空多组学解析（Li et al., 2026）]]
- **1:1 视觉对照画廊**：[16 张计算主附图 1:1 视觉对比画廊（16/16 PASS）](../../gallery/2026-11-22-li-pdac-lmic/source.md)

## 数据诚实边界与排除清单

1. **真实公开数据低内存抽样（`seed=42`）**：`GSE197177` 1,800 细胞 × 2,275 基因（完整保留 275 个核心基因）；`GSM8452857` 与 `GSM7498817` 各 1,100 连续 Visium spots；`TCGA-PAAD` 183 例及官方 `MOESM11` 9 队列。
2. **原生包全覆盖与单处平台替代**：25 套原生 R/Python 算法包全部在真实 PDAC 切片通过 `rwiki verify-method` 哈希验签；唯因 Windows 缺失系统 JAGS 无法编译 R `infercnv`，以原生 Python `infercnvpy 0.6.1`（Plasma 二倍体参考）完成 TotalCNV 重算。
3. **外部门户代理（`proxy`）**：`DepMap 25Q3`、`CPTAC` 蛋白组原始队列及 `PanST` 门户相关子图以本地实测 `GSE197177`/`TCGA-PAAD`/Visium 数据计算并如实标注 `proxy`。
4. **严格排除清单**：排除概念框架与解剖示意图（`Fig. 1A`, `Supp. Fig. S6A, S6C`）及全部湿实验/IHC 图（`Fig. 8A–E, 8G` 与整张 `Supp. Fig. S9`）。

## 端到端 7 步分析管线

1. **Step 00（数据抽样）**：`code/00_sample_data.py` 构建固定种子真实 PDAC 多模态子集。
2. **Step 01（单细胞质控与整合）**：`code/01_scrna_qc_harmony_annotate.R` 运行原生 `scDblFinder`、`Seurat+Harmony`、`Ro/e`、`AUCell`、`DoRothEA+VIPER`。
3. **Step 02（恶性演化与临床预后）**：`code/02_malignant_subclusters_de_gsea.R` 运行原生 `PROGENy`、`destiny`、`Slingshot`、`VECTOR`、`fgsea`、`limma`、`GSVA`、`survival`、`meta`。
4. **Step 03（双 Visium 切片空间解析）**：`code/03_spatial_rctd_misty_nmf.R` 运行原生 `spacexr::RCTD`、`mistyR`、`RcppML::nmf`、6-NN `CellDegree` 与 `SEMA3A–NRP1` 空间共定位。
5. **Step 04（细胞通讯网络）**：`code/04_cellchat_crosstalk.R` 运行原生 `CellChat 2.2` 捕获 72 条 `SEMA3/NRP1` 通讯边。
6. **Step 05（R 专用前沿算法）**：`code/05_r_specialized_algos.R` 运行原生 `ROGUE`、`CytoTRACE2`、`BayesPrism`、`scMetabolism+VISION`、`beyondcell`。
7. **Step 06（Python 专用前沿算法）**：`code/06_python_specialized_algos.py` 运行原生 `scMalignantFinder`、`infercnvpy`、`scTour`、`scFEA` M168 GNN 与 `CellPhoneDB` 置换检验。

## 复现记录

<!-- user:start -->
<!-- user:end -->
