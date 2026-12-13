---
type: scenario
id: scrna-stepwise-playbook
title: 单细胞转录组步进决策树（Playbook）
picks:
- id: methods/cell-quality-control
  note: Step 1：按 UMI/基因数/线粒体比例过滤低质量细胞
- id: methods/batch-integration
  note: Step 2：多样本/多批次对齐整合与聚类
- id: methods/cell-type-annotation
  note: Step 3：细胞类型注释与 Marker 复核（核心分叉点）
- id: templates/scrna-celltype-umap
  note: 细胞类型注释 UMAP 主图（主推默认）
- id: templates/cell-prop-flow-bar
  note: 分支 1：细胞组成比例堆叠流带图（主推默认）
- id: templates/roe-centered-colorbar-heatmap
  note: 分支 1：多因素 Cox 与 Ro/e 组织/亚型偏好热图
- id: methods/differential-expression
  note: 分支 2：亚群间/组间差异表达与 Marker 分析
- id: methods/gene-set-scoring
  note: 分支 3：主题基因集多算法活性打分（AUCell/UCell/ssGSEA）
- id: methods/trajectory-inference
  note: 分支 4：关键亚群拟时序轨迹与动态基因
- id: templates/cellchat-circos-multi
  note: 分支 5：CellChat 细胞通讯配受体互作弦图
- id: methods/binary-ml-benchmark
  note: 分支 6：投射 Bulk 临床队列验证与机器学习建模
- id: methods/spatial-transcriptomics-microenvironment
  note: 分支 7（专题子树）：汇合 Visium 空转切片解析空间微环境与免疫排斥
- id: templates/spatial-black-canvas-hotspot
  note: 分支 7：空间转录组特征分布网格（主推默认）
tags:
- single-cell
- transcriptomics
keywords:
- 单细胞步进流程
- 走一步看一步
- UMAP
- 细胞注释
- Ro/e
- 基因集打分
- 拟时序
- CellChat
summary: 单细胞转录组“走一步看一步”步进决策树：从 QC、去批次整合到细胞注释后，展开 7 大下游科研探索分支（含 Branch 7 单细胞 × 空转基质微环境子树），并用标准中间表衔接可视化模板。
steps:
- id: step-1-qc
  step: 1
  title: 单细胞质量控制与双细胞剔除
  method_id: cell-quality-control
  when: 拿到 CellRanger/原始 counts 矩阵，发现高线粒体或双细胞噪音时
  inputs: []
  outputs: []
  templates:
  - methods/cell-quality-control
  - methods/doublet-detection
  next_steps:
  - step-2-integration
  preconditions:
  - 双细胞剔除必须按单样本分别运行（DoubletFinder）；线粒体比例与基因数阈值须结合目标组织生物学特性设定（避免误杀高代谢实质细胞）
  - 跨队列聚类前建议结合 ROGUE 纯度扫频按独立数据集（含低深度/高细胞数队列）核验亚群同质性与分辨率边界
- id: step-2-integration
  step: 2
  title: 多样本批次整合、降维与无监督聚类
  method_id: batch-integration
  when: 多样本合并存在供体/批次偏移，需对齐嵌入并生成 cluster 时
  inputs: []
  outputs: []
  templates:
  - methods/batch-integration
  - methods/dimensionality-reduction
  - methods/cell-clustering
  - templates/scrna-celltype-umap
  next_steps:
  - step-3-annotation
  preconditions:
  - 采用 fastmnn-batchelor 时，先核对跨批共享细胞状态及相同基因空间，并评估生物分组是否与批次混淆。
  - 整合前后批次混合度与谱系保守性须通过 lisi-batch-mixing-audit（iLISI/cLISI）定量审计，统计汇总与配对检验严格限定于独立样本层（严禁细胞级伪重复
    p 值）。
- id: step-3-annotation
  step: 3
  title: 细胞类型注释与 Marker 表达验证
  method_id: cell-type-annotation
  when: 已完成聚类，需要给每个 cluster 赋予可靠生物学身份并输出标准注释表时
  inputs: []
  outputs:
  - scrna-annotated-cells
  templates:
  - methods/cell-type-annotation
  - methods/reference-mapping
  - templates/scrna-celltype-umap
  - templates/scrna-feature-umap-grid
  - templates/seurat-faceted-multibox-dotplot
  next_steps:
  - branch-1-proportion
  - branch-2-deg-enrichment
  - branch-3-geneset-scoring
  - branch-4-trajectory
  - branch-5-cellchat
  - branch-6-bulk-projection
  - branch-7-stromal-spatial-tme
- id: branch-1-proportion
  step: 4
  title: 分支 1：细胞亚群组成比例与 Ro/e 组织偏好
  method_id: cell-proportion-composition
  when: 观察哪类细胞在疾病组显著扩增或萎缩，并检验样本级统计差异时
  inputs:
  - scrna-annotated-cells
  outputs:
  - cell-proportion-stats
  interface: cell-proportion-stats
  templates:
  - templates/cell-prop-flow-bar
  - templates/roe-centered-colorbar-heatmap
  - methods/cell-proportion-composition
  next_steps:
  - branch-2-deg-enrichment
  preconditions:
  - 细胞组成比例差异检验必须以独立供体/患者数作为样本量 n，禁止将单细胞总数当作样本量宣称患者级统计显著性
  - 有同人配对组织时，补零后走 paired-patient-clustered-prop-perm，做配对 Wilcoxon 或患者聚簇置换并按比较校正 BH。
  - 私有样本用稳定匿名键，导出前递归扫描必须零命中；原始映射保留在受限原始层。
- id: branch-2-deg-enrichment
  step: 4
  title: 分支 2：亚群差异表达与通路富集（DEG + ORA/GSEA）
  when: 锁定关键变化亚群后，挖掘疾病 vs 对照差异基因与激活通路时
  method_id: differential-expression
  inputs:
  - scrna-annotated-cells
  outputs:
  - deg-result-table
  interface: deg-result-table
  templates:
  - methods/differential-expression
  - methods/gene-set-enrichment
  - templates/libra-deltapct-volcano
  - templates/dual-scale-pathway-comp-heatmap
  - templates/roe-centered-colorbar-heatmap
  next_steps:
  - branch-3-geneset-scoring
  preconditions:
  - 跨条件（疾病 vs 对照）差异表达应优先使用供体级 Pseudobulk（DESeq2/edgeR/limma），避免细胞级 Wilcoxon 伪重复放大假阳性
  - KEGG ORA 使用 clusterprofiler-kegg-ora 和全检测基因背景。通路得分的单群对其余群比较使用 limma-one-vs-rest-pathway，并记录比较方向。
- id: branch-3-geneset-scoring
  step: 4
  title: 分支 3：主题基因集多算法打分（AUCell / UCell / ssGSEA）
  when: 聚焦乳酸化、PTM 修饰、铁死亡或代谢通路，定位高活性核心亚群时
  method_id: gene-set-scoring
  inputs:
  - scrna-annotated-cells
  outputs:
  - pathway-score-table
  interface: pathway-score-table
  templates:
  - methods/gene-set-scoring
  - templates/borderless-violin-pointrange
  - templates/roe-centered-colorbar-heatmap
  next_steps:
  - branch-4-trajectory
  - branch-5-cellchat
  preconditions:
  - 多算法单细胞打分（如 irGSEA Hallmark 6 法 / CancerSEA 5 法）须在 Seurat v5 下显式 JoinLayers，完整保留
    up/down 双向 RRA 结果并按分层族执行 BH-FDR 校正
  - 代谢活性评分复用 aucell-scrna-scoring，固定 GMT 版本、基因 ID 和 AUC 排名窗口；跨谱系特征打分须执行 noOverlap
    非目标谱系排斥审计避免串扰。
  - 转录因子活性推断（VIPER/decoupleR）开算前须核查目标 TF 在置信度分层中的覆盖度，必要时由 DoRothEA A–C 扩展至 DoRothEA
    A–E 或 CollecTRI 并显式记录库版本。
  - 糖酵解/乳酸代谢/PTM 等基因集打分仅代表转录组代理信号而非蛋白修饰或代谢通量实测；不同算法原始量纲不可直接无标准化 rowSums 冒充通用共识分，单细胞
    hdWGCNA metacell 与单细胞共识聚类亦不得替代独立供体级统计推断。
- id: branch-4-trajectory
  step: 4
  title: 分支 4：关键亚群拟时序轨迹与 RNA 速率
  when: 提取高关注度谱系细分亚群，推断分化起点、状态转换与动态驱动基因时
  method_id: trajectory-inference
  inputs:
  - scrna-annotated-cells
  outputs:
  - pseudotime-trajectory-table
  interface: pseudotime-trajectory-table
  templates:
  - methods/trajectory-inference
  - methods/rna-velocity
  - methods/dynamic-feature-analysis
  - templates/monocle2-ddrtree-pseudotime-ridges
  - templates/dual-scale-pathway-comp-heatmap
  next_steps:
  - branch-6-bulk-projection
  preconditions:
  - 拟时序与 RNA 速率仅在存在真实连续分化关系的同一谱系内运行，禁止把无演化关系的远缘细胞大类硬连成轨迹
  - Monocle 2（DDRTree）分支轨迹须采用客观定根规则（如正常参照亚群占比或最高 CytoTRACE2 干性得分）并留存原生 CellDataSet
    .rds 对象，严禁人工臆断起点
  - monocle3-principal-graph 与 slingshot-principal-curves 均须显式确定起点并留存原生轨迹对象（CDS /
    PseudotimeOrdering .rds）。mgcv-gam-pseudotime-smooth 仅接收同一谱系、方向已定且有限的拟时序。
- id: branch-5-cellchat
  step: 4
  title: 分支 5：细胞通讯配受体互作网络（CellChat）
  when: 探索高活/疾病富集亚群如何通过分泌配受体调控周围微环境细胞时
  method_id: cell-cell-communication
  inputs:
  - scrna-annotated-cells
  outputs:
  - cellchat-lr-table
  interface: cellchat-lr-table
  templates:
  - templates/cellchat-zero-collision-circle
  - templates/cellchat-circos-multi
  - methods/cell-cell-communication
  next_steps: []
  preconditions:
  - 本复刻采用 CellChat v2 全库和原生 S4，或 CellPhoneDB v5 官方置换分支。配体受体表达均值和比例由表达数据计算。
  - 合并来源前核对 accession、orig.ident 和 16-mer 三键，保存同队列内控一致性。
- id: branch-6-bulk-projection
  step: 5
  title: 分支 6：向 Bulk 临床队列投射验证与建模
  when: 将单细胞筛选的核心基因带入外部 TCGA/GEO 临床队列验证预后与诊断价值时
  method_id: shap-explanation
  inputs:
  - candidate-biomarker-list
  outputs:
  - model-prediction-shap
  interface: candidate-biomarker-list
  templates:
  - methods/binary-ml-benchmark
  - methods/shap-explanation
  - templates/km-paired-topbox-survminer
  - templates/outlier-free-classic-grouped-boxplot
  - templates/shap-beeswarm
  next_steps: []
  preconditions:
  - 向 Bulk 队列投射建模必须实行折内防泄漏嵌套验证与独立外部队列锁定评估，严禁全量数据筛特征后再切分测试集
- id: branch-7-stromal-spatial-tme
  step: 4
  title: 分支 7：汇合空转切片解析肿瘤基质微环境（专题子树）
  method_id: spatial-transcriptomics-microenvironment
  when: 当课题除单细胞外还拥有 Visium 空转切片，需要定位基质生态位、免疫排斥与 TLS/TAM 空间通讯时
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
  - methods/gene-set-scoring
  - templates/spatial-black-canvas-hotspot
  - templates/ggtern-gradient-spatial-ternary
  - templates/visium-compact-card-paired-box
  next_steps: []
  preconditions:
  - 单供体（n=1）空转切片严禁做患者级统计推断；空间反卷积须使用同组织来源的单细胞参考图谱并核查 H&E 配准质量与 Visium 切片物理朝向一致性。
  - 使用稀疏 rctd-spatial-deconv 后再调用 spatial-patient-coloc-niche。正式患者级共定位只接收独立患者映射已确证的队列，未映射切片仅作描述。
  - 并行空间解卷积与通路互作路线：先并行执行 cell2location-nb-spatial-deconv（强制原始整数 UMI counts，导出保守 q05
    丰度）与 Visium ssgsea-bulk-scoring，再严格按 (slice_id, spot_id) 联合主键汇合，依次接入 spottedpy-native-hotspot（严禁
    empty_hotspot_default_to_max_distance=TRUE）与 spatial-3group-toroidal-perm（双层父集合三组
    + 上尾三组置换 + 掩膜二维环面平移置换），全部片内检验强制标注 within_slice_spatial_sensitivity 边界。
  - MOESM7[ST] 等公开汇总只匹配同细胞群和相同统计定义。
---
# 单细胞转录组步进决策树（Playbook）

## 什么时候用

- 从单细胞原始 counts 出发，希望“每做完一步、看完中间表与图形结果，再根据生物学现象决定下一步走向哪条支线”。
- 涵盖标准上游预处理（QC、双细胞、批次整合、细胞注释）及注释后的 **7 大下游探索分支**（含分支 7 汇合空转微环境子树 ）。

## 首选组合

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[methods/cell-quality-control|单细胞质量控制]] | L2 | ready · 可用 | Step 1：按 UMI/基因数/线粒体比例过滤低质量细胞 |
| [[methods/batch-integration|单细胞批次整合]] | L2 | ready · 可用 | Step 2：多样本/多批次对齐整合与聚类 |
| [[methods/cell-type-annotation|细胞类型注释]] | L2 | ready · 可用 | Step 3：细胞类型注释与 Marker 复核（核心分叉点） |
| [[templates/scrna-celltype-umap|单细胞细胞类型 UMAP（铁律7金标版）]] | L2 | ready · 可用 | 细胞类型注释 UMAP 主图（主推默认） |
| [[templates/cell-prop-flow-bar|细胞比例堆叠流带图]] | L2 | ready · 可用 | 分支 1：细胞组成比例堆叠流带图（主推默认） |
| [[templates/roe-centered-colorbar-heatmap|顶居中色条 Ro/e 与有符号 Z-score 富集矩阵热图]] | L2 | ready · 可用 | 分支 1：多因素 Cox 与 Ro/e 组织/亚型偏好热图 |
| [[methods/differential-expression|差异表达分析]] | L2 | ready · 可用 | 分支 2：亚群间/组间差异表达与 Marker 分析 |
| [[methods/gene-set-scoring|基因集与通路签名打分]] | L2 | ready · 可用 | 分支 3：主题基因集多算法活性打分（AUCell/UCell/ssGSEA） |
| [[methods/trajectory-inference|拟时序与轨迹推断]] | L2 | ready · 可用 | 分支 4：关键亚群拟时序轨迹与动态基因 |
| [[templates/cellchat-circos-multi|细胞通讯多轨环形图（配受体互作+表达热图+柱状轨）]] | L2 | ready · 可用 | 分支 5：CellChat 细胞通讯配受体互作弦图 |
| [[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]] | L2 | ready · 可用 | 分支 6：投射 Bulk 临床队列验证与机器学习建模 |
| [[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]] | L2 | ready · 可用 | 分支 7（专题子树）：汇合 Visium 空转切片解析空间微环境与免疫排斥 |
| [[templates/spatial-black-canvas-hotspot|纯黑底高对比空间转录组活性热点图（单特征/多通路）]] | L2 | ready · 可用 | 分支 7：空间转录组特征分布网格（主推默认） |
<!-- facts:end -->

## 步进决策树（走一步看一步）

| 阶段 | 当前完成状态 / 观察现象 | 决策判断（When） | 对接中间表（Interface） | 推荐分析与可视化模版 |
|---|---|---|---|---|
| **Step 1** | 原始 counts 导入 | 线粒体比例偏高或高上样量多样本 | `scrna-annotated-cells` | [[methods/cell-quality-control]] · [[methods/doublet-detection]] |
| **Step 2** | 质控完成 | 多供体/多批次存在明显分离偏移 | `scrna-annotated-cells` | [[methods/batch-integration]] · [[methods/cell-clustering]] |
| **Step 3** | 聚类完成 | 结合 Marker 气泡图与 SingleR/参考映射注释 | `scrna-annotated-cells` | [[methods/cell-type-annotation]] · [[templates/scrna-celltype-umap]] / [[templates/scrna-celltype-umap]] · [[templates/seurat-faceted-multibox-dotplot]] |
| **Step 4.1** | 注释完成 → 看比例 | 某类免疫/上皮/基质细胞在疾病组明显增多或具有组织偏好 | `cell-proportion-stats` | [[templates/cell-prop-flow-bar]] / [[templates/roe-centered-colorbar-heatmap]] /  ·  |
| **Step 4.2** | 注释完成 → 看差异 | 找出目标亚群疾病 vs 对照 DEG 与 KEGG/GO 通路 | `deg-result-table` | [[methods/differential-expression]] · [[methods/gene-set-enrichment]] · [[templates/libra-deltapct-volcano]] · [[templates/roe-centered-colorbar-heatmap]] ·  /  |
| **Step 4.3** | 注释完成 → 看主题活性 | 关注乳酸化/铁死亡/PTM/代谢等特定基因集得分 | `pathway-score-table` | [[methods/gene-set-scoring]] · [[templates/borderless-violin-pointrange]]  · [[templates/borderless-violin-pointrange]] |
| **Step 4.4** | 聚焦核心谱系 → 看演化 | 探索高活亚群的分化起点、分支与驱动基因 | `pseudotime-trajectory-table` | [[methods/trajectory-inference]] · [[templates/monocle2-ddrtree-pseudotime-ridges]] / [[templates/monocle2-ddrtree-pseudotime-ridges]] · [[methods/rna-velocity]] · [[methods/dynamic-feature-analysis]] |
| **Step 4.5** | 聚焦核心谱系 → 看互作 | 分析高活亚群与其他细胞的配受体通讯 | `cellchat-lr-table` |  /  /  / [[templates/cellchat-zero-collision-circle]] / [[templates/cellchat-circos-multi]] · [[templates/cellchat-circos-multi]] |
| **Step 4.6 (Branch 7)** | 注释完成 + 拥有 Visium 空转切片 | 双上游汇合（`scrna-annotated-cells` + `visium-spatial-object`），解析空间生态位、免疫排斥与空间通讯 | `cell-proportion-stats` | 跳转专题子树  · [[methods/spatial-transcriptomics-microenvironment]] · [[templates/spatial-black-canvas-hotspot]] / [[templates/spatial-black-canvas-hotspot]] /  |
| **Step 5** | 锁定候选靶基因 → 临床验证 | 投射至 TCGA/GEO Bulk 队列验证免疫相关性、检查点与预后建模 | `candidate-biomarker-list` → `model-prediction-shap` | [[methods/immune-infiltration-tme]] · [[methods/survival-prognosis-analysis]]  · [[templates/outlier-free-classic-grouped-boxplot]] · [[templates/km-paired-topbox-survminer]] · [[templates/shap-beeswarm]] |

## 实操案例与专题子树

- **肿瘤基质 × 空转专题子树**：
- **空间蛋白组 × mROI 免疫编辑专题子树**：
- **课题走线实录卡**： [[projects/2026-asthma-lactylation-scrna|哮喘单细胞与 Bulk 多队列乳酸代谢相关基因集、共识分型与机器学习诊断挖掘]]

## 注意

- 细胞级差异检验（`FindMarkers` / Wilcoxon）不能直接代替样本级统计学推断，关键亚群比例和基因变化建议配合样本级聚合验证。
- 进入 Step 4.4（拟时序）前务必从全细胞注释表中提取同一发育谱系并重新标准化降维，避免跨谱系强行拟合轨迹。

<!-- user:start -->
<!-- user:end -->

- **泛关节炎外周血-滑膜跨组织单细胞与空间髓系免疫互作子树**：（覆盖 DoubletFinder/ROGUE/Harmony/LISI → noOverlap & DoRothEA A–E 活性/TF → Slingshot 同步主曲线 → 并行 Cell2location NB 解卷积 + Visium ssGSEA 按 `(slice_id, spot_id)` 汇合 → 原生 SpottedPy 空间热点三元距离 + 掩膜二维环面平移三组置换 → NK-巨噬细胞-T 通讯轴）
