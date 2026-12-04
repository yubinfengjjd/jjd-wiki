---
type: method
id: spatial-transcriptomics-microenvironment
title: 空间转录组空间域识别、微生态定位与微环境解析
status: ready
tags:
- single-cell
- transcriptomics
data_domains:
- spatial-omics
inputs:
- scrna-annotated-cells
outputs:
- cell-proportion-stats
- spatial-spot-feature-table
render_bridges: []
source:
  kind: written
license: none
cite:
- 'Palla G, et al. Squidpy: a scalable framework for spatial omics analysis. Nature
  Methods, 2022.'
- Cable DM, et al. Robust decomposition of cell type mixtures in spatial transcriptomics
  (RCTD). Nature Biotechnology, 2022.
- Galeano Niño JL, et al. Effect of the intratumoral microbiota on spatial and cellular
  heterogeneity in cancer. Nature, 2022.
favorite: false
method_kind: analysis
purposes:
- 细胞通讯与微环境
- 注释与参考映射
summary: 面向 10x Visium 空间转录组与 CyCIF 空间蛋白组，涵盖空间邻域组成（RCN/Spatial LDA）、最近邻置换共现/排斥检验、空间滞后肿瘤群落（TCC）、Visium
  多通道签名共定位，以及原生 spacexr::RCTD 空间细胞反卷积、mistyR 多视图空间依赖建模、RcppML::nmf 空间微生态因子分解与 6-NN
  六边形异型连接度 CellDegree（9 套已验证 R/Python 实现）。
data_contract:
  input: 空间转录组 Spot/Cell 表达矩阵或 CyCIF 单细胞空间蛋白表及二维物理坐标（X_um/Y_um 或 imagecol/imagerow），可选配对单细胞参考对象
    scrna-annotated-cells。
  output: cell-proportion-stats（各 Spot/空间生态位 RCN/TCC 的细胞类型比例、空间共现显著性、最近邻距离或 Visium
    签名权重）。
implementations:
- id: scimap-rcn-spatial-lda
  title: CyCIF 半径空间邻域统计与 Spatial LDA / K-means RCN 聚类
  impl_tier: default
  language: Python
  modality: Spatial Proteomics (CyCIF)
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/scimap_rcn_lda.py:run_scimap_rcn_spatial_lda
  dependencies:
  - numpy
  - pandas
  - scikit-learn
  verification: verification/scimap-rcn-spatial-lda.json
- id: spatial-proximity-interaction
  title: 空间最近邻物理距离与置换共现/排斥检验
  impl_tier: variant
  language: Python
  modality: Spatial Proteomics (CyCIF)
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/spatial_proximity_interaction.py:run_spatial_proximity_interaction
  dependencies:
  - numpy
  - pandas
  - scikit-learn
  - scipy
  verification: verification/spatial-proximity-interaction.json
- id: spatial-lag-tcc-clustering
  title: 距离加权空间滞后特征矩阵与 TCC 群落聚类
  impl_tier: variant
  language: Python
  modality: Spatial Proteomics (CyCIF)
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/spatial_lag_tcc.py:run_spatial_lag_tcc
  dependencies:
  - numpy
  - pandas
  - scikit-learn
  - scipy
  verification: verification/spatial-lag-tcc-clustering.json
- id: visium-signature-spatial
  title: Visium Spot 空间签名 L1 加权、共富集分区与多通道配受体共定位
  impl_tier: variant
  language: R
  modality: Visium ST
  source_paper: 2026-cai-stromal-tme
  entrypoint: code/visium_signature_spatial.R:run_visium_signature_spatial
  dependencies:
  - stats
  - utils
  verification: verification/visium-signature-spatial.json
- id: rctd-spatial-deconv
  title: 原生 spacexr::RCTD 空间转录组细胞类型反卷积
  impl_tier: variant
  language: R
  modality: Visium ST
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/rctd_spatial_deconv.R:run_rctd_spatial_deconv
  dependencies:
  - spacexr
  - Matrix
  verification: verification/rctd-spatial-deconv.json
- id: misty-multiview-spatial
  title: 原生 mistyR 多视角空间细胞依赖建模
  impl_tier: variant
  language: R
  modality: Visium ST
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/misty_multiview_spatial.R:run_misty_multiview
  dependencies:
  - mistyR
  - stats
  verification: verification/misty-multiview-spatial.json
- id: nmf-spatial-niche
  title: 原生 RcppML NMF 空间生态位非负矩阵分解
  impl_tier: variant
  language: R
  modality: Visium ST
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/nmf_spatial_niche.R:run_nmf_spatial_niche
  dependencies:
  - RcppML
  verification: verification/nmf-spatial-niche.json
- id: celldegree-hex-connectivity
  title: Visium 六近邻异质细胞空间邻接度（CellDegree）计算
  impl_tier: variant
  language: Python
  modality: Visium ST
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/celldegree_hex_connectivity.py:run_celldegree_hex
  dependencies:
  - numpy
  - pandas
  - scipy
  verification: verification/celldegree-hex-connectivity.json
- id: spottedpy-gi-hotspot
  title: SpottedPy Getis-Ord Gi* 空间热点/冷点识别与三元质心距离计算
  impl_tier: variant
  language: Python
  modality: spatial-transcriptomics
  source_paper: pmc13169754
  entrypoint: code/spottedpy_gi_hotspot.py:run_spottedpy_gi_hotspot
  dependencies:
  - numpy
  - pandas
  - scipy
  verification: verification/spottedpy-gi-hotspot.json
- id: spottedpy-native-hotspot
  title: 原生 SpottedPy 空间热点识别与热点间距离计算
  impl_tier: variant
  language: Python
  modality: spatial-transcriptomics
  source_paper: pmc13169754
  entrypoint: code/spottedpy_native_hotspot.py:run_spottedpy_native_hotspot
  dependencies:
  - anndata
  - numpy
  - pandas
  - scipy
  - spottedpy
  - squidpy
  verification: verification/spottedpy-native-hotspot.json
- id: spagene-spatial-lr
  title: 原生 SpaGene Visium 空间配受体共富集检验与 Spot 互作活性评分
  impl_tier: variant
  language: R
  modality: Visium ST
  source_paper: pmc13788201
  entrypoint: code/spagene_spatial_lr.R:run_spagene_spatial_lr
  dependencies:
  - SpaGene
  - Matrix
  - stats
  verification: verification/spagene-spatial-lr.json
- id: spatial-patient-coloc-niche
  title: 患者级空间共定位与双高生态位
  impl_tier: variant
  language: R
  modality: Visium
  source_paper: 2026-cai-brca-stromal
  entrypoint: code/spatial_patient_coloc_niche.R:run_spatial_patient_coloc_niche
  dependencies:
  - data.table
  - stats
  verification: verification/spatial-patient-coloc-niche.json
- id: cell2location-nb-spatial-deconv
  title: 原生 Cell2location 两阶段负二项式贝叶斯空间转录组解卷积（q05 保守丰度）
  impl_tier: variant
  language: Python
  modality: Visium ST
  source_paper: 2026-wang-arthritis-cnbp
  entrypoint: code/cell2location_nb_spatial_deconv.py:run_cell2location_nb_spatial_deconv
  dependencies:
  - cell2location
  - scvi
  - torch
  - anndata
  - numpy
  - pandas
  - scipy
  verification: verification/cell2location-nb-spatial-deconv.json
- id: spatial-3group-toroidal-perm
  title: 空间双层父集合三组生态位划分与标准三组/掩膜二维环面平移置换检验
  impl_tier: variant
  language: Python
  modality: Visium ST
  source_paper: 2026-wang-arthritis-cnbp
  entrypoint: code/spatial_3group_toroidal_perm.py:run_spatial_3group_toroidal_perm
  dependencies:
  - numpy
  - pandas
  verification: verification/spatial-3group-toroidal-perm.json
keywords:
- spatial transcriptomics
- Visium
- RCTD
- cell2location
- Squidpy
- spatial domain
- intratumoral microbiota
- 空间转录组
- 空间微环境
- spacexr
- mistyR
- RcppML
- MISTy
- NMF
- CellDegree
- 空间反卷积
- 空间微生态
- 空间依赖
- 空间邻域
- 微生态
figure_relations: []
next_steps:
- direction: 方向 1：空间邻域细胞通讯与信号互作轴解析
  when: 在识别空间生态位与主要细胞/微环境共定位区域后，推断邻近细胞群体的配受体互作时
  analysis_templates:
  - methods/cell-cell-communication
  intermediate_interface: cellchat-lr-table
  viz_templates:
  - templates/cellchat-circos-multi
  - templates/spatial-black-canvas-hotspot
- direction: 方向 2：对比不同空间域或组织区域的细胞亚群组成偏好
  when: 量化肿瘤核心区、浸润前沿与正常边界区的细胞比例差异时
  analysis_templates:
  - methods/cell-proportion-composition
  intermediate_interface: cell-proportion-stats
  viz_templates:
  - templates/cell-prop-flow-bar
- direction: 方向 3：空间域标记基因与通路空间活性打分
  when: 检验局部微环境特异基因集或免疫/代谢通路在切片上的空间梯度变化时
  analysis_templates:
  - methods/gene-set-scoring
  intermediate_interface: pathway-score-table
  viz_templates: []
---
# 空间转录组空间域识别、微生态定位与微环境解析

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Palla G, et al. Squidpy: a scalable framework for spatial omics analysis. Nature Methods, 2022.；Cable DM, et al. Robust decomposition of cell type mixtures in spatial transcriptomics (RCTD). Nature Biotechnology, 2022.；Galeano Niño JL, et al. Effect of the intratumoral microbiota on spatial and cellular heterogeneity in cancer. Nature, 2022.
- 标签：single-cell、transcriptomics
- 分析用途：细胞通讯与微环境、注释与参考映射
- 输入接口：[[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- 输出接口：[[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]] · [[interfaces/spatial-spot-feature-table|多切片空转Spot坐标与特征长表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/circlize-quarterarc-multitrack-roe|共尺多轨90度circlize富集环图]]（ready） · [[templates/visium-he-aspectfit-spatial-panel|H&E 病理等比留白与空转共高点/解卷积联展面板]]（ready） · [[templates/visium-multichannel-coexpr-slimbar-grid|多切片多通道空转共表达等框网格与纤细纵色条图]]（ready） · [[templates/visium-multislice-uniform-square-grid|白底多切片等大正方框空转特征与解卷积网格图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/spatial-transcriptomics-microenvironment/code/cell2location_nb_spatial_deconv.py](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/cell2location_nb_spatial_deconv.py) · [methods/spatial-transcriptomics-microenvironment/code/celldegree_hex_connectivity.py](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/celldegree_hex_connectivity.py) · [methods/spatial-transcriptomics-microenvironment/code/misty_multiview_spatial.R](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/misty_multiview_spatial.R) · [methods/spatial-transcriptomics-microenvironment/code/nmf_spatial_niche.R](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/nmf_spatial_niche.R) · [methods/spatial-transcriptomics-microenvironment/code/rctd_spatial_deconv.R](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/rctd_spatial_deconv.R) · [methods/spatial-transcriptomics-microenvironment/code/scimap_rcn_lda.py](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/scimap_rcn_lda.py) · [methods/spatial-transcriptomics-microenvironment/code/spagene_spatial_lr.R](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/spagene_spatial_lr.R) · [methods/spatial-transcriptomics-microenvironment/code/spatial_3group_toroidal_perm.py](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/spatial_3group_toroidal_perm.py) · [methods/spatial-transcriptomics-microenvironment/code/spatial_lag_tcc.py](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/spatial_lag_tcc.py) · [methods/spatial-transcriptomics-microenvironment/code/spatial_patient_coloc_niche.R](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/spatial_patient_coloc_niche.R) · [methods/spatial-transcriptomics-microenvironment/code/spatial_proximity_interaction.py](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/spatial_proximity_interaction.py) · [methods/spatial-transcriptomics-microenvironment/code/spottedpy_gi_hotspot.py](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/spottedpy_gi_hotspot.py) · [methods/spatial-transcriptomics-microenvironment/code/spottedpy_native_hotspot.py](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/spottedpy_native_hotspot.py) · [methods/spatial-transcriptomics-microenvironment/code/visium_signature_spatial.R](/files/wiki/methods/spatial-transcriptomics-microenvironment/code/visium_signature_spatial.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：空间邻域细胞通讯与信号互作轴解析**（触发条件：在识别空间生态位与主要细胞/微环境共定位区域后，推断邻近细胞群体的配受体互作时；中间表：cellchat-lr-table；分析模版：methods/cell-cell-communication；可视化模版：templates/cellchat-circos-multi、templates/spatial-black-canvas-hotspot）
  - **方向 2：对比不同空间域或组织区域的细胞亚群组成偏好**（触发条件：量化肿瘤核心区、浸润前沿与正常边界区的细胞比例差异时；中间表：cell-proportion-stats；分析模版：methods/cell-proportion-composition；可视化模版：templates/cell-prop-flow-bar）
  - **方向 3：空间域标记基因与通路空间活性打分**（触发条件：检验局部微环境特异基因集或免疫/代谢通路在切片上的空间梯度变化时；中间表：pathway-score-table；分析模版：methods/gene-set-scoring；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

在保留组织切片原始空间二维坐标的前提下，解析细胞亚群、病理生态位与肿瘤内微生物信号的空间分布格局，衔接配对单细胞参考图谱进行 Spot 细胞成分去卷积与空间邻域相关性分析。

## 适用

- 具备空间捕获点坐标、组织染色切片与表达计数矩阵的空间转录组数据（如 10x Visium）。
- 需结合配对单细胞转录组先验完成 spot-level 细胞比例解卷积，或在切片坐标上刻画外源微生物读段/微环境局部富集。

## 不适用

- **忽略测序污染对照分析肿瘤低丰度微生物信号**：必须设置空白/非组织区域质控以排除环境背景污染。
- **直接将 Spot 原始捕获信号当作单细胞分辨率细胞计数**。
- **跨切片直接拼接坐标而未对切片批次与比例尺校正**。

## 输入

空间 Spot 表达矩阵、二维坐标表及可选配对参考单细胞对象 [[interfaces/scrna-annotated-cells|已注释单细胞数据对象]]。

## 怎么做

1. **切片质控与组织前景对齐**：过滤组织外部 Spot 及极低捕获量区域，并与 H&E 组织病理分区对齐。
2. **去卷积或空间信号映射**：若为低分辨率 Spot 数据，引入高质量 scRNA-seq 参考执行 RCTD/cell2location 细胞组成估计；若检测外源特征（如细菌 UMI），需先统计空白背景 Spot 本底分布。
3. **空间统计与邻域比较**：基于空间邻接图计算自相关（Moran's I）与不同空间区域（肿瘤区/基质区/微生物富集区）的细胞比例及功能特征差异。


SpottedPy 在本页拆成两个不可互换的实现：`spottedpy-gi-hotspot` 是无原生 `spottedpy` 包环境下的简化独立 Getis-Ord Gi* 参考实现，输出 `spot_gi_stats`、`hotspot_distances` 与 `ternary_coords`；`spottedpy-native-hotspot` 直接调用原生 `spottedpy.create_hotspots` 与 `spottedpy.calculateDistances`，使用 `<score>_hot` 热点列和患者/切片 batch 结构。两者统计定义、热点编号和空热点行为不同，禁止把简化 Gi* 结果称为原生 SpottedPy。原生分支严禁 `empty_hotspot_default_to_max_distance=TRUE`：切片缺少比较热点时必须保留空结果或显式失败，不能用全切片最大距离伪造距离证据。

## 代码

本目录已封装 4 套独立可运行的跨模态空间微环境分析实现（均通过 `verify-method` 实跑真实论文切片并附 SHA256 收据，依赖声明见 `runtime.json`）：

- `scimap-rcn-spatial-lda`（`default`, Python, CyCIF）：`code/scimap_rcn_lda.py:run_scimap_rcn_spatial_lda`，实现 20 μm BallTree 邻域计数、Spatial LDA 主题建模与 K-means RCN 聚类。
- `spatial-proximity-interaction`（`variant`, Python, CyCIF）：`code/spatial_proximity_interaction.py:run_spatial_proximity_interaction`，实现表型对最近邻物理距离与度保持置换共现/排斥检验。
- `spatial-lag-tcc-clustering`（`variant`, Python, CyCIF）：`code/spatial_lag_tcc.py:run_spatial_lag_tcc`，实现反距离加权空间滞后特征矩阵与 TCC 聚类。
- `visium-signature-spatial`（`variant`, R, Visium ST）：`code/visium_signature_spatial.R:run_visium_signature_spatial`，实现 Visium Spot 5% 分位平移非负 L1 签名加权、共富集分区与多通道几何均值共定位。

另可参考历史归档模板 （空间转录组微生物分布与组织共定位分析）。

## 输出

输出各空间区域或 Spot 的 [[interfaces/cell-proportion-stats|细胞/微生态组成统计表]]，支持下游空间通讯、比例流向与通路空间打分。

## 参数

- `spot_min_counts` / `in_tissue_only`：切片组织掩膜与低质量捕获点过滤。
- `spatial_radius` / `n_neighbors`：空间邻接图构建的邻域半径或邻居数量。

## 上一步 / 下一步

- 上一步通常衔接 [[methods/reference-mapping]] 或 [[methods/cell-type-annotation]]；下游推荐跳转到 [[methods/cell-cell-communication]]、[[methods/cell-proportion-composition]] 或 [[methods/gene-set-scoring]]。

## 知识关联检查

已核对本方法接入 [[interfaces/scrna-annotated-cells]] 与输出 [[interfaces/cell-proportion-stats]] 的语义定义，并绑定三大可切换空间可视化模板：（default 特征网格）、（variant 多通道共定位）与 （variant H&E 配准反卷积对照），均为 adaptable。

## 使用记录

<!-- user:start -->
<!-- user:end -->


## 乳腺癌基质复刻方法与复用边界

第一层 RCTD 保留稀疏计数，用 `barcode` 与原切片坐标对齐后按亚群转 `feature/value` 长表，并显式保留 `slice_id`。第二层用确证患者的聚合丰度估计 Spearman 相关，逐切片输出双高生态位及四基因 z-score；未映射切片仅描述。

## 泛关节炎 CNBP 复刻方法与复用边界（`cell2location-nb-spatial-deconv` & `spatial-3group-toroidal-perm`）

- `code/cell2location_nb_spatial_deconv.py:run_cell2location_nb_spatial_deconv` 封装原生两阶段 `cell2location.models.RegressionModel` + `Cell2location` 负二项式贝叶斯解卷积，启动前强制校验参考与空转矩阵均为非负原始整数 UMI counts（严禁误传 log 归一化矩阵），输出保守后验分位 `q05_cell_abundance_w_sf` 与完整 `params_used` 收据（含版本、线程与耗时）；生产默认 `ref_max_epochs=250`、`spatial_max_epochs=3000`、`num_samples=1000`。
- `code/spatial_3group_toroidal_perm.py:run_spatial_3group_toroidal_perm` 实现严格双层父集合三组生态位划分（先按切片均值划 `Parent_A/Parent_B`，再在父集合内划 `Target_A/Target_B`，将 `Group1` / `Group2` / `other` 互斥覆盖全切片），同步执行保留 `other` 在全池内的上尾标准三组置换检验与保留空间自相关的掩膜二维 `(R×C)` 环面平移置换检验（实报精确分母 `n_valid_torus_shifts`），并强制声明推断层级为 `within_slice_spatial_sensitivity`（不可夸大为独立患者级统计）。
