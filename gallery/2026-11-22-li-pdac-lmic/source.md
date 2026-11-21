# Li et al. (2026) 胰腺导管腺癌肝转移起始细胞群体（LMIC）与 SEMA3A-NRP1 轴 1:1 全图复刻画廊

- **文献**：Li Y, Liu YD, Jiang ZY, Lu HX. *Integrative spatiotemporal transcriptomics identifies a liver metastasis-related initial cell population associated with the SEMA3A-NRP1 axis in pancreatic ductal adenocarcinoma*. *Journal of Translational Medicine* 24(1):1096 (2026), DOI: `10.1186/s12967-026-08451-0` (`PMID 42304476`, `PMCID PMC13508459`)
- **上游算法来源**：25 套原生生信 R 包/Python 库全真运行（`scDblFinder`、`Harmony`、`ROGUE`、`AUCell`、`DoRothEA+VIPER`、`PROGENy`、`destiny`、`Slingshot`、`CytoTRACE2`、`fgsea`、`limma`、`GSVA`、`meta`、`RCTD/spacexr`、`mistyR`、`RcppML::nmf`、`CellChat`、`BayesPrism`、`scMetabolism+VISION`、`beyondcell`、`scMalignantFinder`、`infercnvpy`、`scTour`、`scFEA`、`CellPhoneDB` 置换检验）+ 作者引用开源脚本 `VECTOR`（`jumphone/Vector`）与 `scFEA`（`changwn/scFEA`）
- **流程总览页**：`wiki/methods/pdac-liver-metastasis-spatiotemporal-workflow.md`
- **本地工作区**：`<sources_root>/papers/2026-li-pdac-lmic/`
- **许可与版权边界**：原论文为 *Journal of Translational Medicine* 开放获取（`CC BY-NC-ND 4.0`），画廊对照图仅用于个人科研知识库内部学习、复现核验与出处溯源。

## 数据边界与排除范围（严格诚实记录）

1. **真实公开抽样边界（`seed=42`，低内存全流程实跑）**：scRNA-seq 采自 `GSE197177`（`GSM5910784` 原发 PDAC、`GSM5910785` 肝转移、`GSM5910786` 正常胰腺，固定种子分层抽样 1,800 细胞 × 2,275 基因，保留 275 个核心标志与通路基因）；空间转录组采自原文实测 Visium 切片 `GSE274557/GSM8452857`（Fig. 5J 肝转移原切片，1,100 连续 spots）与 `GSE235315/GSM7498817`（Table S1/S5 原发 PDAC 原切片，1,100 spots）；Bulk/生存队列采自 UCSC Xena `TCGA-PAAD`（n=183）及官方附表 `MOESM11`（9 队列生存 Meta 汇总）。
2. **外部未公开门户代理（`proxy`）**：`DepMap 25Q3` 细胞系敲除评分、`CPTAC` 蛋白组原始队列、`PanST` 在线门户、部分免疫治疗外部队列（Braun/IMvigor210/GSE176307）及 `JASPAR` 结合位点图未附可编程原始下载包，相关面板诚实基于本地实测 `GSE197177`/`TCGA-PAAD`/实测 Visium 数据或公开附表计算并以 `proxy` 标明。
3. **CNV 算法适配**：因 Windows 本地缺失系统级 JAGS 依赖导致 R 包 `infercnv` 无法编译，故以原生 Python `infercnvpy 0.6.1`（Plasma 二倍体参考）完成全量 TotalCNV 重算。
4. **排除清单（不复刻概念示意图与湿实验/IHC 图像）**：
   - `excluded_schematic`：`Fig. 1A`（整体研究设计框架图）、`Supp. Fig. S6A, S6C`（器官解剖示意图）。
   - `excluded_wetlab`：`Fig. 8A–E, 8G`（体外划痕/Transwell 侵袭、IHC 组织染色）与整张 **`Supp. Fig. S9`**（100% 湿实验验证图，故画廊归档 16 组计算图）。

## 16 张 1:1 复刻对比图（16/16 PASS，覆盖全部计算定量面板；Supp. Fig. 9 整图排除）

### Fig. 1 (B–K; 1A schematic excluded) — Single-cell transcriptomic landscape of primary PDAC and paired liver metastasis
- 复刻图：`figures/fig01_replica.png` (2711x3001 px)
- 原图并排对比：`figures/fig01_side_by_side.png` (2428x1360 px)

### Fig. 2 (A–K) — High-resolution sub-clustering of malignant cells (TSPAN1_MC2), VECTOR/CytoTRACE2 potency, and TCGA-PAAD prognosis
- 复刻图：`figures/fig02_replica.png` (2499x2671 px)
- 原图并排对比：`figures/fig02_side_by_side.png` (2459x1360 px)

### Fig. 3 (A–J) — Spatial transcriptomics (RCTD, MISTy, 6-NN CellDegree, and NMF niches) of TSPAN1_MC2 in Liver Met vs Primary PDAC
- 复刻图：`figures/fig03_replica.png` (2563x2767 px)
- 原图并排对比：`figures/fig03_side_by_side.png` (2425x1360 px)

### Fig. 4 (A–J) — Identification and phenotypic characterization of Liver Metastasis-related Initial Cells (LMIC)
- 复刻图：`figures/fig04_replica.png` (2707x2772 px)
- 原图并排对比：`figures/fig04_side_by_side.png` (2502x1360 px)

### Fig. 5 (A–J) — CAFs promote PDAC liver metastasis via the SEMA3A–NRP1 signaling axis (CellPhoneDB, CellChat, Meta-analysis, and Spatial Co-localization)
- 复刻图：`figures/fig05_replica.png` (2884x2760 px)
- 原图并排对比：`figures/fig05_side_by_side.png` (2574x1360 px)

### Fig. 6 (A–J) — Regulatory circuitry, PROGENy oncogenic pathways, and DoRothEA/VIPER transcriptional driver YY1 of LMIC
- 复刻图：`figures/fig06_replica.png` (2623x2672 px)
- 原图并排对比：`figures/fig06_side_by_side.png` (2510x1360 px)

### Fig. 7 (A–E) — Metabolic reprogramming (scFEA & scMetabolism/VISION) and Beyondcell pharmacological landscape of LMIC
- 复刻图：`figures/fig07_replica.png` (2935x2959 px)
- 原图并排对比：`figures/fig07_side_by_side.png` (2550x1360 px)

### Fig. 8 (F, H; 8A–E, 8G wet-lab/IHC excluded) — Clinical prognostic validation of NRP1 and SEMA3A in PDAC
- 复刻图：`figures/fig08_replica.png` (2244x1015 px)
- 原图并排对比：`figures/fig08_side_by_side.png` (4136x1360 px)

### Supp. Fig. 1 (A–D) — scRNA-seq preprocessing, scDblFinder doublet status, and QC metrics
- 复刻图：`figures/sfig01_replica.png` (2414x1715 px)
- 原图并排对比：`figures/sfig01_side_by_side.png` (2970x1360 px)

### Supp. Fig. 2 (A–D) — Heterogeneous distribution, correlation, and TCGA-PAAD survival validation of malignant subclusters
- 复刻图：`figures/sfig02_replica.png` (2457x2442 px)
- 原图并排对比：`figures/sfig02_side_by_side.png` (2502x1360 px)

### Supp. Fig. 3 (A–L) — Functional validation (scTour, AUCell), clinical evolution, immunotherapy correlation, and 9-cohort HR meta-analysis of LMIC
- 复刻图：`figures/sfig03_replica.png` (2546x2639 px)
- 原图并排对比：`figures/sfig03_side_by_side.png` (2430x1360 px)

### Supp. Fig. 4 (A–B) — MISTy multi-view spatial dependency landscapes in liver metastasis (GSM8452857) vs primary PDAC (GSM7498817)
- 复刻图：`figures/sfig04_replica.png` (2533x2102 px)
- 原图并排对比：`figures/sfig04_side_by_side.png` (2796x1360 px)

### Supp. Fig. 5 (A–J) — Multidimensional validation of the SEMA3A–NRP1 axis in CAF–LMIC communication
- 复刻图：`figures/sfig05_replica.png` (2474x2237 px)
- 原图并排对比：`figures/sfig05_side_by_side.png` (2604x1360 px)

### Supp. Fig. 6 (B, D; S6A, S6C anatomical diagrams excluded) — Pan-cancer single-cell lineage localization of SEMA3A and NRP1
- 复刻图：`figures/sfig06_replica.png` (2854x1123 px)
- 原图并排对比：`figures/sfig06_side_by_side.png` (4136x1360 px)

### Supp. Fig. 7 (A–D) — YY1 regulatory network, motif/TF correlation, and NRP1–YY1 cross-cohort correlation
- 复刻图：`figures/sfig07_replica.png` (2360x2124 px)
- 原图并排对比：`figures/sfig07_side_by_side.png` (2676x1360 px)

### Supp. Fig. 8 (A–E) — LMIC tissue preference, metabolic gene dependency proxy, and pharmacogenomic IC50 correlation landscape
- 复刻图：`figures/sfig08_replica.png` (2692x2585 px)
- 原图并排对比：`figures/sfig08_side_by_side.png` (2512x1360 px)
