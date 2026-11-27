---
type: scenario
id: arthritis-pan-disease-myeloid-playbook
title: 泛关节炎外周血-滑膜跨组织单细胞与空间髓系免疫互作分支树（Playbook）
picks:
- id: methods/doublet-detection
  note: Stage 1：DoubletFinder 按样本 7.5% 同型校正双细胞剔除
- id: methods/batch-integration
  note: Stage 1：Harmony 多队列外周血/滑膜整合与 LISI 评估
- id: methods/cell-quality-control
  note: Stage 1：ROGUE 0.1–1.0 分辨率熵纯度筛选最优聚簇粒度
- id: templates/cell-prop-radar
  note: 主推默认 · 跨关节炎病种细胞构成雷达图（ggradar）
- id: templates/multicluster-deg-manhattan
  note: 主推默认 · 多亚群差异基因曼哈顿散点图（jjVolcano风格）
- id: methods/cell-type-annotation
  note: Stage 2：PB 单核与滑膜巨噬细胞精细注释及无根相似度树
- id: templates/cluster-similarity-phylo
  note: 主推默认 · 无根层级细胞亚群相似度系统发育树（ape）
- id: methods/gene-set-enrichment
  note: Stage 2：clusterProfiler::GSEA + GseaVis::gseaNb 炎症富集与 5 队列 UpSetR
- id: methods/gene-set-scoring
  note: Stage 3：AUCell 跨组织特征投射、DoRothEA/VIPER MYC 调控子与糖酵解重编程
- id: templates/circos-tf-pathway-ring
  note: 主推默认 · 半圆双环转录因子-靶基因-通路关联图
- id: methods/spatial-transcriptomics-microenvironment
  note: Stage 4：RCTD 滑膜空转反卷积与 SpottedPy Getis-Ord Gi* 热点三元邻域解析
- id: templates/spatial-hotspot-ternary
  note: 主推默认 · 空间热点重心三元坐标图（SpottedPy Ternary）
- id: methods/trajectory-inference
  note: Stage 5：CytoTRACE2 + Slingshot 滑膜单核-巨噬细胞代谢分化轨迹
- id: methods/cell-cell-communication
  note: Stage 6：CellChat + 1,000 次空间置换锁定 NK–CNBP+ 巨噬细胞–T 互作网络
- id: templates/radial-arc-cor-track
  note: 主推默认 · 四分之一圆弧样本比例与相关性同心轨道图
- id: templates/lodo-pr-prevalence-grid
  note: 主推默认 · 跨队列 LODO Precision-Recall 曲线+阳性率基线图
- id: templates/spottedpy-distance-halfviolin
  note: 主推默认 · SpottedPy 空间热点与冷点双向半小提琴距离对比图
- id: templates/cellchat-signaling-role-scatter
  note: 主推默认 · CellChat 信号通路发送-接收强度二维角色散点图
- id: templates/split-category-receptor-heatmap
  note: 主推默认 · ggh4x 彩色功能分类顶条+白缝分块受体热图
- id: templates/permutation-null-hist-vline
  note: 主推默认 · 1,000 次空间标签置换零分布直方图+观测值红虚线
tags:
- single-cell
- transcriptomics
- multi-omics
keywords:
- Arthritis
- RA
- PsA
- AS
- OA
- CNBP+ macrophage
- CD56+CD16- NK
- ANXA1-FPR3
- CD86-CD28
- DoubletFinder
- Harmony
- ROGUE
- SpottedPy
- GseaVis
- RCTD
- CellChat
- Slingshot
- CytoTRACE2
- GSVA
summary: 面向「外周血 + 靶器官（滑膜）配对多病种 scRNA-seq + Visium 空间热点（SpottedPy）+ 糖酵解代谢轨迹 + 多中心 Bulk
  临床回归 + NK-巨噬细胞-T 通讯」的自身免疫关节炎 6 阶段分支树（Playbook）。
steps:
- id: pb-synovium-qc-harmony
  step: 1
  title: Stage 1 · 双细胞剔除（DoubletFinder）、Harmony 跨队列整合与 ROGUE 纯度定 resolution
  method_id: doublet-detection
  when: 拿到多中心外周血与滑膜 scRNA-seq，需按样本过滤双细胞、评估 Harmony LISI 整合效果并用 ROGUE 选择最优聚类分辨率时
  inputs: []
  outputs:
  - scrna-annotated-cells
  interface: scrna-annotated-cells
  templates:
  - methods/doublet-detection
  - methods/batch-integration
  - methods/cell-quality-control
  - templates/scrna-celltype-umap
  - templates/cell-prop-radar
  - templates/multicluster-deg-manhattan
  - templates/kde-contour-cluster-umap
  - templates/paired-donut-slopegraph
  next_steps:
  - pb-to-synovium-myeloid-mapping
  preconditions:
  - DoubletFinder 必须按独立上样样本（sample/library）分别运行，禁止跨样本合并后直接估测双细胞率
  - Harmony 多病种整合后须通过 LISI 与已知标志基因核验生物学病种差异未被过度校正抹平
- id: pb-to-synovium-myeloid-mapping
  step: 2
  title: Stage 2 · 外周血 CNBP+ 单核识别、跨组织特征投射与系统发育亲缘解析
  method_id: cell-type-annotation
  when: 在外周血锁定促炎单核亚群并通过 LODO ROC/PR 与 AUCell 投射验证其滑膜对应巨噬细胞亚群时
  inputs:
  - scrna-annotated-cells
  outputs:
  - pathway-score-table
  interface: pathway-score-table
  templates:
  - methods/cell-type-annotation
  - methods/gene-set-enrichment
  - methods/gene-set-scoring
  - templates/cluster-similarity-phylo
  - templates/gseavis-tri-track
  - templates/circos-tf-pathway-ring
  - templates/roe-composition-tri-heatmap
  - templates/lodo-pr-prevalence-grid
  - templates/spectral-density-ridgeline
  next_steps:
  - spatial-spottedpy-niche
  - metabolic-trajectory-myc
- id: spatial-spottedpy-niche
  step: 3
  title: Stage 3 · Visium RCTD 反卷积、SpottedPy Getis-Ord Gi* 空间热点与三元质心定位
  method_id: spatial-transcriptomics-microenvironment
  when: 在滑膜 Visium 切片验证目标巨噬细胞热点与炎症/MHC-II/糖酵解热点的空间邻近性时
  requires:
  - scrna-annotated-cells
  - visium-spatial-object
  inputs:
  - scrna-annotated-cells
  outputs:
  - cell-proportion-stats
  interface: cell-proportion-stats
  templates:
  - methods/spatial-transcriptomics-microenvironment
  - templates/spatial-hotspot-ternary
  - templates/spatial-feature-grid
  - templates/spottedpy-distance-halfviolin
  - templates/spatial-he-coexpr-raincloud-card
  next_steps:
  - nk-mac-t-crosstalk
  preconditions:
  - 单供体（n=1）Visium 空间切片仅可作为局部生态位共定位描述证据，严禁基于 Spot 计数做患者级统计推断
  - RCTD 反卷积参考单细胞图谱须与目标滑膜组织来源匹配，并剔除低 UMI 边缘组织 Spot
- id: metabolic-trajectory-myc
  step: 4
  title: Stage 4 · MYC 糖酵解/丙酮酸调控网络与 CytoTRACE2 + Slingshot 分化轨迹
  method_id: trajectory-inference
  when: 追踪滑膜单核细胞向促炎 CNBP+ 巨噬细胞演化过程中 MYC 靶标与 ENO1/PKM/LDHA 动态变化时
  inputs:
  - scrna-annotated-cells
  outputs:
  - pseudotime-trajectory-table
  interface: pseudotime-trajectory-table
  templates:
  - methods/trajectory-inference
  - methods/gene-set-scoring
  - templates/pseudotime-branch-curves
  - templates/curved-hub-pathway-net
  - templates/set-venn
  - templates/tf-activity-corr-combo
  - templates/mosaic-marginal-corr-grid
  next_steps:
  - bulk-clinical-validation
- id: bulk-clinical-validation
  step: 5
  title: Stage 5 · 跨物种小鼠/snRNA 验证与 Bulk 多因素临床回归（年龄+性别校正）
  method_id: gene-set-scoring
  when: 将单细胞特征外推至独立 snRNA、小鼠关节炎模型及多套 RA/OA Bulk 队列并检验与 TJC28/SJC28/VASM/DAS28CRP 独立相关性时
  inputs:
  - pathway-score-table
  outputs:
  - pathway-score-table
  interface: pathway-score-table
  templates:
  - methods/gene-set-scoring
  - templates/subgroup-hazard-forest
  - templates/marginal-hist-scatter
  - templates/set-upset
  next_steps:
  - nk-mac-t-crosstalk
  preconditions:
  - 多中心 Bulk 临床回归（TJC28/SJC28/DAS28CRP）必须校正年龄、性别与队列批次效应，跨平台队列不可未校正直接混合建模
- id: nk-mac-t-crosstalk
  step: 6
  title: Stage 6 · CellChat 配受体通讯（ANXA1-FPR3 / CD86-CD28）与 1,000 次空间置换检验
  method_id: cell-cell-communication
  when: 整合滑膜 NK/T 亚群、CellChat 通讯轴与空间共定位 1,000 次标签置换验证 NK–巨噬细胞–T 细胞三方免疫轴时
  inputs:
  - scrna-annotated-cells
  outputs:
  - cellchat-lr-table
  interface: cellchat-lr-table
  templates:
  - methods/cell-cell-communication
  - templates/radial-arc-cor-track
  - templates/lr-bubble-matrix
  - templates/spatial-lr-coloc-dual
  - templates/cellchat-signaling-ring
  - templates/cellchat-signaling-role-scatter
  - templates/cellchat-bubble-highlight-grid
  - templates/split-category-receptor-heatmap
  - templates/permutation-null-hist-vline
  next_steps: []
---
# 泛关节炎外周血-滑膜跨组织单细胞与空间髓系免疫互作分支树（Playbook）

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[methods/doublet-detection|双细胞检测]] | L2 | ready · 可用 | Stage 1：DoubletFinder 按样本 7.5% 同型校正双细胞剔除 |
| [[methods/batch-integration|单细胞批次整合]] | L2 | ready · 可用 | Stage 1：Harmony 多队列外周血/滑膜整合与 LISI 评估 |
| [[methods/cell-quality-control|单细胞质量控制]] | L2 | ready · 可用 | Stage 1：ROGUE 0.1–1.0 分辨率熵纯度筛选最优聚簇粒度 |
| [[templates/cell-prop-radar|细胞亚群跨条件雷达图（Radar）]] | L2 | ready · 可用 | 主推默认 · 跨关节炎病种细胞构成雷达图（ggradar） |
| [[templates/multicluster-deg-manhattan|多亚群差异基因曼哈顿散点图（jjVolcano风格）]] | L2 | ready · 可用 | 主推默认 · 多亚群差异基因曼哈顿散点图（jjVolcano风格） |
| [[methods/cell-type-annotation|细胞类型注释]] | L2 | ready · 可用 | Stage 2：PB 单核与滑膜巨噬细胞精细注释及无根相似度树 |
| [[templates/cluster-similarity-phylo|无根层级细胞亚群相似度系统发育树]] | L2 | ready · 可用 | 主推默认 · 无根层级细胞亚群相似度系统发育树（ape） |
| [[methods/gene-set-enrichment|基因集富集分析]] | L2 | ready · 可用 | Stage 2：clusterProfiler::GSEA + GseaVis::gseaNb 炎症富集与 5 队列 UpSetR |
| [[methods/gene-set-scoring|基因集与通路签名打分]] | L2 | ready · 可用 | Stage 3：AUCell 跨组织特征投射、DoRothEA/VIPER MYC 调控子与糖酵解重编程 |
| [[templates/circos-tf-pathway-ring|半圆双环转录因子-靶基因-通路关联图]] | L2 | ready · 可用 | 主推默认 · 半圆双环转录因子-靶基因-通路关联图 |
| [[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]] | L2 | ready · 可用 | Stage 4：RCTD 滑膜空转反卷积与 SpottedPy Getis-Ord Gi* 热点三元邻域解析 |
| [[templates/spatial-hotspot-ternary|空间热点重心三元坐标图（SpottedPy Ternary）]] | L2 | ready · 可用 | 主推默认 · 空间热点重心三元坐标图（SpottedPy Ternary） |
| [[methods/trajectory-inference|拟时序与轨迹推断]] | L2 | ready · 可用 | Stage 5：CytoTRACE2 + Slingshot 滑膜单核-巨噬细胞代谢分化轨迹 |
| [[methods/cell-cell-communication|细胞通讯与配受体网络分析]] | L2 | ready · 可用 | Stage 6：CellChat + 1,000 次空间置换锁定 NK–CNBP+ 巨噬细胞–T 互作网络 |
| [[templates/radial-arc-cor-track|四分之一圆弧相关性与比例同心轨道图]] | L2 | ready · 可用 | 主推默认 · 四分之一圆弧样本比例与相关性同心轨道图 |
| [[templates/lodo-pr-prevalence-grid|跨队列 LODO 精准-召回曲线（PR Curve）+ 阳性率基线图]] | L2 | ready · 可用 | 主推默认 · 跨队列 LODO Precision-Recall 曲线+阳性率基线图 |
| [[templates/spottedpy-distance-halfviolin|SpottedPy 空间热点与冷点双向半小提琴距离对比图]] | L2 | ready · 可用 | 主推默认 · SpottedPy 空间热点与冷点双向半小提琴距离对比图 |
| [[templates/cellchat-signaling-role-scatter|CellChat 信号通路发送-接收强度二维角色散点图]] | L2 | ready · 可用 | 主推默认 · CellChat 信号通路发送-接收强度二维角色散点图 |
| [[templates/split-category-receptor-heatmap|ggh4x 彩色功能分类顶条+白缝分块受体热图]] | L2 | ready · 可用 | 主推默认 · ggh4x 彩色功能分类顶条+白缝分块受体热图 |
| [[templates/permutation-null-hist-vline|1,000 次空间标签置换零分布直方图+观测值红虚线]] | L2 | ready · 可用 | 主推默认 · 1,000 次空间标签置换零分布直方图+观测值红虚线 |
<!-- facts:end -->

## 适用场景

面向「外周血（循环系统）+ 病灶靶组织（滑膜）配对多病种 scRNA-seq + 10x Visium 空间热点（SpottedPy）+ 多中心 Bulk 临床表型回归」的自身免疫/慢性炎症研究，完整贯通 **DoubletFinder/Harmony/ROGUE → 跨组织特征投射与 LODO 验证 → SpottedPy 空间热点三元定位 → MYC 糖酵解重编程与 Slingshot 轨迹 → 年龄性别校正临床回归 → CellChat 与空间置换检验** 六大阶段。

## 关联课题实录

- [[projects/2026-wang-arthritis-cnbp|泛关节炎外周血与滑膜 CNBP+ 髓系细胞及 NK-巨噬细胞-T 互作解析（Wang et al., 2026）]]
- [[methods/arthritis-cnbp-myeloid-workflow|泛关节炎外周血与滑膜单细胞-空转 CNBP+ 髓系细胞全流程]]
- 上级通用单细胞决策树：[[scenarios/scrna-stepwise-playbook|单细胞转录组步进决策树（Playbook）]]

## 使用记录

<!-- user:start -->
<!-- user:end -->
