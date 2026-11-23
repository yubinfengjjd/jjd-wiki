# Paper #4 (`pmc13169754`) 本机复现源码说明 (`src/`)

- **对应文献**：Wang et al., *Single-cell and spatial profiling of peripheral blood and synovium unveils pro-arthritis CNBP⁺ myeloid cells*, *Journal of Translational Medicine* (2026) 24:673 (`DOI: 10.1186/s12967-026-08075-4`, `PMCID: PMC13169754`).
- **原作者仓库**：`upstream_repo/arthritis/` (`https://github.com/hmudd33-lab/arthritis`, commit `0e21d2fe58f88b5ae621e9d0b1495c266b5e7148`, 无 `LICENSE` 文件)。

## 分步脚本执行顺序（严格单进程串行，固定 `seed = 42`）

1. `00_sample_data.py` & `00_sample_data.R`：下载真实公开 GEO 数据（PB scRNA、Synovium scRNA、Mouse RA scRNA、Visium PsA `GSE228972`、Bulk 队列）并提取 `MOESM2_ESM.xlsx` 官方签名表，分层抽样至本机 P1 规模（保底保留全部重点基因非零表达）。
2. `01_scrna_qc_doublet_harmony.R`：质控、`DoubletFinder (7.5%)`、样本内 + 跨数据集两步 `Harmony`、精确 kNN `LISI` 批次混合评估（替代在 Windows R 4.5.0 编译失败的 C++ `lisi` 包，公式与 Korsunsky et al. 2019 一致）与主要谱系注释。
3. `02_clustering_rogue_annotation.R`：`ROGUE` 分辨率优选（`<0.9`）、PB/滑膜 Myeloid & T/NK & NK 精细亚群注释、`FindAllMarkers (log2FC > 0.1)` 与 Pearson 转录相似性聚类树。
4. `03_proportion_roe_chi2.R`：跨组织/跨疾病细胞比例、`Ro/e` 卡方检验、`CXCR2+` 年龄偏好及滑膜 `CNBP+` 巨噬细胞与 NK 亚群丰度 Spearman 相关性。
5. `04_pathway_aucell_gsea_enrich.R`：`AUCell (aucMaxRank=10%)` 通路与签名打分、`clusterProfiler` GO BP + GSEA (`GseaVis`)、留一数据集交叉验证 `pROC` / `PRROC` 鲁棒性评估。
6. `05_tf_regulon_dorothea_viper.R`：`DoRothEA (A-C)` + `VIPER` 转录因子活性与 `MYC` NES、TF-通路相关性及 `MYC` 靶基因与糖/丙酮酸代谢 DEG 的单侧超几何检验。
7. `06_trajectory_cytotrace_monocle_slingshot.R`：`CytoTRACE2 (v1.1.0)` 干性评分 + 以 `EML4+` 单核细胞为起点的 `Slingshot (v2.16.0)` 拟时序轨迹（`monocle3` 在 Windows R 4.5.0 C++/BPCells 编译失败，诚实记录降级）及 `ENO1/PKM/LDHA` 动态表达。
8. `07_cellchat_crosstalk.R`：`CellChat (v2.2.0)` 滑膜 Myeloid–T/NK 细胞通讯推断（`CD86–CD28` 发送/接收角色与 `ANXA1–FPR3` 配受体对；小规模下 `min_group_size=10, min.cells=5`）。
9. `08_spatial_deconv_spottedpy.py` & `08_spatial_deconv_spottedpy.R`：在公开 GEO PsA Visium 切片（`GSM7146857`、`GSM7146858`）上运行原生 `Cell2location (v0.1.5)` 反卷积（CPU `max_epochs=250`）与 `SpottedPy` Getis-Ord Gi* (`neighbours_parameters=8`) 热点/冷点距离，以及 R 侧 `GSVA ssGSEA`、几何均值共表达和 1,000 次 spot 标签置换检验（ImmPort `SDY2213` 4 张 RA 切片因登录门禁标注为 `excluded_external_cohort`）。
10. `09_bulk_ssgsea_clinical_glm.R`：多 Bulk 队列 `GSVA ssGSEA`、临床指标 Spearman 相关性、年龄/性别校正多因素 `lm()` 森林图数据与 5 队列 `glm(binomial)` 风险基因 UpSet 表。
11. `10_wave1_qa_audit.py` + `figures/extract_palette.py` + `figures/_fig_common.{R,py}`：官方原图 Hex 采样调色板锁定与全量中间表非零方差自动质检。
