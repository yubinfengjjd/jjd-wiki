---
type: scenario
id: differential-enrichment
title: 差异表达与富集分析
picks:
- id: templates/scp-de-volcano
  note: 已确认可换数据的火山图模板（L2）
- id: recipes/figureya-59volcanov2
  note: FigureYa 经典与进阶火山图
- id: recipes/figureya-13gsea-java-update
  note: Java GSEA 输出的多通路美化图
- id: recipes/figureya-61gsva
  note: GSVA 通路评分 + limma 差异
- id: recipes/figureya-39bar
  note: 正负方向发散柱图（接 GSVA 结果）
- id: recipes/figureya-11bubble
  note: 多组富集对角气泡图
- id: recipes/figureya-153ccgraph
  note: 层级关系同心环图
- id: methods/differential-expression
  note: 差异表达方法页
- id: methods/gene-set-enrichment
  note: 基因集富集方法页
tags:
- transcriptomics
keywords:
- 火山图
- 差异表达
- DEG
- limma
- GSEA
- GSVA
- 富集
- GO
- KEGG
- 气泡图
- 通路
summary: 两组或多组的差异基因展示（火山图）与通路层面的结果（GSEA、GSVA、富集气泡/柱图）。
steps:
- id: deg-identification
  step: 1
  title: 差异表达分析与火山图/热图展示
  method_id: differential-expression
  when: 需要比较疾病 vs 对照或亚群间基因表达差异，并展示显著上下调基因全貌时
  inputs:
  - scrna-annotated-cells
  outputs:
  - deg-result-table
  interface: deg-result-table
  preconditions:
  - DESeq2/edgeR 必须输入原始整数 counts（禁止把 TPM/FPKM/已 log 标准化矩阵当作 counts）；芯片或 log-CPM 数据改用
    limma
  - 单细胞跨条件（疾病 vs 对照）比较优先采用供体级 Pseudobulk，避免细胞级 Wilcoxon 伪重复放大假阳性；当任一组供体 <2 或与条件共线时（如
    Libra min_reps=1），强制降级为描述性细胞层统计，严禁将名义 P/FDR 当作可推广组间推断
  - 跨队列正常对照（如 GTEx 正常 vs TCGA 肿瘤）必须拆源质控与批次核验，严禁未校正直接混跑差异表达
  templates:
  - methods/differential-expression
  - templates/scp-de-volcano
  - templates/bulk-de-volcano
  - templates/multicluster-deg-manhattan
  - templates/scp-group-heatmap
  next_steps:
  - ora-gsea-enrichment
  - geneset-activity-scoring
- id: ora-gsea-enrichment
  step: 2
  title: 通路富集分析（ORA / GSEA）与多通路可视化
  method_id: gene-set-enrichment
  when: 基于差异基因子集或全基因排序列表识别显著富集的 GO/KEGG/Hallmark 通路时
  inputs:
  - deg-result-table
  outputs:
  - pathway-score-table
  interface: pathway-score-table
  preconditions:
  - GSEA 必须输入全基因排序列表（按 signed stat 或 log2FC 排序，不可仅传显著 DEG 子集）；ORA 须显式指定实测背景基因集（universe）
  - 跨物种（人/鼠）基因符号大小写与同源映射须在富集前统一核对并检查映射覆盖率
  templates:
  - methods/gene-set-enrichment
  - templates/gsea-running-enrichment
  - templates/gseavis-tri-track
  - templates/kegg-cluster-bubble
  - templates/cluster-kegg-bars
  next_steps:
  - cross-set-integration
- id: geneset-activity-scoring
  step: 3
  title: 样本/细胞级基因集打分（GSVA / ssGSEA / AUCell）
  method_id: gene-set-scoring
  when: 需要将表达矩阵转化为样本或单细胞层面的通路活性得分并进行组间差异比较时
  inputs:
  - scrna-annotated-cells
  outputs:
  - pathway-score-table
  interface: pathway-score-table
  preconditions:
  - AUCell/UCell/ssGSEA/GSVA 原始得分量纲互不兼容，多算法并列展示前必须各自标准化或采用秩聚合（如 irGSEA 双向 RRA，Seurat
    v5 须显式 JoinLayers 并按分层族执行 BH-FDR）
  templates:
  - methods/gene-set-scoring
  - templates/pathway-zscore-heatmap
  - templates/pathway-stat-violin
  - templates/scp-expr-ridge
  - templates/fy-bar
  next_steps:
  - cross-set-integration
- id: cross-set-integration
  step: 4
  title: 多队列差异基因与通路集合交集收敛
  method_id: set-intersection-and-group-stats
  when: 需要整合多个队列或多种富集策略的候选基因/通路并展示交集结构时
  inputs:
  - deg-result-table
  - pathway-score-table
  outputs:
  - candidate-biomarker-list
  interface: candidate-biomarker-list
  preconditions:
  - 跨队列取交集前必须核对基因 ID 版本统一且变化方向（上调/下调）一致，避免反向显著基因被误并入交集
  templates:
  - templates/set-venn
  - templates/set-upset
  - templates/fy-bubble
  next_steps: []
---

# 差异表达与富集分析

## 什么时候用

- 已有差异分析表，要展示整体变化与重点基因。
- 要把多个通路的 GSEA / 富集结果放进一张图。
- 要把样本×基因矩阵转成样本×通路评分再比组间。

## 首选组合

首选按常用顺序排列；`find` 命中本场景时这些条目排在前面。

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[templates/scp-de-volcano|差异表达火山图]] | L2 | ready · 可用 | 已确认可换数据的火山图模板（L2） |
| [[recipes/figureya-59volcanov2|差异表达火山图（经典与进阶）]] | L1 | ready · 运行 pass | FigureYa 经典与进阶火山图 |
| [[recipes/figureya-13gsea-java-update|Java GSEA 结果多通路美化图]] | L1 | ready · 运行 pass | Java GSEA 输出的多通路美化图 |
| [[recipes/figureya-61gsva|GSVA 通路评分与组间差异]] | L1 | ready · 运行 pass | GSVA 通路评分 + limma 差异 |
| [[recipes/figureya-39bar|分组着色柱图与正负富集柱图]] | L1 | ready · 运行 pass | 正负方向发散柱图（接 GSVA 结果） |
| [[methods/differential-expression|差异表达分析]] | L2 | ready · 可用 | 差异表达方法页 |
| [[methods/gene-set-enrichment|基因集富集分析]] | L2 | ready · 可用 | 基因集富集方法页 |
<!-- facts:end -->

## 注意

- 火山图阈值（log2FC、校正 P）按课题定，改阈值含义前先问作者。
- 富集结果图只画上游给定的统计量，不重算 P 值。

<!-- figureya-selection:start -->
## 样式筛选记录

2026-11-02 按作者的 FigureYa 样式筛选更新当前首选展示：原 9 项，当前展示 7 项。

被移除项退出当前首选表；原 `picks` 关系保留用于恢复和溯源，不能据历史关系重新推荐已移除样式。
<!-- figureya-selection:end -->

## 作者备注

<!-- user:start -->
<!-- user:end -->
