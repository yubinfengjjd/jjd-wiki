---
type: method
id: cell-type-annotation
title: 细胞类型注释
status: ready
tags:
- 单细胞分析
inputs: []
outputs:
- scrna-annotated-cells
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
- 注释与参考映射
summary: 综合参考标签映射（SingleR）、CyCIF 多重蛋白表型聚类（scimap GMM）与泛癌预训练监督学习恶性/正常上皮判别（scMalignantFinder），为单细胞分配细胞类型与恶性状态（3
  套已验证 R/Python 实现）。
data_contract:
  input: query Seurat；参考标签分支需 reference Seurat + ref_group，marker 分支需预先定义的 marker→类型映射；同物种/同基因标识。
  output: 每细胞 predicted label 与分数（SingleR 公开 pancreas 用例已验证输出），或手工 marker 注释标签表。
implementations:
- id: scimap-gmm-phenotyping
  title: CyCIF 2-component GMM 门控重标度与层级规则表型注释
  impl_tier: variant
  language: Python
  modality: Spatial Proteomics (CyCIF)
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/scimap_gmm_phenotyping.py:run_scimap_gmm_phenotyping
  dependencies:
  - numpy
  - pandas
  - scikit-learn
  verification: verification/scimap-gmm-phenotyping.json
- id: scmalignantfinder-malignant
  title: 原生 scMalignantFinder 机器学习恶性上皮细胞识别
  impl_tier: default
  language: Python
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/scmalignantfinder_malignant.py:run_scmalignantfinder
  dependencies:
  - anndata
  - scMalignantFinder
  - scanpy
  - scikit-learn
  verification: verification/scmalignantfinder-malignant.json
keywords:
- SingleR
- marker
- cell type
- annotation
- 参考注释
- 手工注释
- SCP
- GSE251716
- scMalignantFinder
- scanpy
- scikit-learn
- 恶性细胞判别
- 正常上皮
- 肿瘤细胞识别
- 细胞注释
- scimap
figure_relations:
- figure: templates/scrna-celltype-umap
  compatibility: adaptable
  reason: 预测细胞类型可作为 UMAP 着色变量；模板不执行注释。
  prerequisites:
  - 预测标签与 UMAP 坐标来自同一查询对象；cell_id 一致。
  - 标签不是 cluster 编号；group_levels 按注释顺序给出。
  adaptation: 导出 render-umap-groups.csv（group=predicted celltype）。
  evidence:
  - methods/cell-type-annotation.md#输出
  - templates/scrna-celltype-umap/spec.json
  - templates/scrna-celltype-umap/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
- figure: templates/scrna-feature-umap-grid
  compatibility: adaptable
  reason: 用 marker 表达检查预测标签是否落在对应群，可复用特征 UMAP 网格；模板不做注释或检验。
  prerequisites:
  - marker 表达长表与 UMAP 坐标同源；cell_id 一致。
  - 每个 feature 至少有一个正表达细胞；目标类型在 group 中存在。
  adaptation: 导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature,
    value）。
  evidence:
  - methods/cell-type-annotation.md#输出
  - templates/scrna-feature-umap-grid/spec.json
  - templates/scrna-feature-umap-grid/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
- figure: templates/cell-prop-flow-bar
  compatibility: adaptable
  reason: 按样本/条件统计预测类型比例，检查注释组成；模板不做统计检验。
  prerequisites:
  - 每个 group 的比例归一化到 1；group 为样本/条件，celltype 为预测标签。
  - 比例是描述性；组间差异不能由该图直接推断。
  adaptation: 导出 render-cell-proportions.csv（group, celltype, proportion）。
  evidence:
  - methods/cell-type-annotation.md#输出
  - templates/cell-prop-flow-bar/spec.json
  - templates/cell-prop-flow-bar/verify/verify.json
  verification:
    state: not_run
    scope: 2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    evidence: []
- figure: templates/split-condition-umap
  compatibility: adaptable
  reason: 注释后的精细细胞亚群可按组织/实验条件（如 Normal vs Tumor）并排分面展示（灰色全集背景 + 当前条件高亮彩点）；模板不执行注释。
  prerequisites:
  - umap_1/umap_2、subcluster 与 condition 来自同一整合注释对象；cell_id 唯一。
  adaptation: 导出 split_condition_umap_cells.csv（cell_id, umap_1, umap_2, subcluster,
    condition）。
  evidence:
  - methods/cell-type-annotation.md#输出
  - templates/split-condition-umap/spec.json
  verification:
    state: not_run
    scope: 2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
- figure: templates/feature-umap-contrast-grid
  compatibility: adaptable
  reason: 谱系标志基因表达量或功能模块评分可在单细胞 UMAP 上按高对比度置顶色阶与 Min/Max 色标渲染为多面板网格；模板不执行打分。
  prerequisites:
  - 坐标与连续特征列来自同一单细胞对象；特征列已完成对数标准化或模块打分。
  adaptation: 导出 feature_umap_scores.csv（cell_id, umap_1, umap_2 及多列连续特征/模块得分）。
  evidence:
  - methods/cell-type-annotation.md#输出
  - templates/feature-umap-contrast-grid/spec.json
  verification:
    state: not_run
    scope: 2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    evidence: []
next_steps:
- direction: 方向 1：细胞组成比例与 Ro/e 组织偏好分析
  when: 比较疾病组与对照组间各细胞亚群占比变化、样本级差异或组织富集偏好时
  analysis_templates:
  - methods/cell-proportion-composition
  - templates/cell-prop-flow-bar
  intermediate_interface: cell-proportion-stats
  viz_templates:
  - templates/roe-centered-colorbar-heatmap
  - templates/cell-prop-flow-bar
  - templates/scrna-celltype-umap
- direction: 方向 2：亚群差异表达分析与功能富集（DEG / ORA / GSEA）
  when: 筛选特定细胞亚群在疾病 vs 对照条件下的差异基因及功能通路变化时
  analysis_templates:
  - methods/differential-expression
  - methods/gene-set-enrichment
  intermediate_interface: deg-result-table
  viz_templates:
  - templates/libra-deltapct-volcano
  - templates/seurat-faceted-multibox-dotplot
  - templates/dual-scale-pathway-comp-heatmap
- direction: 方向 3：主题基因集多算法打分（AUCell / UCell / ssGSEA / PROGENy）
  when: 评估乳酸化、PTM 修饰、铁死亡、PROGENy 通路或代谢等自定义基因集在各亚群中的活性分布时
  analysis_templates:
  - methods/gene-set-scoring
  intermediate_interface: pathway-score-table
  viz_templates:
  - templates/roe-centered-colorbar-heatmap
  - templates/borderless-violin-pointrange
  - templates/dual-scale-pathway-comp-heatmap
- direction: 方向 4：关键亚群拟时序轨迹与 RNA 速率演化
  when: 提取目标谱系亚群做精细亚聚类，追踪细胞状态分化路径与动态驱动基因时
  analysis_templates:
  - methods/trajectory-inference
  - methods/rna-velocity
  - methods/dynamic-feature-analysis
  intermediate_interface: pseudotime-trajectory-table
  viz_templates:
  - templates/monocle2-ddrtree-pseudotime-ridges
  - templates/scrna-celltype-umap
  - templates/scrna-feature-umap-grid
- direction: 方向 5：细胞通讯配受体网络分析（CellChat / CellPhoneDB）
  when: 解析目标亚群与免疫/基质微环境之间的旁分泌或接触式信号通路重塑时
  analysis_templates:
  - methods/cell-cell-communication
  intermediate_interface: cellchat-lr-table
  viz_templates:
  - templates/cellchat-zero-collision-circle
  - templates/cellchat-circos-multi
- direction: 方向 6：关键亚群 Marker 投射 Bulk 临床队列与预后建模
  when: 将单细胞核心靶基因带入 TCGA/GEO Bulk 队列验证免疫排斥、检查点或构建诊断/预后模型与 SHAP 解释时
  analysis_templates:
  - methods/immune-infiltration-tme
  - methods/survival-prognosis-analysis
  - methods/binary-ml-benchmark
  - methods/regression-resampling-evaluation
  - methods/shap-explanation
  intermediate_interface: candidate-biomarker-list
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
  - templates/outlier-free-classic-grouped-boxplot
  - templates/shap-beeswarm
- direction: 方向 7：单细胞 × Visium 空间转录组基质微环境联合解析（Branch 7 子树）
  when: 同时具备已注释单细胞图谱与 Visium 空间切片，需要开展空间反卷积/签名映射、H&E 分区对齐与空间配受体共定位时
  analysis_templates:
  - methods/spatial-transcriptomics-microenvironment
  intermediate_interface: scrna-annotated-cells
  viz_templates:
  - templates/spatial-black-canvas-hotspot
data_domains:
- single-cell
render_bridges:
- interface: render-dotplot-long
  from_output: scrna-annotated-cells
  extractor_note: 按注释后的 cell_type 分组计算经典 marker 基因平均表达（avg_expression）与阳性细胞比例（pct_expressed），整理为
    group、feature、avg_expression、pct_expressed、target_group 长表。
  unit: 细胞类型 × Marker 基因
- interface: render-umap-feature-long
  from_output: scrna-annotated-cells
  extractor_note: 从已注释对象抽取每个细胞的 UMAP 坐标（umap_1, umap_2）、所属细胞类型 group 与目标 marker 基因表达值，输出
    cell_id、umap_1、umap_2、group、feature、value 长表。
  unit: 细胞 × Marker 基因
- interface: render-umap-groups
  from_output: scrna-annotated-cells
  extractor_note: 导出每个细胞的 UMAP 坐标与预测/手工注释细胞类型标签（cell_id, umap_1, umap_2, group），显式固定
    group_levels 顺序。
  unit: 单细胞
---
# 细胞类型注释

<!-- facts:start -->
- 来源：https://github.com/zhanghao-njmu/scp（b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0）
- 许可证：GPL-3
- 引用：SCP: https://github.com/zhanghao-njmu/scp (commit b9b0eb7a7bf2c2c4b2262e73e09d7ebd515c7da0)
- 标签：单细胞分析
- 分析用途：注释与参考映射
- 输入接口：未声明
- 输出接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：[[methods/celcomen-spatial-counterfactual|空间微环境因果图神经网络反事实扰动（Celcomen）]]（draft） · [[methods/cell-cell-communication|细胞通讯与配受体网络分析]]（ready） · [[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]（ready） · [[methods/cellflow-ot-perturbation|最优传输流匹配单细胞扰动分布生成（CellFlow）]]（draft） · [[methods/celloracle-tf-knockout|转录因子虚拟敲除信号传播流场（CellOracle）]]（ready） · [[methods/dbdiffusion-cfg-perturbation|无分类器引导潜空间扩散与预测赋能去偏扰动预测（dbDiffusion）]]（draft） · [[methods/differential-expression|差异表达分析]]（ready） · [[methods/gears-perturbation-prediction|单基因与组合扰动转录组图神经网络预测（GEARS）]]（ready） · [[methods/gene-set-scoring|基因集与通路签名打分]]（ready） · [[methods/genki-vgae-knockout|野生型变分图自编码器虚拟敲除（GenKI）]]（ready） · [[methods/perturbnet-cinn-perturbation|条件可逆神经网络化学扰动分布生成（PerturbNet）]]（draft） · [[methods/prnet-chemical-perturbation|分子指纹与细胞上下文化学扰动响应预测（PRnet）]]（draft） · [[methods/regvelo-grn-knockout|剪接动力学与调控网络联合虚拟敲除（RegVelo）]]（ready） · [[methods/rna-velocity|RNA 速度与细胞速率向量场分析]]（ready） · [[methods/scgen-perturbation-extrapolation|变分自编码器潜空间向量算术跨细胞类型扰动预测（scGen）]]（draft） · [[methods/sctenifoldknk-virtual-knockout|野生型单细胞调控网络虚拟敲除（scTenifoldKnk）]]（ready） · [[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]（ready） · [[methods/squidiff-diffusion-trajectory|条件扩散潜空间单细胞轨迹插值与流场偏移（Squidiff）]]（draft） · [[methods/state-transition-perturbation|细胞集 Transformer 扰动状态转移预测（Arc Institute STATE）]]（draft） · [[methods/trajectory-inference|拟时序与轨迹推断]]（ready）
- 代码模板：[methods/cell-type-annotation/code/scimap_gmm_phenotyping.py](/files/wiki/methods/cell-type-annotation/code/scimap_gmm_phenotyping.py) · [methods/cell-type-annotation/code/scmalignantfinder_malignant.py](/files/wiki/methods/cell-type-annotation/code/scmalignantfinder_malignant.py)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：细胞组成比例与 Ro/e 组织偏好分析**（触发条件：比较疾病组与对照组间各细胞亚群占比变化、样本级差异或组织富集偏好时；中间表：cell-proportion-stats；分析模版：methods/cell-proportion-composition、templates/cell-prop-flow-bar；可视化模版：templates/roe-centered-colorbar-heatmap、templates/cell-prop-flow-bar、templates/scrna-celltype-umap）
  - **方向 2：亚群差异表达分析与功能富集（DEG / ORA / GSEA）**（触发条件：筛选特定细胞亚群在疾病 vs 对照条件下的差异基因及功能通路变化时；中间表：deg-result-table；分析模版：methods/differential-expression、methods/gene-set-enrichment；可视化模版：templates/libra-deltapct-volcano、templates/seurat-faceted-multibox-dotplot、templates/dual-scale-pathway-comp-heatmap）
  - **方向 3：主题基因集多算法打分（AUCell / UCell / ssGSEA / PROGENy）**（触发条件：评估乳酸化、PTM 修饰、铁死亡、PROGENy 通路或代谢等自定义基因集在各亚群中的活性分布时；中间表：pathway-score-table；分析模版：methods/gene-set-scoring；可视化模版：templates/roe-centered-colorbar-heatmap、templates/borderless-violin-pointrange、templates/dual-scale-pathway-comp-heatmap）
  - **方向 4：关键亚群拟时序轨迹与 RNA 速率演化**（触发条件：提取目标谱系亚群做精细亚聚类，追踪细胞状态分化路径与动态驱动基因时；中间表：pseudotime-trajectory-table；分析模版：methods/trajectory-inference、methods/rna-velocity、methods/dynamic-feature-analysis；可视化模版：templates/monocle2-ddrtree-pseudotime-ridges、templates/scrna-celltype-umap、templates/scrna-feature-umap-grid）
  - **方向 5：细胞通讯配受体网络分析（CellChat / CellPhoneDB）**（触发条件：解析目标亚群与免疫/基质微环境之间的旁分泌或接触式信号通路重塑时；中间表：cellchat-lr-table；分析模版：methods/cell-cell-communication；可视化模版：templates/cellchat-zero-collision-circle、templates/cellchat-circos-multi）
  - **方向 6：关键亚群 Marker 投射 Bulk 临床队列与预后建模**（触发条件：将单细胞核心靶基因带入 TCGA/GEO Bulk 队列验证免疫排斥、检查点或构建诊断/预后模型与 SHAP 解释时；中间表：candidate-biomarker-list；分析模版：methods/immune-infiltration-tme、methods/survival-prognosis-analysis、methods/binary-ml-benchmark、methods/regression-resampling-evaluation、methods/shap-explanation；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest、templates/outlier-free-classic-grouped-boxplot、templates/shap-beeswarm）
  - **方向 7：单细胞 × Visium 空间转录组基质微环境联合解析（Branch 7 子树）**（触发条件：同时具备已注释单细胞图谱与 Visium 空间切片，需要开展空间反卷积/签名映射、H&E 分区对齐与空间配受体共定位时；中间表：scrna-annotated-cells；分析模版：methods/spatial-transcriptomics-microenvironment；可视化模版：templates/spatial-black-canvas-hotspot）

- 方法配图关系（语义审查）：
  - [[templates/scrna-celltype-umap|单细胞细胞类型 UMAP（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：预测细胞类型可作为 UMAP 着色变量；模板不执行注释。；前提：预测标签与 UMAP 坐标来自同一查询对象；cell_id 一致。；标签不是 cluster 编号；group_levels 按注释顺序给出。；适配：导出 render-umap-groups.csv（group=predicted celltype）。
    - 关系证据：methods/cell-type-annotation.md#输出；templates/scrna-celltype-umap/spec.json；templates/scrna-celltype-umap/verify/verify.json；运行证据：无
  - [[templates/scrna-feature-umap-grid|标志基因表达 UMAP 网格（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：用 marker 表达检查预测标签是否落在对应群，可复用特征 UMAP 网格；模板不做注释或检验。；前提：marker 表达长表与 UMAP 坐标同源；cell_id 一致。；每个 feature 至少有一个正表达细胞；目标类型在 group 中存在。；适配：导出 render-umap-feature-long.csv（cell_id, umap_1, umap_2, group, feature, value）。
    - 关系证据：methods/cell-type-annotation.md#输出；templates/scrna-feature-umap-grid/spec.json；templates/scrna-feature-umap-grid/verify/verify.json；运行证据：无
  - [[templates/cell-prop-flow-bar|细胞比例堆叠流带图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-10-23 只核对方法输出与模板接口；未运行真实课题分析→出图。
    - 依据：按样本/条件统计预测类型比例，检查注释组成；模板不做统计检验。；前提：每个 group 的比例归一化到 1；group 为样本/条件，celltype 为预测标签。；比例是描述性；组间差异不能由该图直接推断。；适配：导出 render-cell-proportions.csv（group, celltype, proportion）。
    - 关系证据：methods/cell-type-annotation.md#输出；templates/cell-prop-flow-bar/spec.json；templates/cell-prop-flow-bar/verify/verify.json；运行证据：无
  - [[templates/split-condition-umap|多条件分面共享图例 UMAP（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：注释后的精细细胞亚群可按组织/实验条件（如 Normal vs Tumor）并排分面展示（灰色全集背景 + 当前条件高亮彩点）；模板不执行注释。；前提：umap_1/umap_2、subcluster 与 condition 来自同一整合注释对象；cell_id 唯一。；适配：导出 split_condition_umap_cells.csv（cell_id, umap_1, umap_2, subcluster, condition）。
    - 关系证据：methods/cell-type-annotation.md#输出；templates/split-condition-umap/spec.json；运行证据：无
  - [[templates/feature-umap-contrast-grid|独立色条异量纲特征 UMAP 网格（铁律7金标版）]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-20 仅核对方法输出语义与模板 spec.json 契约；未运行真实课题分析→出图端到端联调。
    - 依据：谱系标志基因表达量或功能模块评分可在单细胞 UMAP 上按高对比度置顶色阶与 Min/Max 色标渲染为多面板网格；模板不执行打分。；前提：坐标与连续特征列来自同一单细胞对象；特征列已完成对数标准化或模块打分。；适配：导出 feature_umap_scores.csv（cell_id, umap_1, umap_2 及多列连续特征/模块得分）。
    - 关系证据：methods/cell-type-annotation.md#输出；templates/feature-umap-contrast-grid/spec.json；运行证据：无
<!-- facts:end -->

## 用途

把查询数据集的细胞分配到已知或预先定义的细胞类型。可由参考数据集的标签学习（SingleR 等），也可由作者预先定义的 marker→类型映射做手工注释；两条路线都需用 marker 表达、组成和独立方法复核，不能把标签当已验证的生物学身份。

## 原理与选择

参考标签路线用参考数据集的差异基因/标签给 query 打分（SingleR），要求 query/ref 组织、物种、平台和基因标识可比。Marker 路线用一组先验 marker 检查 cluster/细胞的表达并人工指定类型，依赖 marker 特异性和作者判断；它不需要参考数据，但不能自动发现 novel 类型。Seurat label transfer 属于 reference-mapping 家族，不应与 SingleR 或手工注释混为同一算法。

## 来源与实现选择

| 策略 / 实现 | 原始来源 | 输入与目标 | 本库状态 |
|---|---|---|---|
| 参考标签注释：SCP `RunSingleR`（cell/cluster level） | ；`SCP-local/R/SCP-cell_annotation.R` | query/reference Seurat + ref 标签；预测标签/分数 | 2026-11-04 指定公开用例与 direct SingleR 对齐；当前本机缺包，完整原版 SCP 等价未通过 |
| 青光眼 marker 手工注释 | [[methods/scrna-marker-annotation]]；`source/annotation.R` | 预处理对象、作者 marker 列表/`celltype_map`；手动标签 | 原脚本硬编码 marker/映射，未函数化、未验证；不是 SingleR 替代品 |
| 参考图谱映射（Seurat 标签转移） | [[methods/reference-mapping]] | query/reference + 参考标签；预测/分数 | 属参考映射家族；本页不重复实现，也不把它当 SingleR |

## 适用

- 参考路线：有匹配组织/物种、标签可靠的 reference，且 query/ref 共享足够基因。
- Marker 路线：有组织/状态特异的 marker 列表和可解释的 cluster；作者能说明 marker→类型的依据。
- 两条路线都用 marker、组成、独立方法或人工复核交叉检查；novel 类型允许保留“未定”。

## 不适用

- SingleR 没有合适 reference 时不适用；这不等于“无参考就不能注释”，可改用有依据的 marker 路线，但必须明确其主观性和局限。
- 参考/查询组织、物种、平台差异大，或参考标签本身不可靠；novel 类型可能被强行分配到最近标签。
- 只靠 cluster 编号或单个 marker 名字猜类型；把预测标签或手工标签当已验证的生物学身份、分类概率或因果结论。

## 输入

参考路线：query/reference Seurat、`ref_group` 标签列、assay；marker 路线：query Seurat、命名 marker 列表或 `celltype_map`、cluster/细胞标签。两条路线都需同物种、同基因标识和可追踪的细胞身份。

## 怎么做

1. 先选路线：有可靠 reference 时可用 SingleR；没有 reference 但有组织特异 marker 时可用 marker 路线；两者都不可行时不要强行命名。
2. 参考路线：核对参考来源/标签/物种/平台，检查基因交集和数据尺度，运行 SingleR，保留每细胞/每 cluster 分数和 pruned label。
3. Marker 路线：先固定 marker 列表和类型映射，检查 marker 在 cluster/细胞中的表达与特异性；按预先规则分配，记录人工判断和不确定项。
4. 用 UMAP、marker 点图、样本组成和独立方法复核；低置信度/混合群保留“未定/待定”。
5. 注释结果再进入图样；不要让注释反过来证明聚类正确，也不要把手工注释写成自动算法验证。

## 代码

本目录是所选分支的最小调用闭包：复制 `code/`（以及 `runtime.json` 列出的资源）即可在课题环境运行，不再需要完整 `SCP-local`。`bundle` 参数仅为兼容旧调用而接受，函数不会读取；必要/可选依赖、复制清单和独立性证据见 `runtime.json` 与 `verification/*-portability.json`。

- Marker 路线：青光眼 `annotation.R` 是硬编码 marker 列表和 `celltype_map` 的课题脚本，保留在 [[methods/scrna-marker-annotation]] 的 `source/`；本轮未函数化、未验证，不提供可执行入口。
- 参考图谱映射见 [[methods/reference-mapping]]；它是另一家族，不因本页 SingleR 未运行而自动可用。

## 输出

参考路线返回注释对象/列表，含 `singler_annotation`、`singler_score` 等；2026-11-04 收据只覆盖上节指定公开用例。marker 路线应输出 cell/cluster、label、依据 marker 和不确定标记，尚无本页 marker 路线验证；不得把参考标签或手工标签直接复制成“自动注释结果”。

## 知识关联检查

2026-10-23 检查了 UMAP 分组、特征 UMAP、气泡点图和细胞比例模板。预测标签或手工标签都可着色 UMAP、检查 marker、展示组成；均为 adaptable，模板不执行注释。没有 direct：模板不读 Seurat 注释结果。来源页 [[methods/scrna-marker-annotation]] 提供 marker 手工注释原始脚本， 提供 SCP SingleR/投影来源；双向链接已建立。注释与参考映射的区别见 [[methods/reference-mapping]]。


### scop 候选来源（未运行）

另有 ：`RunSingleR`、`RunCellTypist`、`RunScmap`、`RunKNNPredict`、`RunSciBet`。核对参考物种、基因 ID、标签与查询/参考独立性；相似度不是校准概率。 本机尚未执行，不继承本页 SCP/其他实现的验证；未修改本页实现或统计逻辑。

## 使用记录

2026-10-23：核对 SCP RunSingleR、青光眼 marker 注释脚本与本机依赖；SingleR 缺失、marker 脚本未函数化，均未写成已验证实现。

## 本机组学课题来源增量（2026-11-02）

marker 注释、SingleR 调用与图形来源；细胞标签、参考库与手工判断需按原对象核对。 来源清单见 [[methods/uc-ptm-source-catalog]]、[[methods/asthma-lactylation-source-catalog]]；具体实现与原始路径对照见 [[methods/local-omics-analysis-guide]]，图形调用见 [[methods/local-omics-visualization-guide]]。本段只补知识与来源，不更改现有实现、运行/独立性收据、状态或作者确认。

<!-- user:start -->
<!-- user:end -->
