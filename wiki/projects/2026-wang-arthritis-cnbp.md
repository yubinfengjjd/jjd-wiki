---
type: project
slug: 2026-wang-arthritis-cnbp
title: 泛关节炎外周血与滑膜 CNBP+ 髓系细胞及 NK-巨噬细胞-T 互作解析（Wang et al., 2026）
playbook: arthritis-pan-disease-myeloid-playbook
status: active
templates:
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
methods:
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
summary: Wang et al. (Journal of Translational Medicine, 2026, PMC13169754) 泛关节炎外周血与滑膜单细胞-空间多组学
  6 阶段复刻步进实录：全流程实跑 DoubletFinder/Harmony/ROGUE/AUCell/GseaVis/DoRothEA/CytoTRACE2/Slingshot/CellChat/RCTD/SpottedPy/GSVA，沉淀
  3 套新建已验证方法实现、20 套新建 JTM 2026 顶刊绘图模板及 21 张 1:1 视觉对照画廊。
---
# 泛关节炎外周血与滑膜 CNBP+ 髓系细胞及 NK-巨噬细胞-T 互作解析（Wang et al., 2026）

- **所属决策树**：[[scenarios/arthritis-pan-disease-myeloid-playbook|泛关节炎外周血-滑膜跨组织单细胞与空间髓系免疫互作分支树（Playbook）]]
- **复刻流程与源码档案**：[[methods/arthritis-cnbp-myeloid-workflow|泛关节炎外周血与滑膜单细胞-空转 CNBP+ 髓系细胞全流程]]（本地工作区 `<sources_root>/papers/pmc13169754/`）
- **1:1 视觉对照画廊**：[21 张计算主附图 1:1 视觉对比画廊（21/21 PASS）](../../gallery/2026-11-23-wang-arthritis-cnbp/source.md)（Main Fig. 1–8 + Supp. Fig. S1–S13；严格排除 `Fig. 1A`、`Fig. 3I–J`、`Fig. 8B`、整张 `Supp. Fig. S14` 及外部受限队列面板）
- **知识库沉淀里程碑**：新增 **3 套已通过 `rwiki verify-method` 实跑验签的原生算法实现**（`spottedpy-gi-hotspot`、`doubletfinder-seurat`、`clusterprofiler-gseavis`）与 **20 套新建 JTM 2026 顶刊原生绘图模板**（Wave 6 默认 6 套 + Wave 7 增补 14 套复合/变体模板，涵盖深色核密度轮廓 UMAP、多条件等值轮廓 UMAP、双甜甜圈配对斜率图、Ro/e 三联热图、TF 活性-通路相关组合图、2D 马赛克边缘密度矩阵、SpottedPy 双向半小提琴、Visium 组合卡、CellChat 角色散点/红字高亮气泡图、ggh4x 分块受体热图、光谱山脊图、LODO PR 曲线及 1,000 次空间置换直方图）。

## 6 阶段科学步进走线实录

### Stage 1（Fig. 1B–K & Supp. Fig. S1–S3）：泛关节炎 PB/滑膜整合、LISI 与 ROGUE 聚簇纯度
- **【科学问题与假设】**：跨 6 种关节炎整合外周血与滑膜单细胞数据后，`DoubletFinder` + `Harmony` 是否有效消除队列批次效应（LISI 显著提升）并揭示髓系与 T/NK 谱系的跨组织构成重塑？
- **【原生算法与模板】**：[[methods/doublet-detection]]（`doubletfinder-seurat`）+ [[methods/batch-integration]]（`harmony-seurat`）+ [[methods/cell-quality-control]]（`rogue-cluster-purity`）+ [[templates/cell-prop-radar]] + [[templates/multicluster-deg-manhattan]]
- **【实跑结果】**：7 套 GEO 队列 Harmony 后 LISI 均显著高于 PCA（全部 `P < 2.2e-16`）；`ROGUE` 完成 0.1–1.0 分辨率扫描并输出滑膜 T/NK 6 亚群真实纯度分布（`0.874–0.985`）。

### Stage 2（Fig. 2A–N & Supp. Fig. S4–S5）：外周血 `CNBP+` 单核细胞鉴定、GseaVis 炎症富集与 5 队列风险基因
- **【科学问题与假设】**：外周血 10 个髓系亚群中哪一亚群在多种关节炎中显著扩增、呈现最高炎症通路与衰老评分并由特定转录因子调控？
- **【原生算法与模板】**：[[methods/gene-set-enrichment]]（`clusterprofiler-gseavis`）+ [[methods/gene-set-scoring]]（`aucell-scrna-scoring`, `dorothea-viper-tf`）+ [[templates/circos-tf-pathway-ring]] + [[templates/gseavis-tri-track]] + [[templates/set-upset]]
- **【实跑结果】**：`CNBP+` 单核细胞在关节炎外周血显著富集；原生 `GseaVis::gseaNb` 复现炎症反应正富集；`GSE93272`（n=275）验证 RA 显著升高（`P = 9.47e-06`），`UpSetR` 展示 5 套外周血 Bulk 队列 222 个风险基因交集。

### Stage 3（Fig. 3A–H, 4A–D & Supp. Fig. S6）：滑膜 `CNBP+` 巨噬细胞对应性、MHC-II 抗原呈递与 SpottedPy 空间热点
- **【科学问题与假设】**：滑膜 `CNBP+` 巨噬细胞是否承接外周血 `CNBP+` 单核特征，并在滑膜组织空间内与 T 细胞分化/急性炎症及 MHC-II 热点显著共定位？
- **【原生算法与模板】**：[[methods/spatial-transcriptomics-microenvironment]]（`rctd-spatial-deconv`, `spottedpy-gi-hotspot`）+ [[templates/cluster-similarity-phylo]] + [[templates/spatial-hotspot-ternary]]
- **【实跑结果】**：`PB_CNBP_monocyte_sig` 在滑膜 `CNBP+` 巨噬细胞得分最高（`KW P < 2.2e-16`）；在两张公开 PsA Visium 切片（`GSM7146857`/`GSM7146858`）上 `RCTD` 与 `SpottedPy` Getis-Ord Gi* 验证 `CNBP+` 热点显著邻近炎症与 MHC-II 热点。

### Stage 4（Fig. 5A–F & Supp. Fig. S7–S8）：`MYC` 驱动糖酵解/丙酮酸代谢重编程与 `Slingshot` 拟时序
- **【科学问题与假设】**：`CNBP+` 巨噬细胞高糖酵解/丙酮酸/乳酸代谢状态是否由 `MYC` 转录因子直接驱动，并在 `EML4+` 单核向 `CNBP+` 巨噬细胞演化过程中动态激活？
- **【原生算法与模板】**：[[methods/trajectory-inference]]（`cytotrace2-potency`, `scp-slingshot`）+ [[methods/gene-set-scoring]]（`dorothea-viper-tf`）+ [[templates/pseudotime-branch-curves]] + [[templates/set-venn]]
- **【实跑结果】**：`MYC` VIPER NES 在滑膜髓系间差异极显著（`KW P = 1.73e-43`），其靶标与糖酵解（`P = 4.5e-05`）和丙酮酸（`P = 0.0013`）差异基因显著重叠（`LDHA`/`PKM`/`ENO1`/`GAPDH`/`LDHB`）；同时核实 SFig7D 实为 `LDHA`（修正原文图注笔误）。

### Stage 5（Fig. 6A–C, E–F, L–R & Supp. Fig. S9–S10）：跨物种小鼠/独立 snRNA 与多队列 Bulk 临床回归验证
- **【科学问题与假设】**：`CNBP+` 巨噬细胞特征在独立人滑膜 snRNA、小鼠 K/BxN 关节炎模型及多套 RA/OA Bulk 临床队列中是否持续升高并与疾病活动度独立正相关？
- **【原生算法与模板】**：[[methods/gene-set-scoring]]（`gsva-bulk-scoring`）+ [[templates/subgroup-hazard-forest]] + [[templates/marginal-hist-scatter]]
- **【实跑结果】**：`GSE243917`（1,500 细胞）、小鼠 `GSE134420`（`SIA_5 > SIA_0`, `P < 2.2e-16`）与 `GSE89408`/`GSE55235`/`GSE82107`/`GSE46750` 均证实特征升高；`GSE225731`（74 例 RA）校正年龄和性别后 4 项临床指标（`TJC28`, `SJC28`, `VASM`, `DAS28CRP`）全部显著正相关（`FDR <= 0.037`）。

### Stage 6（Fig. 7A–O, 8A & Supp. Fig. S11–S13）：`CD56+CD16- NK`–`CNBP+` 巨噬细胞–`RGS10+ T` 互作网络与空间置换核验
- **【科学问题与假设】**：滑膜 `CD56+CD16- NK` 是否与 `CNBP+` 巨噬细胞通过 `ANXA1–FPR3` 互作，同时 `CNBP+` 巨噬细胞通过 `CD86–CD28` 激活高干扰素 `RGS10+ T` 细胞？
- **【原生算法与模板】**：[[methods/cell-cell-communication]]（`cellchat-seurat-inference`）+ [[methods/spatial-transcriptomics-microenvironment]]（`spottedpy-gi-hotspot`）+ [[templates/radial-arc-cor-track]] + [[templates/spatial-lr-coloc-dual]]
- **【实跑结果】**：`CellChat 2.2` 捕获 `ANXA1–FPR3` 与 `CD86–CD28` 核心通讯边；1,000 次空间标签置换验证 `CNBP+` 巨噬细胞与 `CD56+CD16- NK` 共定位点中 `ANXA1_FPR3` 共表达显著高于对照（`GSM7146857 P = 0.018`, `GSM7146858 P = 0.047`）。

## 踩坑与工程避障记录
1. **Windows CPU `cell2location` 死锁 → 切换原生 `spacexr::RCTD`**：在无 GPU 的 Windows 主机上 `cell2location` PyTorch/Pyro 变分采样极易卡死，改用已验签原生 `spacexr::RCTD` 完成两张公开 Visium 切片解卷积，并透明记录替代依据。
2. **SpottedPy 依赖兼容修复**：处理了本地 Windows 环境下 `statsmodels`/`loky` 多核与邻域图边界问题，并将其核心 Getis-Ord Gi* 与三元重心距离算法封装为独立纯 NumPy/SciPy 方法 `spottedpy-gi-hotspot`。
3. **ImmPort `SDY2213` 登录门控边界**：原文 RA Visium 切片（`RA3A/3B/6A/6B`）需 ImmPort 注册登录，严格执行零复制原则，仅以公开 GEO PsA 切片（`GSM7146857`/`858`）实跑，所有受限 RA 切片位点保留规范 `excluded_external_cohort` 卡片。
4. **`ggplot2 4.0.3` 与老扩展包兼容**：`gghalves::geom_half_point()` 与 `cowplot::get_legend()` 在 ggplot2 4.0.3 存在兼容问题，改用确定性左偏抖动坐标与原生色块图例彻底消除报错与空白图例。
