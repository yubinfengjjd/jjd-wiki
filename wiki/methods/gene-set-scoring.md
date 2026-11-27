---
type: method
id: gene-set-scoring
title: 基因集与通路签名打分
status: ready
tags:
- 单细胞分析
- 转录组
inputs:
- scrna-annotated-cells
outputs:
- pathway-score-table
source:
  kind: repo
  url: https://github.com/zhanghao-njmu/scp
  commit: b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0
license: GPL-3
cite:
- 'SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)'
favorite: false
method_kind: analysis
purposes:
- 差异与功能分析
summary: 覆盖单细胞与 Bulk 通路签名打分（AddModuleScore / AUCell / GSVA）、14 通路活性推断（PROGENy）、DoRothEA
  + VIPER 转录因子调控子与虚拟蛋白活性推断（Virtual Inference of Protein-activity）、scMetabolism + VISION
  代谢通路打分，以及 scFEA PyTorch 图神经网络单细胞代谢通量与化学计量平衡动力学模拟（7 套已验证原生 R/Python 实现）。
data_contract:
  input: Seurat 对象 + 命名基因集列表；同一数据集、同一 assay/slot 内比较。
  output: 每细胞×基因集的相对分数（Seurat metadata）或长表；不产出富集 p 值。
implementations:
- id: scp-cellscoring
  title: SCP CellScoring 的 Seurat/AddModuleScore 分支
  impl_tier: default
  language: R
  modality: scRNA-seq
  source_paper: SCP
  entrypoint: code/analysis.R:run_gene_set_scoring
  dependencies:
  - Seurat
  - SeuratObject
  - Matrix
  - BiocParallel
  - rlang
  - ggplot2
  verification: verification/scp-cellscoring-standalone.json
- id: progeny-pathway-activity
  title: PROGENy 14 经典信号通路活性推断与亚群 Z-score 汇总
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-cai-stromal-tme
  entrypoint: code/progeny_pathway_activity.R:run_progeny_pathway_activity
  dependencies:
  - progeny
  - stats
  - utils
  verification: verification/progeny-pathway-activity.json
- id: aucell-scrna-scoring
  title: 原生 AUCell 单细胞秩次基因集活性打分
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/aucell_scrna_scoring.R:run_aucell_scrna_scoring
  dependencies:
  - AUCell
  verification: verification/aucell-scrna-scoring.json
- id: dorothea-viper-tf
  title: 原生 DoRothEA + VIPER 单细胞转录因子活性推断
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/dorothea_viper_tf.R:run_dorothea_viper_tf
  dependencies:
  - dorothea
  - stats
  - utils
  - viper
  verification: verification/dorothea-viper-tf.json
- id: gsva-bulk-scoring
  title: 原生 GSVA Bulk 转录组通路变异打分
  impl_tier: variant
  language: R
  modality: Bulk RNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/gsva_bulk_scoring.R:run_gsva_bulk_scoring
  dependencies:
  - GSVA
  verification: verification/gsva-bulk-scoring.json
- id: scmetabolism-vision
  title: 原生 scMetabolism + VISION 单细胞代谢通路活性打分
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/scmetabolism_vision.R:run_scmetabolism_vision
  dependencies:
  - scMetabolism
  - VISION
  verification: verification/scmetabolism-vision.json
- id: scfea-gnn-flux
  title: scFEA 风格 PyTorch 代谢流与化学计量平衡神经推断
  impl_tier: variant
  language: Python
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/scfea_gnn_flux.py:run_scfea_gnn_flux
  dependencies:
  - torch
  - numpy
  - pandas
  verification: verification/scfea-gnn-flux.json
- id: irgsea-multi-method-rra
  title: 原生 irGSEA 多算法通路活性打分与双向 RRA 集成（含分层 BH-FDR）
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: pmc13788201
  entrypoint: code/irgsea_multi_method_rra.R:run_irgsea_multi_method_rra
  dependencies:
  - irGSEA
  - Seurat
  - SeuratObject
  - Matrix
  - stats
  verification: verification/irgsea-multi-method-rra.json
keywords:
- AddModuleScore
- AUCell
- UCell
- ssGSEA
- singscore
- pathway score
- SCP
- dorothea
- viper
- GSVA
- scMetabolism
- VISION
- torch
- PROGENy
- 虚拟蛋白活性
- 虚拟细胞
- 转录因子活性
- 调控子
- 单细胞代谢
- 代谢通量
- 代谢动力学模拟
- scFEA
- 图神经网络
- 动力学模拟
- 通路活性
figure_relations:
- figure: templates/pathway-stat-violin
  compatibility: adaptable
  reason: 通路签名分数按细胞类型/组展示分布，可复用小提琴模板；模板不重算分数或检验。
  prerequisites:
  - 同一 pathway 定义和单位；celltype/group 标签一致。
  - p/mean/SD 由分析阶段预计算并说明来源；细胞水平 p 仅作描述，不能当样本级推断。
  adaptation: 导出 render-grouped-values.csv 和可选的 render-group-summaries.csv；细胞级 p 只作描述。
  evidence:
  - methods/gene-set-scoring.md#输出
  - methods/scrna-pathway-signature-ensemble.md#知识关联检查
  - methods/scrna-pathway-signature-ensemble.md#输出
  - layouts/2026-10-22-glaucoma-scrna__fig06-pathway-violin.md#适用
  - templates/pathway-stat-violin/spec.json
  - templates/pathway-stat-violin/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
- figure: templates/scrna-feature-umap-grid
  compatibility: adaptable
  reason: 多条基因集打分结果可按特征展开为单细胞 UMAP 网格（default 主推连续分布画风）；模板不重算打分。
  prerequisites:
  - 同一细胞集与同源 UMAP 坐标；各特征得分尺度与截取上限说明。
  adaptation: 导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature,
    value）。
  evidence:
  - methods/gene-set-scoring.md#输出
  - templates/scrna-feature-umap-grid/spec.json
  verification:
    state: not_run
    scope: 2026-11-19 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/pathway-zscore-heatmap
  compatibility: adaptable
  reason: PROGENy 等通路活性或功能模块基因集跨亚群 Z-score 均值可切换为 variant 分块矩阵热图；模板不重算打分。
  prerequisites:
  - Z-score 按亚群聚合后跨群标准化；不同打分算法的分数不可直接混在同一标尺。
  adaptation: 导出 pathway_zscore_heatmap.csv（cluster, feature, block, zscore, 可选 is_deg）。
  evidence:
  - methods/gene-set-scoring.md#输出
  - templates/pathway-zscore-heatmap/spec.json
  verification:
    state: not_run
    scope: 2026-11-19 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/metabolism-lollipop-dotplot
  compatibility: adaptable
  reason: 各亚群 Top 代谢通路富集/打分强度与倍数变化可切换为 variant 棒棒糖点图；模板不重算打分。
  prerequisites:
  - 统一背景与归一化口径；相同通路跨亚群横向比较须保持同一评分标准。
  adaptation: 导出 metabolism_lollipop.csv（cluster, pathway, neg_log10_pval, fold_enrichment）。
  evidence:
  - methods/gene-set-scoring.md#输出
  - templates/metabolism-lollipop-dotplot/spec.json
  verification:
    state: not_run
    scope: 2026-11-19 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/stage-track-block-heatmap
  compatibility: adaptable
  reason: 跨临床分期/微区样本的 ssGSEA 通路活性或特征基因 Z-score 可切换为 variant 顶部分期色带+分块热图（Cancer Discovery
    画风）；模板不重算打分。
  prerequisites:
  - 得分矩阵列名与 sample_meta.sample_id 按键严格对齐；同块特征采用一致的标准化与截断尺度。
  adaptation: 导出 stage_heatmap_scores.csv 与 stage_sample_meta.csv（sample_id, site）。
  evidence:
  - methods/gene-set-scoring.md#输出
  - templates/stage-track-block-heatmap/spec.json
  - templates/stage-track-block-heatmap/verify/verify.json
  verification:
    state: not_run
    scope: 2026-11-21 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/faceted-overlap-density
  compatibility: adaptable
  reason: 特征基因或基因集签名在两组样本（如 MIS vs EM/IM）间的分布差异可绘制为分面半透明重叠高斯核密度图与顶部红色显著性星号横线。
  prerequisites:
  - 每组样本量 >= 3 且方差非零以支持高斯 KDE 拟合。
  adaptation: 导出 gene_group_density_long.csv（gene, sample_id, group, log2_expr）。
  evidence:
  - methods/gene-set-scoring.md#输出
  - templates/faceted-overlap-density/spec.json
  verification:
    state: not_run
    scope: 2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/pheatmap-grouped-bordered
  compatibility: adaptable
  reason: pheatmap 紧凑黑框 4 组热图（顶部注释条+左侧竖色条+完整通路名），可切换为 variant 代谢/通路热图。
  prerequisites:
  - 提供分组特征均值矩阵。
  adaptation: 导出 pheatmap_grouped_scores.csv。
  evidence:
  - methods/gene-set-scoring.md#输出
  - templates/pheatmap-grouped-bordered/spec.json
  verification:
    state: not_run
    scope: 2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    evidence:
    - templates/pheatmap-grouped-bordered/verify/figure.png
- figure: templates/circos-tf-pathway-ring
  compatibility: adaptable
  reason: DoRothEA/VIPER 或 SCENIC 推断的转录因子-靶基因-通路调控关系可绘制为默认（default）半圆双环关联图；模板不执行调控子推断。
  prerequisites:
  - 已筛选核心转录因子及其高置信靶基因与调控方向（mor）。
  adaptation: 导出 tf_target_ring.csv（tf, target, mor, pathway）。
  evidence:
  - methods/gene-set-scoring.md#输出
  - templates/circos-tf-pathway-ring/spec.json
  verification:
    state: not_run
    scope: '2026-11-23 核对契约并通过 Paper #4 真实 PB CNBP+ TF 靶基因表 verify-template 验证。'
    evidence:
    - templates/circos-tf-pathway-ring/verify/figure.png
next_steps:
- direction: 方向 1：按高/低活性得分分组深挖差异与轨迹
  when: 识别出高活性细胞亚群（如 High-Lactylation 亚群）后，比较高低分组差异或拟时序动态时
  analysis_templates:
  - methods/differential-expression
  - methods/trajectory-inference
  intermediate_interface: deg-result-table
  viz_templates:
  - templates/pathway-stat-violin
  - templates/scp-expr-ridge
  - templates/scp-feature-heatmap
  - templates/scrna-feature-umap-grid
  - templates/pathway-zscore-heatmap
  - templates/metabolism-lollipop-dotplot
- direction: 方向 2：高/低活性亚群间 CellChat 细胞通讯比较
  when: 探究主题打分高活性亚群与微环境其他细胞的配受体信号差异时
  analysis_templates:
  - methods/cell-cell-communication
  - recipes/figureya-310cpdbchordgramv2
  intermediate_interface: cellchat-lr-table
  viz_templates:
  - templates/cellchat-circos-multi
  - templates/scp-flow-chord
  - templates/scp-flow-sankey
- direction: 方向 3：主题基因集投射 Bulk 队列分型与预后建模
  when: 将主题基因集用于 Bulk 队列分子分型、生存分层与机器学习建模时
  analysis_templates:
  - methods/survival-prognosis-analysis
  - recipes/figureya-69cancersubtype
  - recipes/figureya-293plus-binaryclassificationml
  - methods/shap-explanation
  intermediate_interface: model-prediction-shap
  viz_templates:
  - templates/km-survival-curve
  - templates/subgroup-hazard-forest
  - templates/shap-beeswarm
data_domains:
- single-cell
- bulk-transcriptomics
render_bridges:
- interface: render-feature-heatmap
  from_output: pathway-score-table
  extractor_note: 将逐细胞通路打分或特征基因矩阵按细胞群排序展开为长表（matrix, feature, cell, group, value,
    matrix_order, feature_order, cell_order, group_order）。
  unit: 通路/特征 × 单细胞
- interface: render-cell-feature-values
  from_output: pathway-score-table
  extractor_note: 提取每个细胞在目标基因集或关键特征上的评分值及分组排序（cell, feature, value, group, feature_order,
    group_order），供分组山脊密度图渲染。
  unit: 单细胞 × 通路/特征
- interface: render-grouped-values
  from_output: pathway-score-table
  extractor_note: 按 celltype 与实验条件 group 导出逐细胞通路评分（celltype, group, value），供分组小提琴图展示（细胞级统计不替代样本级推断）。
  unit: 单细胞 × 通路
---
# 基因集与通路签名打分

<!-- facts:start -->
- 来源：https://github.com/zhanghao-njmu/scp（b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0）
- 许可证：GPL-3
- 引用：SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)
- 标签：单细胞分析、转录组
- 分析用途：差异与功能分析
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/irgsea-bidirectional-rra-bubble|双向多亚群通路富集气泡图（含左聚类树与未检叉号标记）]]（ready） · [[templates/outlier-free-classic-grouped-boxplot|无外框去离群点经典轴多特征分组箱线图（纯画布）]]（ready） · [[templates/stacked-zero-gap-multi-method-violin|零间距多算法纵向堆叠纯色小提琴图（VlnPlot堆叠风格）]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/gene-set-scoring/code/analysis.R](/files/wiki/methods/gene-set-scoring/code/analysis.R) · [methods/gene-set-scoring/code/aucell_scrna_scoring.R](/files/wiki/methods/gene-set-scoring/code/aucell_scrna_scoring.R) · [methods/gene-set-scoring/code/dorothea_viper_tf.R](/files/wiki/methods/gene-set-scoring/code/dorothea_viper_tf.R) · [methods/gene-set-scoring/code/gsva_bulk_scoring.R](/files/wiki/methods/gene-set-scoring/code/gsva_bulk_scoring.R) · [methods/gene-set-scoring/code/irgsea_multi_method_rra.R](/files/wiki/methods/gene-set-scoring/code/irgsea_multi_method_rra.R) · [methods/gene-set-scoring/code/progeny_pathway_activity.R](/files/wiki/methods/gene-set-scoring/code/progeny_pathway_activity.R) · [methods/gene-set-scoring/code/scfea_gnn_flux.py](/files/wiki/methods/gene-set-scoring/code/scfea_gnn_flux.py) · [methods/gene-set-scoring/code/scmetabolism_vision.R](/files/wiki/methods/gene-set-scoring/code/scmetabolism_vision.R) · [methods/gene-set-scoring/code/scoring_native.R](/files/wiki/methods/gene-set-scoring/code/scoring_native.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：按高/低活性得分分组深挖差异与轨迹**（触发条件：识别出高活性细胞亚群（如 High-Lactylation 亚群）后，比较高低分组差异或拟时序动态时；中间表：deg-result-table；分析模版：methods/differential-expression、methods/trajectory-inference；可视化模版：templates/pathway-stat-violin、templates/scp-expr-ridge、templates/scp-feature-heatmap、templates/scrna-feature-umap-grid、templates/pathway-zscore-heatmap、templates/metabolism-lollipop-dotplot）
  - **方向 2：高/低活性亚群间 CellChat 细胞通讯比较**（触发条件：探究主题打分高活性亚群与微环境其他细胞的配受体信号差异时；中间表：cellchat-lr-table；分析模版：methods/cell-cell-communication、recipes/figureya-310cpdbchordgramv2；可视化模版：templates/cellchat-circos-multi、templates/scp-flow-chord、templates/scp-flow-sankey）
  - **方向 3：主题基因集投射 Bulk 队列分型与预后建模**（触发条件：将主题基因集用于 Bulk 队列分子分型、生存分层与机器学习建模时；中间表：model-prediction-shap；分析模版：methods/survival-prognosis-analysis、recipes/figureya-69cancersubtype、recipes/figureya-293plus-binaryclassificationml、methods/shap-explanation；可视化模版：templates/km-survival-curve、templates/subgroup-hazard-forest、templates/shap-beeswarm）

- 方法配图关系（语义审查）：
  - [[templates/pathway-stat-violin|分组小提琴图（含统计标注）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：通路签名分数按细胞类型/组展示分布，可复用小提琴模板；模板不重算分数或检验。；前提：同一 pathway 定义和单位；celltype/group 标签一致。；p/mean/SD 由分析阶段预计算并说明来源；细胞水平 p 仅作描述，不能当样本级推断。；适配：导出 render-grouped-values.csv 和可选的 render-group-summaries.csv；细胞级 p 只作描述。
    - 关系证据：methods/gene-set-scoring.md#输出；methods/scrna-pathway-signature-ensemble.md#知识关联检查；methods/scrna-pathway-signature-ensemble.md#输出；layouts/2026-10-22-glaucoma-scrna__fig06-pathway-violin.md#适用；templates/pathway-stat-violin/spec.json；templates/pathway-stat-violin/verify/verify.json；运行证据：无
  - [[templates/scrna-feature-umap-grid|标志基因表达 UMAP 网格（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-19 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：多条基因集打分结果可按特征展开为单细胞 UMAP 网格（default 主推连续分布画风）；模板不重算打分。；前提：同一细胞集与同源 UMAP 坐标；各特征得分尺度与截取上限说明。；适配：导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature, value）。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/scrna-feature-umap-grid/spec.json；运行证据：无
  - [[templates/pathway-zscore-heatmap|功能基因与通路Zscore热图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-19 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：PROGENy 等通路活性或功能模块基因集跨亚群 Z-score 均值可切换为 variant 分块矩阵热图；模板不重算打分。；前提：Z-score 按亚群聚合后跨群标准化；不同打分算法的分数不可直接混在同一标尺。；适配：导出 pathway_zscore_heatmap.csv（cluster, feature, block, zscore, 可选 is_deg）。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/pathway-zscore-heatmap/spec.json；运行证据：无
  - [[templates/metabolism-lollipop-dotplot|多亚群代谢通路棒棒糖图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-19 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：各亚群 Top 代谢通路富集/打分强度与倍数变化可切换为 variant 棒棒糖点图；模板不重算打分。；前提：统一背景与归一化口径；相同通路跨亚群横向比较须保持同一评分标准。；适配：导出 metabolism_lollipop.csv（cluster, pathway, neg_log10_pval, fold_enrichment）。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/metabolism-lollipop-dotplot/spec.json；运行证据：无
  - [[templates/stage-track-block-heatmap|分期色带分块通路热图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-21 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：跨临床分期/微区样本的 ssGSEA 通路活性或特征基因 Z-score 可切换为 variant 顶部分期色带+分块热图（Cancer Discovery 画风）；模板不重算打分。；前提：得分矩阵列名与 sample_meta.sample_id 按键严格对齐；同块特征采用一致的标准化与截断尺度。；适配：导出 stage_heatmap_scores.csv 与 stage_sample_meta.csv（sample_id, site）。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/stage-track-block-heatmap/spec.json；templates/stage-track-block-heatmap/verify/verify.json；运行证据：无
  - [[templates/faceted-overlap-density|多基因分面双组半透明重叠核密度图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：特征基因或基因集签名在两组样本（如 MIS vs EM/IM）间的分布差异可绘制为分面半透明重叠高斯核密度图与顶部红色显著性星号横线。；前提：每组样本量 >= 3 且方差非零以支持高斯 KDE 拟合。；适配：导出 gene_group_density_long.csv（gene, sample_id, group, log2_expr）。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/faceted-overlap-density/spec.json；运行证据：无
  - [[templates/pheatmap-grouped-bordered|pheatmap 紧凑黑框分组注释热图（代谢/通路活性）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：pheatmap 紧凑黑框 4 组热图（顶部注释条+左侧竖色条+完整通路名），可切换为 variant 代谢/通路热图。；前提：提供分组特征均值矩阵。；适配：导出 pheatmap_grouped_scores.csv。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/pheatmap-grouped-bordered/spec.json；运行证据：templates/pheatmap-grouped-bordered/verify/figure.png
  - [[templates/circos-tf-pathway-ring|半圆双环转录因子-靶基因-通路关联图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-23 核对契约并通过 Paper #4 真实 PB CNBP+ TF 靶基因表 verify-template 验证。
    - 依据：DoRothEA/VIPER 或 SCENIC 推断的转录因子-靶基因-通路调控关系可绘制为默认（default）半圆双环关联图；模板不执行调控子推断。；前提：已筛选核心转录因子及其高置信靶基因与调控方向（mor）。；适配：导出 tf_target_ring.csv（tf, target, mor, pathway）。
    - 关系证据：methods/gene-set-scoring.md#输出；templates/circos-tf-pathway-ring/spec.json；运行证据：templates/circos-tf-pathway-ring/verify/figure.png
<!-- facts:end -->

## 用途

用一组先验基因给每个细胞计算相对签名分数，描述细胞在某个通路/状态上的相对高低。常用于在 UMAP 或分组分布中查看候选签名，不用于证明通路被激活或组间有统计差异。

## 原理与选择

Seurat `AddModuleScore` 用同表达量分箱的对照基因校正背景；AUCell/UCell/ssGSEA/singscore 是其他打分策略。不同方法的尺度不可直接比较，同一方法跨数据集也受测序深度和基因集覆盖影响。SCP `CellScoring` 支持 Seurat、AUCell、UCell 分支；本页只验证 Seurat 分支，AUCell/UCell 因缺包未运行。原始课题脚本把五种分数直接相加，是本课题的特定组合，不是通用标准实现，本页不复制该求和逻辑。



## 来源与实现选择

| 策略 / 实现 | 原始来源 | 输入与目标 | 本库状态 |
|---|---|---|---|
| SCP `CellScoring` 的 Seurat/AddModuleScore 分支 | [[methods/scp-de-enrichment-dynamic]]；`SCP-local/R/SCP-analysis.R` | Seurat + 命名基因集；每细胞分数 | 已封装并 verified（显式 `name="X"`） |
| AUCell / UCell 分支 | 同上 | 排序或签名分数 | 未运行；依赖缺失 |
| 青光眼 `score_pathway_signatures.R` 的五种分数相加 | [[methods/scrna-pathway-signature-ensemble]]；`source/score_pathway_signatures.R` | AddModuleScore/AUCell/ssGSEA/UCell/singscore 求和 | 课题特定组合，不是通用标准；原脚本未函数化、未验证 |
## 适用

- 有明确的基因集定义、基因标识与表达矩阵；同一数据集内做相对比较。
- 用于探索性可视化、聚类注释辅助或生成假设。
- 需要比较多个签名时，使用同一打分方法和同一背景。

## 不适用

- 把分数当绝对通路活性、因果机制或临床生物标志物。
- 跨数据集/平台直接比较分数绝对值；或把不同打分方法的分数相加/平均而不说明。
- 基因集与细胞类型 marker 完全重叠时，把分数差异当作独立通路证据。

## 输入

Seurat 对象、命名基因集列表（list）、`assay`/`slot`；基因集内基因需与对象基因标识一致。输出每行一个细胞×基因集；细胞身份、基因集版本和打分方法必须保留。

## 怎么做

1. 明确基因集来源、版本和基因标识；检查基因在对象中的覆盖率。
2. 选择一种打分方法，固定 assay/slot 和参数；本页 Seurat 分支调用时显式 `name="X"`，避免上游空 name 在 Seurat 5 下产生列名不匹配。
3. 运行后检查分数分布、与 marker 表达的一致性、批次/测序深度影响。
4. 组间比较优先在样本级汇总或使用适当模型；细胞级检验只作描述。
5. 不把五种分数相加的课题脚本冒充通用实现；需要组合时单独说明权重与验证。

## 代码

本目录是所选分支的最小调用闭包：复制 `code/`（以及 `runtime.json` 列出的资源）即可在课题环境运行，不再需要完整 `SCP-local`。`bundle` 参数仅为兼容旧调用而接受，函数不会读取；必要/可选依赖、复制清单和独立性证据见 `runtime.json` 与 `verification/*-portability.json`。

入口 `methods/gene-set-scoring/code/analysis.R:run_gene_set_scoring(srt, bundle = NULL, parameters)`，封装 SCP `CellScoring` 的 Seurat 分支。2026-10-23 在 `pancreas_sub` 80 细胞、两个命名基因集上实际调用，分数与保留的完整 bundle 参考一致（异目录复制、新进程、`BiocParallel::SerialParam()`）；调用参数含 `name="X"`，这是对上游空 name 列名缺陷的显式适配，不改变打分算法。

AUCell、UCell 分支未运行（本机缺包）；原始课题的五种分数求和脚本保留在来源页，不作为本页通用实现。

## 输出

返回 Seurat 对象；`result@meta.data` 增加 `X_<基因集>` 分数列，一行一个细胞。可整理为长表 `cell_id, set, score` 供小提琴/热图模板；本页不强制 CSV。

## 知识关联检查

2026-10-23 检查了分组小提琴模板。签名分数可按 celltype/group 展示分布，关系为 adaptable；模板不重算分数或检验。没有 direct：模板不读 Seurat metadata，需先导出 `render-grouped-values`。细胞级 p 值不能当样本级推断，图注需说明。


### scop 候选来源（未运行）

另有 [[methods/scop-analysis-guide|scop 0.9.2 候选来源]]：`CellScoring`、`RunGSVA`、`RunMetabolism`。各打分方法的量纲和假设不同，不能将分数相加或直接作相同尺度比较。 本机尚未执行，不继承本页 SCP/其他实现的验证；未修改本页实现或统计逻辑。

## 使用记录

2026-10-23：在隔离 R 环境用两个命名基因集实际运行 Seurat 打分并与上游比较；AUCell/UCell 未运行，未安装。

## 本机组学课题来源增量（2026-11-02）

UC/哮喘五算法分数求和、PTMD/MBDs/114 签名与 irGSEA.score 的来源；不同分数直接 rowSums 为课题特定策略，RRA 不是同一后处理。 来源清单见 [[methods/uc-ptm-source-catalog]]、[[methods/asthma-lactylation-source-catalog]]；具体实现与原始路径对照见 [[methods/local-omics-analysis-guide]]，图形调用见 [[methods/local-omics-visualization-guide]]。本段只补知识与来源，不更改现有实现、运行/独立性收据、状态或作者确认。

<!-- user:start -->
<!-- user:end -->
