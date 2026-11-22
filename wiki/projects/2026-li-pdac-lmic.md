---
type: project
slug: 2026-li-pdac-lmic
title: 胰腺导管腺癌肝转移起始细胞（LMIC）与 SEMA3A-NRP1 轴时空多组学解析（Li et al., 2026）
playbook: pdac-metastasis-spatiotemporal-playbook
status: active
templates:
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
methods:
- doublet-detection
- cell-quality-control
- batch-integration
- cell-type-annotation
- genomic-epigenomic-landscape
- dimensionality-reduction
- cell-clustering
- cell-proportion-composition
- differential-expression
- gene-set-scoring
- gene-set-enrichment
- trajectory-inference
- spatial-transcriptomics-microenvironment
- cell-cell-communication
- coexpression-ppi-network
- bulk-expression-preprocessing
- immune-infiltration-tme
- survival-prognosis-analysis
- drug-sensitivity-repositioning
summary: Li et al. (Journal of Translational Medicine, 2026, PMC13508459) 胰腺导管腺癌肝转移时空多组学
  5 阶段步进走线实录：全流程实跑 25 套原生 R/Python 生信算法包，从 GSE197177 恶性上皮图谱、TSPAN1_MC2/LMIC 转移起始群体、GSM8452857/GSM7498817
  Visium 空间生态位、CAF–LMIC SEMA3A–NRP1 通讯轴、YY1 与 scFEA 代谢重编程到 beyondcell 单细胞药敏重定位。
---
# 胰腺导管腺癌肝转移起始细胞（LMIC）与 SEMA3A-NRP1 轴时空多组学解析（Li et al., 2026）

- **所属决策树**：[[scenarios/pdac-metastasis-spatiotemporal-playbook|肿瘤转移起始细胞时空演化、代谢重编程与单细胞药敏重定位分支树（Playbook）]]
- **复刻流程与源码档案**：[[methods/pdac-liver-metastasis-spatiotemporal-workflow|胰腺导管腺癌肝转移起始细胞（LMIC）时空多组学与 SEMA3A-NRP1 轴复刻流程]]（本地工作区 `<sources_root>/papers/2026-li-pdac-lmic/`）
- **1:1 视觉对照画廊**：[16 张计算主附图 1:1 视觉对比画廊（16/16 PASS）](../../gallery/2026-11-22-li-pdac-lmic/source.md)（Main Fig. 1–8 + Supp. Fig. S1–S8；已严格排除 `Fig. 1A`、`Fig. 8A–E, 8G`、`Fig. S6A, S6C` 及整张湿实验 `Fig. S9`）
- **原生算法库沉淀里程碑**：本课题一次性在知识库封装并实跑验证 **25 套原生 R/Python 算法包实现**，填补 4 个空壳标准方法家族（`bulk-expression-preprocessing`、`genomic-epigenomic-landscape`、`immune-infiltration-tme`、`drug-sensitivity-repositioning`），升级 `doublet-detection` 为原生 `scDblFinder`，并顺带补齐文献 #1 的 `Harmony`、`RCTD`、`destiny`、`CellChat` 原生包缺口。

## 5 阶段科学步进走线实录

### Stage 1（Main Fig. 1B–K & Supp. Fig. S1）：原发/肝转移单细胞图谱、恶性判别与基因组 CNV 负荷

- **【科学问题与假设】**：经 `scDblFinder` 去除双细胞与 `Harmony` 去批次整合后，原发 PDAC 与肝转移灶在 13 大谱系构成、上皮恶性转化（`scMalignantFinder` + `infercnvpy` TotalCNV）及转录组纯度（`ROGUE`）上存在何种系统分化？
- **【原生算法与模板】**：[[methods/doublet-detection]]（`scdblfinder-doublet`）+ [[methods/batch-integration]]（`harmony-seurat`）+ [[methods/cell-type-annotation]]（`scmalignantfinder-malignant`）+ [[methods/genomic-epigenomic-landscape]]（`infercnvpy-totalcnv`）+ [[methods/cell-quality-control]]（`rogue-cluster-purity`）+ [[templates/nebulosa-kde-umap]] + [[templates/raincloud-box-combo]]
- **【实跑结果与本地边界】**：`GSE197177` 1,800 细胞经 `scDblFinder` 检出 60 双细胞保留 1,740 单细胞（452 上皮 → `scMalignantFinder` 判别 408 恶性 + 44 正常，`infercnvpy` 以 Plasma 为二倍体参考计算 TotalCNV 中位数 46.0）；因 Windows 缺 JAGS 以 `infercnvpy` 替代 R `infercnv`。

### Stage 2（Main Fig. 2A–K, 4A–J & Supp. Fig. S2, S3）：恶性亚群演化、`TSPAN1_MC2` / LMIC 起源锁定与临床预后

- **【科学问题与假设】**：4 类恶性亚群（`SRGN_MC1`、`TSPAN1_MC2`、`AKR1C2_MC3`、`SERPINA3_MC4`）中哪一亚群居于发育起点且直接驱动肝转移与不良总生存？
- **【原生算法与模板】**：[[methods/trajectory-inference]]（`cytotrace2-potency`, `destiny-diffusionmap`, `sctour-vae-ode`）+ [[methods/gene-set-enrichment]]（`fgsea-msigdb-enrichment`）+ [[methods/survival-prognosis-analysis]]（`cox-km-optimal-cutpoint`, `meta-prognosis-forest`）+ [[templates/vector-flow-umap]] + [[templates/meta-forest-hr]]
- **【实跑结果与本地边界】**：联合 `VECTOR`、`CytoTRACE2`、`destiny`、`Slingshot` 与 `scTour` 锁定 65 个高潜能 **LMIC** 细胞富集于 `TSPAN1_MC2`；`TCGA-PAAD`（n=183）`TSPAN1_MC2` GSVA 高分显著预示更差总生存（`P = 0.0057`, `HR = 2.20`），`MOESM11` 9 队列随机效应 Meta 合并 `HR = 1.344 [1.243, 1.454]`。

### Stage 3（Main Fig. 3A–J & Supp. Fig. S4）：双 Visium 切片空间反卷积、MISTy 互作社区与 NMF 微生态

- **【科学问题与假设】**：在肝转移（`GSM8452857`）与原发 PDAC（`GSM7498817`）Visium 组织切片中，`TSPAN1_MC2` / LMIC 是否在空间上特异性邻近 CAF 与内皮细胞并组装为促转移空间微生态？
- **【原生算法与模板】**：[[methods/spatial-transcriptomics-microenvironment]]（`rctd-spatial-deconv`, `misty-multiview-spatial`, `nmf-spatial-niche`, `celldegree-hex-connectivity`）+ [[templates/misty-community-network]] + [[templates/visium-hex-celldegree]] + [[templates/nmf-niche-dotbar-combo]]
- **【实跑结果与本地边界】**：两张真实 Visium 切片（1,100 与 1,067 spots）完整跑通 15 细胞类型 `RCTD` 反卷积、`mistyR` 多视图依赖（各 450 条预测边）、6-NN 异型 `CellDegree` 与 `RcppML::nmf` 空间生态因子分解（肝转移 `k=8`、原发 `k=6`）。

### Stage 4（Main Fig. 5A–J, 6A–J, 8F, 8H & Supp. Fig. S5–S7）：CAF–LMIC `SEMA3A–NRP1` 通讯轴与 `YY1` 转录调控网络

- **【科学问题与假设】**：CAF 通过哪条配受体轴调控 LMIC，且其上游由何种转录因子与致癌通路（WNT/PI3K/TGF-β）维系？
- **【原生算法与模板】**：[[methods/cell-cell-communication]]（`cellchat-seurat-inference`, `cellphonedb-perm-lr`）+ [[methods/gene-set-scoring]]（`dorothea-viper-tf`, `aucell-scrna-scoring`）+ [[methods/immune-infiltration-tme]]（`bayesprism-bulk-deconv`）+ [[templates/spatial-lr-coloc-dual]] + [[templates/marginal-hist-scatter]] + [[templates/mirrored-prop-bar]]
- **【实跑结果与本地边界】**：原生 `CellChat 2.2` 检出 2,675 条显著配受体边（含 72 条 `SEMA3/NRP1` 命中），与 `CellPhoneDB` 置换检验（275 条显著边）及 `GSM8452857` 空间四态共定位互校一致；`DoRothEA+VIPER` 鉴定 98 个转录因子并突出 `YY1` 调控子与 `NRP1` 正相关；`DepMap 25Q3`/`CPTAC`/`PanST` 门户面板以本地实测数据诚实标注 `proxy`。

### Stage 5（Main Fig. 7A–E & Supp. Fig. S8）：`scFEA` / `scMetabolism` 代谢重编程与 `beyondcell` 单细胞药敏重定位

- **【科学问题与假设】**：LMIC 具有哪些独特的代谢通量重编程特征，能否在单细胞分辨率筛选针对 LMIC 的敏感小分子药物？
- **【原生算法与模板】**：[[methods/gene-set-scoring]]（`scfea-gnn-flux`, `scmetabolism-vision`）+ [[methods/drug-sensitivity-repositioning]]（`beyondcell-scrna-drug`）+ [[templates/drug-sensitivity-rank-lollipop]] + [[templates/metabolism-lollipop-dotplot]]
- **【实跑结果与本地边界】**：`scFEA` Human M168 GNN 在 200 个上皮细胞上产出 168 代谢通量与 70 代谢物平衡（全有限值，无 NaN）；`scMetabolism+VISION` 计算 36 KEGG + 46 Reactome 代谢通路；`beyondcell` PSc 集合在 408 个恶性细胞上完成 18 种候选药物敏感性打分与差异排序。
