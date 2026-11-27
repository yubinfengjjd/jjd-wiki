---
type: scenario
id: pdac-metastasis-spatiotemporal-playbook
title: 肿瘤转移起始细胞时空演化、代谢重编程与单细胞药敏重定位分支树（Playbook）
picks:
- id: methods/doublet-detection
  note: Stage 1：scDblFinder 单细胞双细胞剔除与 ROGUE 聚簇纯度核验
- id: methods/batch-integration
  note: Stage 1：Harmony 原发/转移/正常多中心单细胞去批次整合
- id: methods/genomic-epigenomic-landscape
  note: Stage 1：infercnvpy TotalCNV + scMalignantFinder 恶性上皮判别
- id: templates/nebulosa-kde-umap
  note: 主推默认 · 深色背景 Nebulosa 核密度加权 UMAP 图
- id: methods/trajectory-inference
  note: Stage 2：VECTOR + CytoTRACE2 + destiny + scTour 联合锁定转移起始细胞群体（LMIC）
- id: templates/vector-flow-umap
  note: 可切换画风 · VECTOR 发育向量场与分化潜能 UMAP 图
- id: methods/spatial-transcriptomics-microenvironment
  note: Stage 3（双上游汇合）：RCTD + mistyR + 6-NN CellDegree + RcppML NMF 解析转移生态位
- id: templates/misty-community-network
  note: 主推默认 · MISTy 多视图空间互作社区网络图
- id: templates/visium-hex-celldegree
  note: 可切换画风 · Visium 六边形 6-NN 空间异型连接度（CellDegree）图
- id: templates/nmf-niche-dotbar-combo
  note: 主推默认 · 空间 NMF 微生态因子点阵与通路富集联动图
- id: methods/cell-cell-communication
  note: Stage 4：CellChat + CellPhoneDB 置换检验 + Visium 空间共定位锁定 CAF–LMIC SEMA3A–NRP1
    轴
- id: templates/spatial-lr-coloc-dual
  note: 主推默认 · 空间配受体四态共定位与连续互作评分双联图
- id: methods/gene-set-scoring
  note: Stage 5：AUCell + PROGENy + DoRothEA/VIPER（YY1）+ scFEA + scMetabolism/VISION
    通路与代谢重编程
- id: templates/raincloud-box-combo
  note: 可切换画风 · 叠层核密度-地毯须线-水平箱线组合图（Raincloud Combo）
- id: templates/marginal-hist-scatter
  note: 主推默认 · 分组线性回归置信带与双边缘直方图散点图
- id: methods/immune-infiltration-tme
  note: Stage 6：BayesPrism 单细胞参考 Bulk 反卷积与跨队列临床生存验证
- id: methods/survival-prognosis-analysis
  note: Stage 6：TCGA-PAAD KM/Cox 与 meta::metagen 多队列随机效应 HR Meta 合并
- id: templates/meta-forest-hr
  note: 可切换画风 · 多队列随机效应生存 Meta 分析森林图
- id: templates/mirrored-prop-bar
  note: 可切换画风 · 双向镜像正/负分组细胞比例条形图
- id: methods/drug-sensitivity-repositioning
  note: Stage 7：beyondcell 单细胞药敏特征打分与靶向转移起始细胞药物重定位
- id: templates/drug-sensitivity-rank-lollipop
  note: 主推默认 · 单细胞药物敏感性差异双向棒棒糖图（Beyondcell）
tags:
- single-cell
- transcriptomics
- multi-omics
- survival-analysis
- computational-drug-design
keywords:
- PDAC
- LMIC
- 肝转移起始细胞
- SEMA3A-NRP1
- scDblFinder
- Harmony
- infercnvpy
- CytoTRACE2
- scTour
- RCTD
- mistyR
- CellDegree
- NMF
- CellChat
- BayesPrism
- scFEA
- scMetabolism
- beyondcell
summary: 面向「原发-转移配对 scRNA-seq + 双切片 Visium 空间转录组 + 多队列 Bulk 临床生存 + 单细胞代谢与药敏」的实体瘤转移起始细胞时空演化
  7 阶段分支树（Playbook），覆盖 25 套原生 R/Python 算法实现与 11 套 JTM 2026 顶刊绘图模板。
steps:
- id: scrna-malignancy-qc
  step: 1
  title: Stage 1 · 双细胞剔除、跨组织整合与恶性上皮判别
  method_id: doublet-detection
  when: 拿到原发灶、转移灶与正常对照多样本 scRNA-seq，需在去批次前排除双细胞并精准区分恶性与正常上皮时
  inputs: []
  outputs:
  - scrna-annotated-cells
  interface: scrna-annotated-cells
  templates:
  - methods/doublet-detection
  - methods/cell-quality-control
  - methods/batch-integration
  - methods/cell-type-annotation
  - methods/genomic-epigenomic-landscape
  - templates/scrna-celltype-umap
  - templates/nebulosa-kde-umap
  - templates/roe-cox-heatmap
  next_steps:
  - intratumoral-genenmf-mp
  - malignant-origin-trajectory
  - spatial-niche-deconv
  preconditions:
  - scDblFinder 必须按独立上样样本运行；infercnvpy 恶性上皮判别必须指定同平台已验证的二倍体正常参考细胞（如免疫/内皮细胞）
- id: intratumoral-genenmf-mp
  step: 2
  title: Stage 1B · 恶性上皮瘤内共识元程序（GeneNMF）与 nMP 敏感性诊断
  method_id: molecular-subtyping-clustering
  when: 需在多供体恶性上皮中分解跨样本复现的瘤内异质性共识元程序（MP）并评估候选元程序数 nMP 稳定性时
  inputs:
  - scrna-annotated-cells
  outputs:
  - nmf-k-sensitivity-metrics
  - pathway-score-table
  interface: nmf-k-sensitivity-metrics
  templates:
  - methods/molecular-subtyping-clustering
  - templates/nmf-metaprogram-sensitivity
  next_steps:
  - malignant-origin-trajectory
  - regulatory-metabolic-reprogramming
  preconditions:
  - 必须逐样本拟合 NMF 再跨样本 Ward.D2 聚类构建共识元程序，并执行跨 nMP 敏感性扫描防止单供体主导元程序伪像
- id: malignant-origin-trajectory
  step: 2
  title: Stage 2 · 恶性亚群演化与转移起始细胞（LMIC）锁定
  method_id: trajectory-inference
  when: 在恶性上皮细胞中整合 VECTOR、CytoTRACE2、DiffusionMap 与 scTour 多维潜能/拟时序以定位转移起源亚群时
  inputs:
  - scrna-annotated-cells
  outputs:
  - pseudotime-trajectory-table
  interface: pseudotime-trajectory-table
  templates:
  - methods/trajectory-inference
  - methods/differential-expression
  - methods/gene-set-enrichment
  - templates/vector-flow-umap
  - templates/diffusion-trajectory-overlay
  - templates/gsea-running-enrichment
  next_steps:
  - spatial-niche-deconv
  - regulatory-metabolic-reprogramming
  - clinical-meta-validation
  preconditions:
  - 轨迹与干性推断必须限定在已确认的恶性上皮谱系内运行，并以 CytoTRACE2/VECTOR/scTour 多工具交叉印证起源亚群
- id: spatial-niche-deconv
  step: 3
  title: Stage 3 · 双 Visium 切片反卷积、MISTy 互作社区、6-NN CellDegree 与 NMF 微生态
  method_id: spatial-transcriptomics-microenvironment
  when: 将原发与转移单细胞注释图谱经 RCTD 映射至配对 Visium 切片，量化局部异型邻域连接度与空间生态因子时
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
  - templates/misty-community-network
  - templates/visium-hex-celldegree
  - templates/nmf-niche-dotbar-combo
  - templates/spatial-feature-grid
  next_steps:
  - spatial-lr-crosstalk
  preconditions:
  - 单供体（n=1）原发/转移 Visium 空间切片严禁做患者级统计推断，Spot 级邻域连接度与 NMF 因子仅作空间微生态探索证据并需外部多样本队列验证
- id: spatial-lr-crosstalk
  step: 4
  title: Stage 4 · CellChat × CellPhoneDB 配受体通讯与空间共定位验证
  method_id: cell-cell-communication
  when: 识别基质（CAF/内皮）与转移起始细胞间驱动转移的配受体轴并在 Visium 切片进行四态空间共定位核验时
  inputs:
  - scrna-annotated-cells
  outputs:
  - cellchat-lr-table
  interface: cellchat-lr-table
  templates:
  - methods/cell-cell-communication
  - templates/spatial-lr-coloc-dual
  - templates/lr-bubble-matrix
  - templates/cellchat-signaling-ring
  next_steps:
  - regulatory-metabolic-reprogramming
- id: regulatory-metabolic-reprogramming
  step: 5
  title: Stage 5 · 通路信号（PROGENy）、转录因子（DoRothEA/VIPER）与代谢通量（scFEA/scMetabolism）
  method_id: gene-set-scoring
  when: 解析转移起始细胞下游关键致癌通路、核心驱动转录因子（如 YY1）及代谢通量重编程特征时
  inputs:
  - scrna-annotated-cells
  outputs:
  - pathway-score-table
  interface: pathway-score-table
  templates:
  - methods/gene-set-scoring
  - templates/raincloud-box-combo
  - templates/marginal-hist-scatter
  - templates/pathway-zscore-heatmap
  - templates/metabolism-lollipop-dotplot
  next_steps:
  - clinical-meta-validation
  - single-cell-drug-repurposing
- id: clinical-meta-validation
  step: 6
  title: Stage 6 · BayesPrism Bulk 反卷积、TCGA 预后分层与多队列随机效应 Meta 合并
  method_id: survival-prognosis-analysis
  when: 将单细胞转移起始特征外推至 TCGA 及多中心 Bulk 临床队列验证浸润比例与总生存稳健性时
  inputs:
  - pathway-score-table
  outputs:
  - survival-time-event-group
  interface: survival-time-event-group
  templates:
  - methods/bulk-expression-preprocessing
  - methods/immune-infiltration-tme
  - methods/survival-prognosis-analysis
  - templates/meta-forest-hr
  - templates/mirrored-prop-bar
  - templates/km-survival-curve
  next_steps:
  - single-cell-drug-repurposing
  preconditions:
  - 多队列生存 Meta 合并前必须核对各队列结局定义（OS/PFS）与随访时间单位一致；固定效应与随机效应模型应依据临床/方法学可交换性与目标估计量事前指定，严禁以
    I² 阈值（如 I² > 50%）作为切模规则，并规范报告异质性指标（τ²/I²）与效应区间（含预测区间或不确定度说明）
- id: single-cell-drug-repurposing
  step: 7
  title: Stage 7 · beyondcell 单细胞药敏评分与靶向转移起始细胞药物重定位
  method_id: drug-sensitivity-repositioning
  when: 针对锁定的高危转移起始细胞亚群筛选特异性敏感小分子化合物与潜在重定位治疗方案时
  inputs:
  - scrna-annotated-cells
  outputs:
  - subgroup-effect-table
  interface: subgroup-effect-table
  templates:
  - methods/drug-sensitivity-repositioning
  - templates/drug-sensitivity-rank-lollipop
  - templates/nebulosa-kde-umap
  next_steps: []
---
# 肿瘤转移起始细胞时空演化、代谢重编程与单细胞药敏重定位分支树（Playbook）

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[methods/doublet-detection|双细胞检测]] | L2 | ready · 可用 | Stage 1：scDblFinder 单细胞双细胞剔除与 ROGUE 聚簇纯度核验 |
| [[methods/batch-integration|单细胞批次整合]] | L2 | ready · 可用 | Stage 1：Harmony 原发/转移/正常多中心单细胞去批次整合 |
| [[methods/genomic-epigenomic-landscape|基因组突变、CNV 与表观遗传图谱]] | L2 | ready · 可用 | Stage 1：infercnvpy TotalCNV + scMalignantFinder 恶性上皮判别 |
| [[templates/nebulosa-kde-umap|深色背景 Nebulosa 核密度加权 UMAP 图]] | L2 | ready · 可用 | 主推默认 · 深色背景 Nebulosa 核密度加权 UMAP 图 |
| [[methods/trajectory-inference|拟时序与轨迹推断]] | L2 | ready · 可用 | Stage 2：VECTOR + CytoTRACE2 + destiny + scTour 联合锁定转移起始细胞群体（LMIC） |
| [[templates/vector-flow-umap|VECTOR 发育向量场与分化潜能 UMAP 图]] | L2 | ready · 可用 | 可切换画风 · VECTOR 发育向量场与分化潜能 UMAP 图 |
| [[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]] | L2 | ready · 可用 | Stage 3（双上游汇合）：RCTD + mistyR + 6-NN CellDegree + RcppML NMF 解析转移生态位 |
| [[templates/misty-community-network|MISTy 多视图空间互作社区网络图]] | L2 | ready · 可用 | 主推默认 · MISTy 多视图空间互作社区网络图 |
| [[templates/visium-hex-celldegree|Visium 六边形 6-NN 空间异型连接度（CellDegree）图]] | L2 | ready · 可用 | 可切换画风 · Visium 六边形 6-NN 空间异型连接度（CellDegree）图 |
| [[templates/nmf-niche-dotbar-combo|空间 NMF 微生态因子点阵与通路富集联动图]] | L2 | ready · 可用 | 主推默认 · 空间 NMF 微生态因子点阵与通路富集联动图 |
| [[methods/cell-cell-communication|细胞通讯与配受体网络分析]] | L2 | ready · 可用 | Stage 4：CellChat + CellPhoneDB 置换检验 + Visium 空间共定位锁定 CAF–LMIC SEMA3A–NRP1 轴 |
| [[templates/spatial-lr-coloc-dual|空间配受体四态共定位与连续互作评分双联图]] | L2 | ready · 可用 | 主推默认 · 空间配受体四态共定位与连续互作评分双联图 |
| [[methods/gene-set-scoring|基因集与通路签名打分]] | L2 | ready · 可用 | Stage 5：AUCell + PROGENy + DoRothEA/VIPER（YY1）+ scFEA + scMetabolism/VISION 通路与代谢重编程 |
| [[templates/raincloud-box-combo|叠层核密度-地毯须线-水平箱线组合图（Raincloud Combo）]] | L2 | ready · 可用 | 可切换画风 · 叠层核密度-地毯须线-水平箱线组合图（Raincloud Combo） |
| [[templates/marginal-hist-scatter|分组线性回归置信带与双边缘直方图散点图]] | L2 | ready · 可用 | 主推默认 · 分组线性回归置信带与双边缘直方图散点图 |
| [[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]] | L2 | ready · 可用 | Stage 6：BayesPrism 单细胞参考 Bulk 反卷积与跨队列临床生存验证 |
| [[methods/survival-prognosis-analysis|生存分析与临床预后建模]] | L2 | ready · 可用 | Stage 6：TCGA-PAAD KM/Cox 与 meta::metagen 多队列随机效应 HR Meta 合并 |
| [[templates/meta-forest-hr|多队列随机效应生存 Meta 分析森林图]] | L2 | ready · 可用 | 可切换画风 · 多队列随机效应生存 Meta 分析森林图 |
| [[templates/mirrored-prop-bar|双向镜像正/负分组细胞比例条形图]] | L2 | ready · 可用 | 可切换画风 · 双向镜像正/负分组细胞比例条形图 |
| [[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]] | L2 | ready · 可用 | Stage 7：beyondcell 单细胞药敏特征打分与靶向转移起始细胞药物重定位 |
| [[templates/drug-sensitivity-rank-lollipop|单细胞药物敏感性差异双向棒棒糖图（Beyondcell）]] | L2 | ready · 可用 | 主推默认 · 单细胞药物敏感性差异双向棒棒糖图（Beyondcell） |
<!-- facts:end -->

## 适用场景

面向「原发灶 vs 转移灶配对单细胞转录组 + 配对 10x Visium 空间转录组 + 多中心 Bulk 生存队列」的实体瘤转移机制研究，完整贯通 **QC/恶性判别 → 发育潜能与起始亚群锁定 → 空间反卷积/生态位/异型连接度 → 配受体通讯与空间共定位 → TF/通路/代谢重编程 → 临床多队列 Meta 预后 → 单细胞药敏重定位** 七大环节。

## 关联课题实录

- [[projects/2026-li-pdac-lmic|胰腺导管腺癌肝转移起始细胞（LMIC）与 SEMA3A-NRP1 轴时空多组学解析（Li et al., 2026）]]
- [[methods/pdac-liver-metastasis-spatiotemporal-workflow|胰腺导管腺癌肝转移起始细胞（LMIC）时空多组学与 SEMA3A-NRP1 轴复刻流程]]

## 使用记录

<!-- user:start -->
<!-- user:end -->
