---
type: scenario
id: dimension-reduction-single-cell
title: 降维与单细胞
picks:
- id: templates/scrna-celltype-umap
  note: 细胞类型 UMAP（L2）
- id: templates/marker-bubble-dotplot
  note: 细胞类型 × 基因气泡点图（L2）
- id: methods/scp-standard-workflow
  note: 单细胞标准预处理、降维与聚类
- id: figureya:FigureYa244PCAPlot
  note: bulk PCA 图（L0）
- id: figureya:FigureYa229PCOA
  note: PCoA 图（L0）
- id: figureya:FigureYa254scViolin
  note: 单细胞小提琴（L0）
- id: figureya:FigureYa267scCellChat
  note: CellChat 细胞通讯（L0）
- id: figureya:FigureYa178receptorLigand
  note: 受体—配体图（L0）
tags:
- single-cell
keywords:
- 降维
- PCA
- PCoA
- UMAP
- tSNE
- 单细胞
- 细胞通讯
- marker
- 拟时序
summary: 样本或细胞的降维展示、单细胞注释与 marker、细胞通讯和轨迹。
steps:
- id: qc-batch-dimred
  step: 1
  title: 单细胞质控、双细胞剔除、去批次整合与降维
  method_id: dimensionality-reduction
  when: 拿到原始单细胞或 Bulk 表达矩阵，需完成质控过滤、批次对齐及 PCA/UMAP 降维时
  inputs: []
  outputs: []
  interface: render-umap-groups
  preconditions:
  - 双细胞检测（DoubletFinder/scDblFinder）必须按独立上样样本（library/sample）分别执行，禁止合并全部样本后统一估测
  - 批次整合（Harmony/Seurat）后须核查真实生物学分组是否被过度校正抹平，主成分数须结合碎石图确定
  templates:
  - methods/cell-quality-control
  - methods/doublet-detection
  - methods/batch-integration
  - methods/dimensionality-reduction
  - templates/pca-scree-loadings-panel
  - templates/group-hull-pca
  - templates/fy-pca
  next_steps:
  - clustering-annotation
- id: clustering-annotation
  step: 2
  title: 无监督聚类、细胞类型注释与 Marker 复核
  method_id: cell-type-annotation
  when: 需要为单细胞聚簇赋予可靠生物学身份并输出标准注释图谱与 Marker 点图时
  inputs: []
  outputs:
  - scrna-annotated-cells
  interface: scrna-annotated-cells
  preconditions:
  - UMAP/tSNE 仅保留局部邻域结构，其全局绝对坐标与远距离簇间距不得作为定量距离统计或线性回归自变量
  - 细胞注释必须结合经典正/负向 Marker 表达与组织来源先验交叉复核，不可单凭自动注释工具默认标签定名
  templates:
  - methods/cell-clustering
  - methods/cell-type-annotation
  - templates/scrna-celltype-umap
  - templates/marker-bubble-dotplot
  - templates/scrna-feature-umap-grid
  - templates/nebulosa-kde-umap
  next_steps:
  - downstream-trajectory
  - downstream-communication
- id: downstream-trajectory
  step: 3
  title: 谱系拟时序轨迹与动态基因解析
  method_id: trajectory-inference
  when: 聚焦单一分化谱系，推断细胞状态转换顺序、分支命运与沿伪时序变化的驱动基因时
  inputs:
  - scrna-annotated-cells
  outputs:
  - pseudotime-trajectory-table
  interface: pseudotime-trajectory-table
  preconditions:
  - 拟时序推断仅适用于存在连续分化/状态转换的同一谱系细胞，禁止将无连续关系的上皮/免疫/基质大类强行拼成单一轨迹
  - 轨迹起点须由生物学先验、CytoTRACE 分化潜能或 RNA 速率等独立证据佐证
  templates:
  - methods/trajectory-inference
  - methods/dynamic-feature-analysis
  - templates/diffusion-trajectory-overlay
  - templates/pseudotime-branch-curves
  - templates/scp-feature-heatmap
  next_steps: []
- id: downstream-communication
  step: 4
  title: 细胞通讯与配受体互作网络推断
  method_id: cell-cell-communication
  when: 探索注释后的细胞亚群之间通过分泌型或膜结合配受体对传递的潜在调控信号时
  inputs:
  - scrna-annotated-cells
  outputs:
  - cellchat-lr-table
  interface: cellchat-lr-table
  preconditions:
  - 单细胞配受体通讯缺乏物理空间邻近约束，对极低细胞数亚群（如 <10–20 个细胞）应过滤或降级解读，优先结合空转共定位印证
  templates:
  - methods/cell-cell-communication
  - templates/lr-bubble-matrix
  - templates/cellchat-signaling-ring
  - templates/cellchat-count-heatmap
  next_steps: []
---

# 降维与单细胞

## 什么时候用

- bulk 样本 PCA / PCoA 看分组分离。
- 单细胞 UMAP、marker 气泡图、细胞比例、通讯与轨迹。

## 首选组合

首选按常用顺序排列；`find` 命中本场景时这些条目排在前面。

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[templates/scrna-celltype-umap|单细胞细胞类型 UMAP（铁律7金标版）]] | L2 | ready · 可用 | 细胞类型 UMAP（L2） |
| [[templates/marker-bubble-dotplot|细胞类型 × 基因气泡点图]] | L2 | ready · 可用 | 细胞类型 × 基因气泡点图（L2） |
| [[methods/scp-standard-workflow|单细胞标准预处理、降维与聚类]] | note | ready | 单细胞标准预处理、降维与聚类 |
| `figureya:FigureYa229PCOA` | L0 | catalog | PCoA 图（L0） |
<!-- facts:end -->

## 注意

- L0 条目未在 Wiki 运行，用前先 promote 并原样跑通。
- 单细胞流程参数（分辨率、批次方法）属于分析决策，按课题确认。

<!-- figureya-selection:start -->
## 样式筛选记录

2026-11-02 按作者的 FigureYa 样式筛选更新当前首选展示：原 8 项，当前展示 4 项。

被移除项退出当前首选表；原 `picks` 关系保留用于恢复和溯源，不能据历史关系重新推荐已移除样式。
<!-- figureya-selection:end -->

## 作者备注

<!-- user:start -->
<!-- user:end -->
