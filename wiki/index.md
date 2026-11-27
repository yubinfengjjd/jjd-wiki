<!-- 由 wiki.py 生成，不要手改 -->

# 目录

检索请用 `catalog.jsonl` 或 `wiki.py find`；本页列出活跃知识主干，历史只读配方已拆离至 `index-archive.md`。

## 场景

- [[scenarios/bulk-ml-biomarker-playbook|Bulk 转录组与机器学习临床标志物决策树（Playbook）]] — Bulk 转录组与临床队列标志物全流程决策树：从多队列批次校正、DEG/WGCNA 交集筛选、101 种机器学习组合建模到 SHAP 解释、预后验证与免疫药敏分析。
- [[scenarios/clinical-prediction-survival|临床预测与生存分析]] — 队列随访或二分类结局：生存曲线、HR 森林图、预后模型构建与评价（区分度、校准、临床获益）。
- [[scenarios/sc-bulk-integration-playbook|单细胞 × Bulk 多组学联合决策树（Playbook）]] — 连接单细胞机制发现与大样本 Bulk 临床队列验证的联合决策树：从单细胞关键亚群 Marker/轨迹基因出发，经交集收敛、Bulk 投射/反卷积与机器学习建模完成临床转化验证。
- [[scenarios/stromal-tme-scrna-st-playbook|单细胞与空转肿瘤基质微环境思路分支树（Playbook）]] — 面向「单细胞转录组 + Visium 空间转录组 + 临床 Bulk 队列」的肿瘤基质微环境专题思路分支树（7 阶段 DAG 子树），支持双上游汇合节点（requires）与多套顶刊风格模板按需切换。
- [[scenarios/scrna-stepwise-playbook|单细胞转录组步进决策树（Playbook）]] — 单细胞转录组“走一步看一步”步进决策树：从 QC、去批次整合到细胞注释后，展开 7 大下游科研探索分支（含 Branch 7 单细胞 × 空转基质微环境子树），并用标准中间表衔接可视化模板。
- [[scenarios/spatial-proteomics-immunoediting-playbook|多通道空间蛋白组 × mROI 空间转录组肿瘤免疫编辑分支树（Playbook）]] — 面向「多通道单细胞空间蛋白组（CyCIF / CODEX / IMC）+ 定向微区空间转录组（PickSeq / GeoMx mROI）+ TCGA 临床队列」的肿瘤免疫编辑与空间进展分析分支树（6 阶段 DAG 子树），支持空间邻域主题建模、肿瘤边界梯度、空间滞后与多基因共表达/预后验证。
- [[scenarios/differential-enrichment|差异表达与富集分析]] — 两组或多组的差异基因展示（火山图）与通路层面的结果（GSEA、GSVA、富集气泡/柱图）。
- [[scenarios/model-explanation|模型解释与特征重要性]] — 机器学习模型的特征重要性与 SHAP 解释图，以及特征筛选。
- [[scenarios/arthritis-pan-disease-myeloid-playbook|泛关节炎外周血-滑膜跨组织单细胞与空间髓系免疫互作分支树（Playbook）]] — 面向「外周血 + 靶器官（滑膜）配对多病种 scRNA-seq + Visium 空间热点（SpottedPy）+ 糖酵解代谢轨迹 + 多中心 Bulk 临床回归 + NK-巨噬细胞-T 通讯」的自身免疫关节炎 6 阶段分支树（Playbook）。
- [[scenarios/geneset-theme-playbook|特定修饰与主题基因集挖掘决策树（Playbook）]] — 面向乳酸化、泛素化/乙酰化等 PTM 修饰、铁死亡及代谢主题基因集的专病挖掘决策树：从基因集定义、多算法打分到单细胞高活亚群深挖与 Bulk 分子分型闭环。
- [[scenarios/correlation|相关性分析]] — 变量两两相关、基因与免疫浸润/通路的相关，以及相关结果的热图、连线、散点展示。
- [[scenarios/composition-flow|组成与流向]] — 分类变量的构成比例、层级之间的流向与分型对应关系。
- [[scenarios/group-comparison|组间比较]] — 两组或多组连续指标的分布与差异展示：箱线、小提琴、密度、均值柱。
- [[scenarios/pdac-metastasis-spatiotemporal-playbook|肿瘤转移起始细胞时空演化、代谢重编程与单细胞药敏重定位分支树（Playbook）]] — 面向「原发-转移配对 scRNA-seq + 双切片 Visium 空间转录组 + 多队列 Bulk 临床生存 + 单细胞代谢与药敏」的实体瘤转移起始细胞时空演化 7 阶段分支树（Playbook），覆盖 25 套原生 R/Python 算法实现与 11 套 JTM 2026 顶刊绘图模板。
- [[scenarios/dimension-reduction-single-cell|降维与单细胞]] — 样本或细胞的降维展示、单细胞注释与 marker、细胞通讯和轨迹。

## 课题

- [[projects/2026-cai-stromal-tme|乳腺癌基质微环境单细胞与空转联合解析（Cai et al., 2026）]] — Cai et al. (npj Precision Oncology, 2026) 乳腺癌基质单细胞 + Visium 空转 + Bulk 队列 6 阶段走线实录：从多队列基质图谱注释、Ro/e 与 Cox 预后筛选到 ABCA8+ lpFib 免疫排斥与 CCL19+ iFib / PGF+ TipEC 空间通讯验证（已剔除 Fig. 3F–H 湿实验）。
- [[projects/2022-nirmal-melanoma-spatial|原发性黑色素瘤空间进展与免疫编辑多组学解析（Nirmal et al., 2022）]] — Nirmal et al. (Cancer Discovery, 2022, PMC9167783) 原发性黑色素瘤 CyCIF 空间蛋白组 + PickSeq/GeoMx mROI 转录组 + TCGA-SKCM 5 阶段步进走线实录：从 CyCIF 单细胞门控演进图谱、20 μm RCN 空间邻域、边界 PDL1–PD1 免疫互作、空间滞后 TCC 异质性到 S100B 枢纽网络与预后验证（已剔除全部显微图像与 Fig. S4）。
- [[projects/2026-asthma-lactylation-scrna|哮喘气道上皮与巨噬细胞乳酸化单细胞挖掘]] — 哮喘气道单细胞数据集的乳酸化基因集多算法打分、巨噬细胞高活亚群筛选、拟时序轨迹与细胞通讯验证记录。
- [[projects/2026-wang-arthritis-cnbp|泛关节炎外周血与滑膜 CNBP+ 髓系细胞及 NK-巨噬细胞-T 互作解析（Wang et al., 2026）]] — Wang et al. (Journal of Translational Medicine, 2026, PMC13169754) 泛关节炎外周血与滑膜单细胞-空间多组学 6 阶段复刻步进实录：全流程实跑 DoubletFinder/Harmony/ROGUE/AUCell/GseaVis/DoRothEA/CytoTRACE2/Slingshot/CellChat/RCTD/SpottedPy/GSVA，沉淀 3 套新建已验证方法实现、20 套新建 JTM 2026 顶刊绘图模板及 21 张 1:1 视觉对照画廊。
- [[projects/2026-uc-ptm-multiomics|溃疡性结肠炎 20 种翻译后修饰（PTM）多组学挖掘]] — 溃疡性结肠炎（UC）单细胞与 Bulk 队列联合的 20 种 PTM 修饰基因集筛选、101 种机器学习诊断建模与 SHAP 可解释性记录。
- [[projects/2026-sun-ptc-spp1-tam|甲状腺乳头状癌 SPP1+ TAM 多组学机制与 111 组合机器学习转移预测（Sun et al., 2026）]] — Sun et al. (npj Precision Oncology, 2026;10:452, DOI 10.1038/s41698-026-01774-7, PMID 43064763, PMC13788201) 甲状腺乳头状癌 SPP1+ TAM 多组学机制与 111 组合防泄漏机器学习淋巴结转移预测全流程复刻实录：覆盖 12/12 主附图（92 原子 Panel，12 份铁律 7 伴随披露）、18 份分析脚本（27 唯一 1:1 步骤）、37 套铁律 7 gold 绘图模板（含 9 项 promote-default 与 2 项跨槽迁移）、5 份最小标准接口与 7 个本篇衍生 verified 方法实现。
- [[projects/2026-li-pdac-lmic|胰腺导管腺癌肝转移起始细胞（LMIC）与 SEMA3A-NRP1 轴时空多组学解析（Li et al., 2026）]] — Li et al. (Journal of Translational Medicine, 2026, PMC13508459) 胰腺导管腺癌肝转移时空多组学 5 阶段步进走线实录：全流程实跑 25 套原生 R/Python 生信算法包，从 GSE197177 恶性上皮图谱、TSPAN1_MC2/LMIC 转移起始群体、GSM8452857/GSM7498817 Visium 空间生态位、CAF–LMIC SEMA3A–NRP1 通讯轴、YY1 与 scFEA 代谢重编程到 beyondcell 单细胞药敏重定位。
- [[projects/_template|课题步进记录卡模板]] — 新建科研课题的极简 3 行式步进追踪卡模板，记录每一步所用模版、观察现象与触发的下一步决策方向。

## 模板

### draft


### ready

- [[templates/permutation-null-hist-vline|1,000 次空间标签置换零分布直方图+观测值红虚线]]
- [[templates/ml-111-combo-auc-heatmap|111 种机器学习组合多队列 AUC 热图与均值条形图]]
- [[templates/mosaic-marginal-corr-grid|2D 分箱主导亚群马赛克相关性矩阵+边缘堆叠密度图]]
- [[templates/cellchat-signaling-role-scatter|CellChat 信号通路发送-接收强度二维角色散点图]]
- [[templates/cellchat-bubble-highlight-grid|CellChat 网格线+暗红高亮关键配受体通讯气泡图]]
- [[templates/complexheatmap-split-corr|ComplexHeatmap 双轨行注释分块相关性星号热图]]
- [[templates/fy-nomogram|Cox/Logistic 列线图与校准曲线]]
- [[templates/monocle2-ddrtree-pseudotime-ridges|DDRTree 拟时序分支轨迹与亚群密度山脊组合图]]
- [[templates/deg-rank-waterfall-ribbon|DEG排序渐变瀑布丝带图]]
- [[templates/depmap-dual-scale-heatmap|DepMap 双标度横向黑框基因依赖性与效应热图]]
- [[templates/nmf-metaprogram-sensitivity|GeneNMF 共识元程序数量（nMP）多指标敏感性趋势图]]
- [[templates/gseavis-tri-track|GseaVis 三轨跑分曲线-红蓝排序梯度-指标分布图]]
- [[templates/km-survival-curve|KM 生存曲线与风险表]]
- [[templates/fy-lasso|LASSO Cox 系数路径与交叉验证图]]
- [[templates/libra-deltapct-volcano|Libra双向DeltaPct火山图]]
- [[templates/fy-nicecalibration|Logistic 模型校准曲线与 HL 检验]]
- [[templates/misty-community-network|MISTy 多视图空间互作社区网络图]]
- [[templates/fy-pca|PCA降维置信椭圆图]]
- [[templates/rcn-composition-stacked-heatmap|RCN 聚簇与分期堆叠复合热图]]
- [[templates/shap-importance-bar|SHAP 条形图（含环形 inset）]]
- [[templates/shap-radial-bar|SHAP 环形贡献图]]
- [[templates/shap-beeswarm|SHAP 蜂群图]]
- [[templates/fy-string-plus|STRING互作证据打分网络图]]
- [[templates/spottedpy-distance-halfviolin|SpottedPy 空间热点与冷点双向半小提琴距离对比图]]
- [[templates/vector-flow-umap|VECTOR 发育向量场与分化潜能 UMAP 图]]
- [[templates/visium-hex-celldegree|Visium 六边形 6-NN 空间异型连接度（CellDegree）图]]
- [[templates/spatial-he-coexpr-raincloud-card|Visium 切片横幅+反卷积分布+通路热图+镜像雨云组合卡]]
- [[templates/spatial-nn-kde-overlap|Visium 空间跨点最近邻共同带宽 KDE 重叠密度曲线图]]
- [[templates/voronoi-neighborhood-mosaic|Voronoi 细胞空间邻域镶嵌图]]
- [[templates/bulk-de-volcano|bulk 差异火山图（分级着色）]]
- [[templates/split-category-receptor-heatmap|ggh4x 彩色功能分类顶条+白缝分块受体热图]]
- [[templates/coexpr-sphere-network|hdWGCNA 共表达模块球体网络图]]
- [[templates/pheatmap-grouped-bordered|pheatmap 紧凑黑框分组注释热图（代谢/通路活性）]]
- [[templates/rmda-dual-axis-dca|rmda双底轴临床决策曲线]]
- [[templates/fy-pairwiselogrank|三组以上 KM 曲线与两两比较表]]
- [[templates/tri-panel-stage-umap|三联分群分期患者 UMAP]]
- [[templates/pca-scree-loadings-panel|主成分方差碎石图与特征载荷排序面板]]
- [[templates/quadrant-contour-prop-combo|二维核密度等高线四象限与比例组合图]]
- [[templates/subgroup-hazard-forest|亚组分析森林图]]
- [[templates/cluster-kegg-bars|亚群富集条形图与命中数]]
- [[templates/fy-immune-network|免疫细胞相关预后网络图]]
- [[templates/coexpr-module-enrich-bars|共表达模块功能富集分面条图]]
- [[templates/fy-dca|决策曲线与净获益分析]]
- [[templates/fy-circgroup|分型对应关系圈状热图]]
- [[templates/pvalue-threshold-heatmap|分期两两比较显著性阈值数值热图]]
- [[templates/stage-track-block-heatmap|分期色带分块通路热图]]
- [[templates/grouped-spearman-lm-scatter|分组Spearman回归散点图]]
- [[templates/fy-panpie|分组临床分期扇形矩阵图]]
- [[templates/pathway-stat-violin|分组小提琴图（含统计标注）]]
- [[templates/scp-comp-ring|分组构成同心环图]]
- [[templates/scp-comp-dot|分组构成点图]]
- [[templates/scp-comp-rose|分组构成玫瑰图]]
- [[templates/scp-comp-trend|分组构成趋势图]]
- [[templates/scp-comp-area|分组构成面积图]]
- [[templates/scp-comp-pie|分组构成饼图]]
- [[templates/fy-bubble-volcano|分组气泡火山图]]
- [[templates/scp-flow-chord|分组流向和弦图]]
- [[templates/scp-flow-sankey|分组流向桑基图]]
- [[templates/scp-group-heatmap|分组热图（多分组注释）]]
- [[templates/fy-twovarcor|分组相关性散点与系数差异检验]]
- [[templates/fy-bar|分组着色柱图与正负富集柱图]]
- [[templates/marginal-hist-scatter|分组线性回归置信带与双边缘直方图散点图]]
- [[templates/fy-crosslink|分组节点跨列连线图]]
- [[templates/scp-expr-ridge|分组表达密度图]]
- [[templates/scp-group-dot-heatmap|分组表达点阵热图]]
- [[templates/scp-count-bar|分组计数柱图]]
- [[templates/seurat-faceted-multibox-dotplot|分面独立多框标志基因气泡点图（Seurat风格+谱系色条）]]
- [[templates/pathway-zscore-heatmap|功能基因与通路Zscore热图]]
- [[templates/ml-decile-calibration-curve|十分位校准曲线+左上框图例]]
- [[templates/circos-tf-pathway-ring|半圆双环转录因子-靶基因-通路关联图]]
- [[templates/half-violin-decile-shift|半小提琴与分位数偏移哑铃图]]
- [[templates/fy-boxviolin|半小提琴箱线散点组合图]]
- [[templates/ml-single-roc-bootstrap-ci|单模型pROC+Bootstrap置信带]]
- [[templates/scdist-perturbation-ci-forest|单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）]]
- [[templates/infercnv-chromosome-heatmap|单细胞全染色体拷贝数变异（inferCNV）分裂热图]]
- [[templates/scrna-celltype-umap|单细胞细胞类型 UMAP（铁律7金标版）]]
- [[templates/beyondcell-quadrant-volcano|单细胞药敏双阈值象限散点/火山图（Beyondcell）]]
- [[templates/drug-sensitivity-rank-lollipop|单细胞药物敏感性差异双向棒棒糖图（Beyondcell）]]
- [[templates/irgsea-bidirectional-rra-bubble|双向多亚群通路富集气泡图（含左聚类树与未检叉号标记）]]
- [[templates/scdist-perturbation-diverging-bar|双向条件扰动基因贡献水平条形图（scDist风格）]]
- [[templates/mirrored-prop-bar|双向镜像正/负分组细胞比例条形图]]
- [[templates/fy-nsurvv3|双基因高低分组生存曲线]]
- [[templates/km-paired-topbox-survminer|双栏顶框分层KM生存曲线]]
- [[templates/dual-scale-pathway-comp-heatmap|双色阶 M1/M2 与 CancerSEA 通路热图对齐组织/样本/计数条]]
- [[templates/raincloud-box-combo|叠层核密度-地毯须线-水平箱线组合图（Raincloud Combo）]]
- [[templates/concentric-funnel-ml-upset|同心漏斗+ML特征UpSet图]]
- [[templates/fy-fancybar|含亚组的多组均值柱图与比较]]
- [[templates/radial-arc-cor-track|四分之一圆弧相关性与比例同心轨道图]]
- [[templates/ml-threshold-tradeoff-facets|四指标阈值权衡白框分面图]]
- [[templates/fy-immune-gene|基因与免疫浸润相关性图]]
- [[templates/stromal-hull-umap|基质亚群功能包络UMAP]]
- [[templates/kegg-cluster-bubble|多亚群KEGG通路气泡矩阵]]
- [[templates/metabolism-lollipop-dotplot|多亚群代谢通路棒棒糖图]]
- [[templates/cluster-marker-positivity-bars|多亚群多标志物水平阳性率条形矩阵]]
- [[templates/multicluster-deg-manhattan|多亚群差异基因曼哈顿散点图（jjVolcano风格）]]
- [[templates/tf-activity-corr-combo|多亚群转录因子活性折线+通路相关性双行热图组合]]
- [[templates/stage-distance-boxen-grid|多分期对数坐标水平 Boxen 空间距离图]]
- [[templates/fy-multipanelroc|多变量 Logistic 模型训练/测试 ROC]]
- [[templates/fy-corrgram|多变量相关矩阵散点热图]]
- [[templates/roe-cox-heatmap|多因素Cox与Ro/e热图]]
- [[templates/km-survival-risk-grid|多基因 TCGA 生存风险网格图]]
- [[templates/faceted-overlap-density|多基因分面双组半透明重叠核密度图]]
- [[templates/group-bar-jitter-sig|多基因分面均值柱状抖动散点显著性图]]
- [[templates/split-condition-umap|多条件分面共享图例 UMAP（铁律7金标版）]]
- [[templates/condition-contour-density-umap|多条件半透明填充等值线密度 UMAP]]
- [[templates/cycif-feature-umap-strip|多标志物连续蛋白强度 UMAP 条带]]
- [[templates/ml-multimodel-pr-curve|多模型PR曲线+精确AUPRC]]
- [[templates/ml-multimodel-roc-panel|多模型ROC+下三角阶梯AUC]]
- [[templates/fy-timeroc|多模型时间依赖 ROC 曲线]]
- [[templates/fy-mutlandscape|多组学突变景观组合热图]]
- [[templates/cancersea-multitrack-oncoplot|多轨对齐 TCGA 突变瀑布图+CancerSEA ssGSEA 热图+临床色带]]
- [[templates/gseavis-multigrid-running-es|多通路运行富集曲线网格图（GseaVis条码红蓝带）]]
- [[templates/spatial-coexpr-multichannel|多通道空间表达与重点区域]]
- [[templates/meta-forest-hr|多队列随机效应生存 Meta 分析森林图]]
- [[templates/set-upset|多集合交集 UpSet 图]]
- [[templates/set-venn|多集合交集维恩图]]
- [[templates/pred-density-scatter|密度散点与边缘分布]]
- [[templates/fy-bubbles|富集与表达气泡图]]
- [[templates/fy-bubble|富集分析对角排列气泡图]]
- [[templates/gsea-running-enrichment|富集跑分曲线与条码图]]
- [[templates/fy-basezoom|局部放大气泡散点图]]
- [[templates/split-half-violin-pointrange|左右真拼合半小提琴与偏置点须双条件对比图（纯画布）]]
- [[templates/irgsea-activated-upset|左彩色集合条与斑马点阵多集合交集 UpSet 图（irGSEA风格）]]
- [[templates/fy-rankheatmap|差异倍数分档注释热图]]
- [[templates/scp-de-volcano|差异表达火山图]]
- [[templates/clustered-corr-boxes|带聚类框与引线的相关矩阵]]
- [[templates/spectral-density-ridgeline|彩虹光谱渐变密度山脊图+参考中位虚线（ggridges）]]
- [[templates/group-hull-pca|微区域样本半透明凸包包络 PCA 图]]
- [[templates/fy-batch-bestseparationv3|批量最佳切点生存曲线]]
- [[templates/pseudotime-branch-curves|拟时序多分支基因曲线网格]]
- [[templates/fy-oncoprintv2|按通路分组的突变瀑布图]]
- [[templates/ordered-module-track-curve|排序样本共表达模块曲线与分期色带图]]
- [[templates/outlier-free-classic-grouped-boxplot|无外框去离群点经典轴多特征分组箱线图（纯画布）]]
- [[templates/borderless-violin-pointrange|无描边纯色小提琴与内嵌点须均值标准差图（顶标注中位数）]]
- [[templates/cluster-similarity-phylo|无根层级细胞亚群相似度系统发育树]]
- [[templates/monochrome-deseq-volcano|极简棕褐单色差异表达火山图]]
- [[templates/coexpr-hub-radial-network|枢纽基因共表达放射网络图]]
- [[templates/scrna-feature-umap-grid|标志基因表达 UMAP 网格（铁律7金标版）]]
- [[templates/fy-heatmap|样本相关聚类热图]]
- [[templates/checkpoint-group-boxplot|检查点分组表达箱线图]]
- [[templates/fy-pancancer-boxplot-plus|泛癌肿瘤对照分组箱线图]]
- [[templates/kde-contour-cluster-umap|深色 Magma 2D 核密度与分簇虚线等值轮廓 UMAP]]
- [[templates/nebulosa-kde-umap|深色背景 Nebulosa 核密度加权 UMAP 图]]
- [[templates/stage-stacked-prop-bar|演进分期百比堆叠构成条形图]]
- [[templates/stage-boxplot-jitter-sig|演进分期箱线抖动散点与显著性图]]
- [[templates/scp-feature-heatmap|特征表达热图]]
- [[templates/feature-umap-contrast-grid|独立色条异量纲特征 UMAP 网格（铁律7金标版）]]
- [[templates/nebulosa-white-kde-umap|白底无框 Nebulosa 核密度 UMAP 图（药敏/基因富集）]]
- [[templates/fy-linkcor|相关热图与连线蝴蝶图]]
- [[templates/discrete-1dkde-quantile-band|离散分列1D-KDE分位带图]]
- [[templates/nmf-niche-dotbar-combo|空间 NMF 微生态因子点阵与通路富集联动图]]
- [[templates/spatial-cell-highlight-grid|空间单细胞坐标表型高亮散点分面网格]]
- [[templates/spatial-hotspot-ternary|空间热点重心三元坐标图（SpottedPy Ternary）]]
- [[templates/spatial-expression-contour|空间蛋白表达等高线地形图]]
- [[templates/spatial-feature-grid|空间转录组特征分布网格]]
- [[templates/spatial-cooccurrence-matrix|空间邻域置换检验离散三态共现矩阵]]
- [[templates/spatial-lr-coloc-dual|空间配受体四态共定位与连续互作评分双联图]]
- [[templates/resampling-metric-box|箱线、散点与均值]]
- [[templates/fy-boxdensity|箱线图叠加密度分布图]]
- [[templates/ml-thick-gap-confusion-card|粗白缝4色混淆矩阵+7指标卡]]
- [[templates/spatial-black-canvas-hotspot|纯黑底高对比空间转录组活性热点图（单特征/多通路）]]
- [[templates/tissue-ratio-prop-combo|组织构成与样本比例组合图]]
- [[templates/cell-prop-radar|细胞亚群跨条件雷达图（Radar）]]
- [[templates/cell-prop-flow-bar|细胞比例堆叠流带图]]
- [[templates/scp-cell-cor-heatmap|细胞相似度热图]]
- [[templates/marker-bubble-dotplot|细胞类型 × 基因气泡点图]]
- [[templates/cellchat-circos-multi|细胞通讯多轨环形图（配受体互作+表达热图+柱状轨）]]
- [[templates/cellchat-heatmap-count-bar|细胞通讯数值热图与右侧汇总条形联动图（CellPhoneDB/CellChat）]]
- [[templates/cellchat-count-heatmap|细胞通讯计数柱状热图]]
- [[templates/cellchat-zero-collision-circle|细胞通讯零碰撞定向圆环网络图（计数与权重双模式）]]
- [[templates/boundary-intensity-gradient|肿瘤基质边界空间荧光强度梯度曲线]]
- [[templates/beeswarm-median-iqr-brackets|蜂群散点+中位IQR与P括号]]
- [[templates/aligned-table-arrow-forest|表图锁行截断箭头森林图]]
- [[templates/compartment-dual-track-bars|表皮真皮双区室堆叠条图]]
- [[templates/fy-risktable|训练与验证集风险评分多因素森林表]]
- [[templates/curved-hub-pathway-net|贝塞尔弧线枢纽基因-信号通路相关星形网络图]]
- [[templates/cellchat-dual-cohort-highlight-bubble|跨双队列配受体通讯概率对比气泡图（支持双色标高亮）]]
- [[templates/lodo-pr-prevalence-grid|跨队列 LODO 精准-召回曲线（PR Curve）+ 阳性率基线图]]
- [[templates/cellchat-signaling-ring|通路定向细胞通讯弦图]]
- [[templates/rcn-horizontal-bar-pie|邻域水平堆叠与功能饼图]]
- [[templates/spatial-he-deconv-panel|配准组织图与反卷积对照]]
- [[templates/lr-bubble-matrix|配受体互作概率气泡矩阵]]
- [[templates/lr-bipartite-bubble|配受体双轴连线气泡图]]
- [[templates/diffusion-trajectory-overlay|降维轨迹与功能模块叠图]]
- [[templates/fy-smoothhrv2|限制性立方样条 HR 曲线]]
- [[templates/stacked-zero-gap-multi-method-violin|零间距多算法纵向堆叠纯色小提琴图（VlnPlot堆叠风格）]]
- [[templates/roe-centered-colorbar-heatmap|顶居中色条 Ro/e 与有符号 Z-score 富集矩阵热图]]
- [[templates/paired-donut-slopegraph|顶部双甜甜圈配对组织比例斜率对比图]]
- [[templates/roe-composition-tri-heatmap|顶部构成+左侧比例+Log2(Ro/e) 三联对齐热图]]
- [[templates/ml-prob-threshold-boxplot|预测概率空心箱线+冻结阈值]]

### archived


## 分析家族

### draft

- [[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]] — 面向临床二分类结局（如淋巴结转移 pN1 vs pN0）执行患者级零交集分层划分、折内独立标准化与向量化 Rao 稳定性特征筛选、多算法组合嵌套交叉验证选型、固定方向 pROC 评估（levels=c(0,1), direction="<" 杜绝 AUC 翻转）及折外冻结 Youden 阈值泛化验证（含患者级 Bootstrap 95% CI）。

### ready

- [[methods/bulk-expression-preprocessing|Bulk 转录组表达定量、探针重注释与批次校正]] — 完成 Bulk RNA-seq 原始 Counts 向 TPM/FPKM 的标化换算、芯片探针向 Gene Symbol/lncRNA 的重注释、子集表达矩阵提取与多队列 limma/ComBat 批次效应校正；已内置原生 R `limma::removeBatchEffect` 可执行实现并在真实 TCGA-PAAD 队列验证。
- [[methods/rna-velocity|RNA 速度与细胞速率向量场分析]] — 推断单细胞转录动态方向与细胞速率向量场：支持基于 spliced/unspliced 剪接动力学的 scVelo，以及无需内含子计数的 VECTOR（PCA 分位数极化 + UMAP 网格方向流场）和 scTour（PyTorch VAE + Neural ODE 潜空间细胞速率向量场），后者两套原生实现已在真实 PDAC 切片实跑验证。
- [[methods/coexpression-ppi-network|共表达网络（WGCNA）与分子互作网络分析]] — 基于标准化表达谱构建基因共表达网络（Spearman/WGCNA）识别核心枢纽基因 1-hop 邻域与性状关联模块，并结合 STRING/PPI 证据挖掘候选生物标志物集合；已封装 Spearman 共表达网络与 Hub 模块打分 Python 实现。
- [[methods/batch-integration|单细胞批次整合]] — 在保留生物学差异的前提下对齐多样本/跨数据集技术批次，内置 Seurat 锚点整合、SCP Harmony 封装与原生 R harmony::RunHarmony 独立可执行实现（3 套已验证 R 实现）。
- [[methods/cell-clustering|单细胞聚类分析]] — 在低维嵌入上构建邻居图并划分 cluster；cluster 是分析单位，不是细胞类型。
- [[methods/cell-quality-control|单细胞质量控制]] — 按显式阈值计算逐细胞 UMI、基因数与线粒体/核糖体比例以标记 Pass/Fail（SCP RunCellQC），并内置原生 R ROGUE 转录组熵模型定量单细胞聚簇纯度与亚群异质性（2 套已验证 R 实现）。
- [[methods/dimensionality-reduction|单细胞降维分析]] — 在标准化/缩放后的表达上计算 PCA 与 UMAP，为聚类、可视化和轨迹提供低维表示。
- [[methods/reference-mapping|参考图谱映射]] — 把查询细胞映射到参考标签并返回预测分数；Seurat 标签转移已验证，UMAP 投影分支未通过。
- [[methods/doublet-detection|双细胞检测]] — 按样本识别双细胞；scDblFinder 分支在批准公开用例与直接 scDblFinder 结果一致（非全量 SCP 等价），DoubletFinder 等其他分支未运行。
- [[methods/regression-resampling-evaluation|回归模型的重采样评估与折外预测]] — 汇总已有折外回归预测，计算逐折 RMSE/MAE/R2/r；不训练模型、不生成重采样。
- [[methods/shap-explanation|基于 SHAP 的模型解释]] — 对既定模型输出作 SHAP 归因，输出汇总表和逐样本贡献表；不训练、不划分数据。
- [[methods/genomic-epigenomic-landscape|基因组突变、CNV 与表观遗传图谱]] — 涵盖体细胞突变景观（oncoplot / TMB / TiTv / 共现互斥 / COSMIC 突变签名）、拷贝数变异（GISTIC CNV / 单细胞 infercnvpy TotalCNV）、DNA 甲基化年龄/差异及 ChIP-seq/bigWig 信号轨迹分析；已内置原生 Python `infercnvpy` 单细胞拷贝数负荷可执行实现。
- [[methods/gene-set-scoring|基因集与通路签名打分]] — 覆盖单细胞与 Bulk 通路签名打分（AddModuleScore / AUCell / GSVA）、14 通路活性推断（PROGENy）、DoRothEA + VIPER 转录因子调控子与虚拟蛋白活性推断（Virtual Inference of Protein-activity）、scMetabolism + VISION 代谢通路打分，以及 scFEA PyTorch 图神经网络单细胞代谢通量与化学计量平衡动力学模拟（7 套已验证原生 R/Python 实现）。
- [[methods/gene-set-enrichment|基因集富集分析]] — 同时支持过代表检验（clusterProfiler ORA）与排序基因集富集分析（原生 R fgseaMultilevel + msigdbr 及 Python 预排序 GSEA），覆盖 GO、KEGG 与 Hallmark 基因集（3 套已验证 R/Python 实现）。
- [[methods/differential-expression|差异表达分析]] — 在明确对比组之间检验单细胞与 Bulk 表达差异：覆盖单细胞 Wilcoxon 秩和检验（Seurat/SCP）、Bulk 原始计数负二项模型（DESeq2）与经验贝叶斯线性模型（原生 R limma::eBayes）（3 套已验证 R 实现）。
- [[methods/trajectory-inference|拟时序与轨迹推断]] — 在低维嵌入或潜空间推断单细胞分化轨迹、分支拟时序与发育潜能：涵盖 Slingshot、Monocle2/3、destiny DiffusionMap 扩散拟时序（DPT）、CytoTRACE2 干性/发育潜能评分，以及 scTour PyTorch VAE + Neural ODE 无根拟时序与细胞速率向量场（8 套已验证 R/Python 实现）。
- [[methods/dynamic-feature-analysis|拟时序动态特征分析]] — 沿 pseudotime 拟合每个特征的平滑趋势，输出变化显著性、解释度和峰/谷时间。
- [[methods/survival-prognosis-analysis|生存分析与临床预后建模]] — 面向单队列与多队列临床随访数据开展 Kaplan-Meier 生存分层（median/quartile/maxstat 最佳切点）、单/多因素 Cox 比例风险回归以及 meta::metagen 多队列随机效应 HR Meta 合并森林图分析（2 套已验证 R 实现）。
- [[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]] — 面向 10x Visium 空间转录组与 CyCIF 空间蛋白组，涵盖空间邻域组成（RCN/Spatial LDA）、最近邻置换共现/排斥检验、空间滞后肿瘤群落（TCC）、Visium 多通道签名共定位，以及原生 spacexr::RCTD 空间细胞反卷积、mistyR 多视图空间依赖建模、RcppML::nmf 空间微生态因子分解与 6-NN 六边形异型连接度 CellDegree（8 套已验证 R/Python 实现）。
- [[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]] — 统计各样本或临床分组的细胞亚群计数、相对占比、Ro/e 组织偏好与样本级比例差异检验；严格区分描述性细胞汇总与以样本为独立单位的成分统计推断，并通过显式渲染桥接对接 10 类组成/流向模板。
- [[methods/cell-type-annotation|细胞类型注释]] — 综合参考标签映射（SingleR）、CyCIF 多重蛋白表型聚类（scimap GMM）与泛癌预训练监督学习恶性/正常上皮判别（scMalignantFinder），为单细胞分配细胞类型与恶性状态（3 套已验证 R/Python 实现）。
- [[methods/cell-cell-communication|细胞通讯与配受体网络分析]] — 基于已注释单细胞或空间转录组推断细胞亚群间配体-受体互作概率、信号通路层级强度及发送/接收角色；已封装原生 R CellChat 2.2 通讯网络与 Python CellPhoneDB 风格置换检验互作推断（3 套已验证 R/Python 实现）。
- [[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]] — 基于 Bulk 转录组表达谱结合单细胞参考图谱（BayesPrism 贝叶斯 in silico 反卷积）及 CIBERSORT/ssGSEA/ESTIMATE 等策略定量肿瘤微环境细胞浸润丰度，并关联分子分型与临床预后；已内置原生 R BayesPrism 可执行实现并在真实 TCGA-PAAD 队列验证。
- [[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]] — 基于体外细胞系药敏特征库（GDSC/CTRP/PRISM）、单细胞药敏重定位模拟（beyondcell PSc）及 DepMap CRISPR 基因依赖性验证预测细胞亚群与分子分型的治疗脆弱性；已内置原生 R beyondcell 单细胞药敏打分可执行实现。
- [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]] — 面向 Bulk 转录组、单细胞与多组学矩阵执行无监督分层聚类、共识聚类（ConsensusClusterPlus / MOVICS 等分子分型）、多供体 GeneNMF 瘤内共识元程序分解（含 SVD 矩阵秩预检与 UCell 活性评分）以及 PCA/PCoA/PERMANOVA(Adonis) 群落与亚型方差解释分析。
- [[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]] — 提供多集合交集定量（Venn / UpSet）、多变量两两相关性与距离检验、组间分布假设检验（Wilcoxon / Kruskal-Wallis / PERMANOVA）及探索性降维排序（PCA / PCoA）的通用分析规范与模板桥接。

## 组合流程

### draft

- [[methods/breast-cancer-stromal-tme-workflow|乳腺癌基质单细胞与空转微环境复刻流程]] — 文献《Integration of single-cell and spatial transcriptomics reveals stromal cell features in breast cancer》（Cai et al., npj Precision Oncology 2026）纯生信方法拆解与复刻组合流程（已剔除湿实验 Fig. 3F–H，含正文-附加材料映射、面板覆盖清单与双份代码存档）。
- [[methods/melanoma-spatial-immunoediting-workflow|原发性黑色素瘤空间蛋白组与微区转录组免疫编辑复刻流程]] — 文献《The Spatial Landscape of Progression and Immunoediting in Primary Melanoma at Single-Cell Resolution》（Nirmal et al., Cancer Discovery 2022, PMC9167783）纯生信分析与 1:1 复刻组合流程（覆盖 Fig. 1–7 + Supp. Fig. S1–S7 共 14 张图 105 条原子面板记录；已剔除全部纯显微/H&E 图与 Fig. S4 及概念图 1A/7I/7J/S2A/S2B）。
- [[methods/arthritis-cnbp-myeloid-workflow|泛关节炎外周血与滑膜单细胞-空转 CNBP+ 髓系细胞全流程]] — 文献《Single-cell and spatial profiling of peripheral blood and synovium unveils pro-arthritis CNBP+ myeloid cells》（Wang et al., JTM 2026, PMC13169754）全原生 R/Python 复刻流程，覆盖 Fig. 1–8 与 Supp. Fig. S1–S13 共 21 张计算图（145 个计算面板 + 21 个严格诚实排除面板，含 S14 概念图整图排除）。
- [[methods/pdac-liver-metastasis-spatiotemporal-workflow|胰腺导管腺癌肝转移起始细胞（LMIC）时空多组学与 SEMA3A-NRP1 轴复刻流程]] — 文献《Integrative spatiotemporal transcriptomics identifies a liver metastasis-related initial cell population associated with the SEMA3A-NRP1 axis in pancreatic ductal adenocarcinoma》（Li et al., JTM 2026, PMC13508459）全原生 R/Python 25 套生信算法包实跑复刻流程（覆盖 Fig. 1–8 + Supp. Fig. S1–S8 共 16 张计算图；剔除概念图 1A/S6A/S6C 与湿实验/IHC 8A–E/8G 及整张 Fig. S9）。

### ready

- [[methods/asthma-lactylation-workflow|乳酸化与代谢研究分析流程]] — 保留来源步骤、参数与分组差异的研究流程；共同分析引用现有家族，所有来源分支未重跑。
- [[methods/uc-ptm-workflow|修饰分型与模型分析流程]] — 保留来源步骤、参数与分组差异的研究流程；共同分析引用现有家族，所有来源分支未重跑。
- [[methods/scop-workflows|单细胞与空间组学工作流]] — 12 份固定版本上游 Rmd 流程的输入、执行边界和方法链；未 Knit，未作为 L1 配方运行。
- [[methods/scp-standard-workflow|单细胞标准预处理、降维与聚类]] — SCP 标准预处理、降维与聚类的组合流程记录；单步方法见质量控制、降维、聚类和整合家族。
- [[methods/scrna-preprocess-doublet-qc-harmony|单细胞预处理、批次校正与聚类]] — 青光眼课题的预处理、QC、双细胞与 Harmony 组合流程记录；单步方法见对应家族。
- [[methods/ptc-spp1-tam-multiomics-ml-workflow|甲状腺乳头状癌 SPP1+ TAM 多组学与111组合ML预测流程]] — 文献《AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer》（Sun et al., npj Precision Oncology 2026;10:452, PMID 43064763, PMC13788201）全原生 R/Python 多组学与防泄漏 111 组合机器学习复刻流程，覆盖 12 张计算主附图（92 原子 Panel + 17 诚实排除面板，Fig. 6A–D 另于 workflow.exclusions 排除）、18 份分析脚本（27 唯一 1:1 步骤）、37 套铁律 7 gold 模板及 12 份分层披露说明。
- [[methods/uc-spatial-workflows|空间转录组分支与推断边界]] — 区分原空间探索、整理版主线、历史 CellTrek/伪超分辨与 RCTD+CellChat 最终来源及其后处理，保留算法替代的真实含义。

## 技术资料

### ready

- [[methods/scp-local-source|SCP 源码本地化]] — SCP v0.5.6 源码本地化与加载器资料；不是可执行分析，也不是独立方法家族。
- [[methods/scp-visualization-interface|SCP 绘图函数与图接口映射]] — SCP 绘图函数到 Wiki 图表接口的映射与适配资料；不是分析方法。
- [[methods/asthma-lactylation-source-catalog|乳酸化研究脚本来源索引]] — 159 份研究代码、154 个不同字节版本的来源及去重索引；只编译知识，未运行。
- [[methods/figureya-multilanguage-assets|交互绘图与多语言工具索引]] — 登记 FigureYa 压缩包中 10 个非 Rmd 工具的原始入口、输入与未运行边界；另提示 R/Python 混合模块，不能作为可执行分析推荐。
- [[methods/uc-ptm-source-catalog|修饰研究脚本来源索引]] — 132 份研究代码、90 个不同字节版本的来源及去重索引；只编译知识，未运行。
- [[methods/scp-cellqc-doublet|单细胞 QC 与双细胞检测]] — SCP QC 与双细胞检测的原始脚本和作者实现记录；分析问题见质量控制与双细胞检测家族。
- [[methods/scop-analysis-guide|单细胞与空间分析方法导航]] — 将 scop 候选实现映射到既有 13 个规范家族，并整理通信、调控、空间、ATAC、反卷积等新增领域；2026-11-12 执行矩阵 analysis-entry 99 pass / 45 not_run、backend 5 pass / 16 not_run。
- [[methods/scop-source-catalog|单细胞与空间组学来源索引]] — 固定 scop 0.9.2：362 个导出、81 个绘图入口与 12 个上游流程；核心包已装 Wiki R 库，逐 Rd 示例执行矩阵 250 pass / 112 not_run / 0 fail（2026-11-12）。
- [[methods/scop-visualization-guide|单细胞与空间绘图入口导航]] — 81 个 scop 原生绘图入口的图形类别、声明输入与上游结果边界；2026-11-12 执行矩阵 69 pass / 12 not_run，不继承 SCP 图样或回放。
- [[methods/scp-source-catalog|单细胞全库来源与入口索引]] — 142 个导出及 238 个源码定义的逐项来源核对；链接规范家族与原生绘图入口，区分来源归档、实现运行和资料确认。
- [[methods/scp-integration|单细胞多样本整合]] — SCP 单细胞多样本整合的原始脚本与作者实现记录；分析问题见批次整合家族。
- [[methods/scp-de-enrichment-dynamic|单细胞差异表达、基因集富集与动态特征]] — SCP 差异表达、富集和动态特征的原始脚本与作者实现记录；分析问题见四个对应家族。
- [[methods/scrna-marker-annotation|单细胞标记基因注释与聚类检查]] — 青光眼 scRNA 课题的 marker 注释与聚类检查实现记录；分析问题见细胞类型注释与聚类家族。
- [[methods/scp-viz-statplots|单细胞统计与相关绘图入口]] — SCP 原生绘图实现的对象输入、上游链路、独立闭包及逐形态证据；资料确认不授予额外分支验证，不作为新分析家族。
- [[methods/scp-annotation-projection|单细胞自动注释与参考投影]] — SCP 自动注释与参考投影的原始脚本和作者实现记录；分析问题见细胞类型注释与参考映射家族。
- [[methods/scp-viz-heatmaps|单细胞表达与动态热图入口]] — SCP 原生绘图实现的对象输入、上游链路、独立闭包及逐形态证据；资料确认不授予额外分支验证，不作为新分析家族。
- [[methods/scp-trajectory-velocity|单细胞轨迹推断与 RNA 速度]] — SCP 轨迹与 RNA 速度的原始脚本和作者实现记录；分析问题见轨迹、速度和动态特征家族。
- [[methods/scrna-pathway-signature-ensemble|单细胞通路签名打分与组间比较]] — 青光眼课题的通路签名打分与组间比较实现记录；五种分数相加是课题特定组合，不是通用标准。
- [[methods/scp-viz-dimplots|单细胞降维与表达绘图入口]] — SCP 原生绘图实现的对象输入、上游链路、独立闭包及逐形态证据；资料确认不授予额外分支验证，不作为新分析家族。
- [[methods/scp-viz-model-overlays|轨迹富集与网络绘图入口]] — SCP 原生绘图实现的对象输入、上游链路、独立闭包及逐形态证据；资料确认不授予额外分支验证，不作为新分析家族。

### archived

- [[methods/local-omics-analysis-guide|组学课题方法去重与选择（已归档摘要）]] — 原本地课题 SHA-256 冗余脚本已移至 pending-curation 归档；请直接使用规范方法家族与步进决策树。
- [[methods/local-omics-visualization-guide|课题绘图依赖与自定义改造（已归档摘要）]] — 原本地课题依赖绘图脚本已移至 pending-curation 归档；请直接使用 L2 可视化模板与 Template Studio。

## 待分类方法

## 来源

- [[sources/figureya|FigureYa 医学科研绘图模块库]]
- [[sources/ks-wechat|单细胞与顶刊多轨可视化代码库 (KS-account-codes)]] — 收录自开源可视化仓库 (KS-account-codes) 的单细胞及生信多轨环形可视化代码与复现模版。
- [[sources/figureya-archive-20251223|压缩包可视化模块增量来源]] — 本地压缩包330项盘点：286项复用旧入口，33项新增或差异Rmd，10项多语言工具，1项贡献模板。

## 接口

- [[interfaces/nmf-k-sensitivity-metrics|GeneNMF 元程序数量（nMP）多指标敏感性评估表]]
- [[interfaces/shap-summary|SHAP 特征贡献汇总表]]
- [[interfaces/shap-samples|SHAP 逐样本值表]]
- [[interfaces/render-umap-groups|UMAP 坐标与分组表]]
- [[interfaces/render-umap-feature-long|UMAP 坐标与特征长表]]
- [[interfaces/bulk-de-table|bulk 差异表达结果表]]
- [[interfaces/survival-time-event-group|个体随访生存表]]
- [[interfaces/model-prediction-shap|临床模型预测风险与 SHAP 贡献表]]
- [[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- [[interfaces/subgroup-effect-table|亚组效应量汇总表]]
- [[interfaces/render-category-points|分组数值与显式抖动表]]
- [[interfaces/render-group-heatmap|分组热图长表]]
- [[interfaces/render-grouped-values|分组细胞级数值表]]
- [[interfaces/cnv-chromosome-matrix|单细胞全染色体拷贝数变异（CNV）窗口矩阵长表]]
- [[interfaces/regression-fold-metrics|回归模型逐折评估指标表]]
- [[interfaces/regression-predictions|回归模型逐样本验证预测表]]
- [[interfaces/candidate-biomarker-list|多算法筛选候选特征基因表]]
- [[interfaces/ml-multi-cohort-auc-matrix|多算法组合跨队列 AUC 基准矩阵表]]
- [[interfaces/deg-result-table|差异表达标准结果表]]
- [[interfaces/render-de-results|差异表达结果表]]
- [[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- [[interfaces/highlight-gene-sets|待标注基因与所属基因集]]
- [[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- [[interfaces/render-feature-heatmap|特征×细胞表达矩阵长表]]
- [[interfaces/render-correlation-heatmap|相似度矩阵长表]]
- [[interfaces/spatial-nn-distance-table|空间转录组/蛋白组最近邻距离明细表]]
- [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]
- [[interfaces/render-dotplot-long|细胞类型 × 基因点图表]]
- [[interfaces/celltype-gene-expression|细胞类型×基因平均表达表]]
- [[interfaces/render-cell-proportions|细胞类型比例表]]
- [[interfaces/render-cell-metadata|细胞级分组元数据表]]
- [[interfaces/render-cell-linkage|细胞级多维流向长表]]
- [[interfaces/render-cell-feature-values|细胞级特征值长表]]
- [[interfaces/render-cell-membership|细胞级集合成员表]]
- [[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]
- [[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- [[interfaces/render-scatter-rgb|配对数值散点的预设颜色表]]
- [[interfaces/render-group-summaries|预计算分组分布摘要表]]
- [[interfaces/render-box-summaries|预计算分组箱线与均值表]]
- [[interfaces/render-marginal-bars|预计算边缘分布条表]]

## 图型

- [[chart-types/anatogram|anatogram]]
- [[chart-types/area|area]]
- [[chart-types/bar|bar]]
- [[chart-types/beeswarm|beeswarm]]
- [[chart-types/boxplot|boxplot]]
- [[chart-types/bubble|bubble]]
- [[chart-types/calibration|calibration]]
- [[chart-types/chord|chord]]
- [[chart-types/circos|circos]]
- [[chart-types/decision-curve|decision-curve]]
- [[chart-types/deg-table|deg-table]]
- [[chart-types/dendrogram|dendrogram]]
- [[chart-types/density|density]]
- [[chart-types/density-scatter|density-scatter]]
- [[chart-types/dot|dot]]
- [[chart-types/dotplot|dotplot]]
- [[chart-types/errorbar|errorbar]]
- [[chart-types/forest|forest]]
- [[chart-types/genome-track|genome-track]]
- [[chart-types/gsea-curve|gsea-curve]]
- [[chart-types/heatmap|heatmap]]
- [[chart-types/ideogram|ideogram]]
- [[chart-types/km-curve|km-curve]]
- [[chart-types/lasso-path|lasso-path]]
- [[chart-types/lollipop|lollipop]]
- [[chart-types/manhattan|manhattan]]
- [[chart-types/network|network]]
- [[chart-types/nomogram|nomogram]]
- [[chart-types/oncoprint|oncoprint]]
- [[chart-types/palette|palette]]
- [[chart-types/pca|pca]]
- [[chart-types/pie|pie]]
- [[chart-types/radial|radial]]
- [[chart-types/radial-bar|radial-bar]]
- [[chart-types/ridge|ridge]]
- [[chart-types/ring|ring]]
- [[chart-types/risk-plot|risk-plot]]
- [[chart-types/roc|roc]]
- [[chart-types/rose|rose]]
- [[chart-types/sankey|sankey]]
- [[chart-types/scatter|scatter]]
- [[chart-types/spatial-map|spatial-map]]
- [[chart-types/spline-hr|spline-hr]]
- [[chart-types/stacked-bar-flow|stacked-bar-flow]]
- [[chart-types/table|table]]
- [[chart-types/ternary|ternary]]
- [[chart-types/trend|trend]]
- [[chart-types/umap|umap]]
- [[chart-types/upset|upset]]
- [[chart-types/venn|venn]]
- [[chart-types/violin|violin]]
- [[chart-types/volcano|volcano]]
- [[chart-types/waterfall|waterfall]]

## 版式

### pending_signoff


### pending_template

- [[layouts/2026-10-22-glaucoma-scrna__fig01-cns-umap|CNS 细胞类型 UMAP（GSE251716）]]
- [[layouts/2026-10-22-scp-example__fig08-group-heatmap|GroupHeatmap (CellType / SubCellType)]]
- [[layouts/2026-11-19-hdwgcna-network__fig01|hdWGCNA 共表达模块球体网络图]]
- [[layouts/2026-11-19-hdwgcna-network__fig02|hdWGCNA 模块 GO 富集分面条图]]
- [[layouts/2026-10-22-glaucoma-scrna__fig02-marker-feature-umap|marker 特征 UMAP 小多图（GSE251716）]]
- [[layouts/2026-10-19-regression-stability__fig03-density-panel|六模型验证预测：密度散点与边缘分布]]
- [[layouts/2026-10-22-glaucoma-scrna__fig06-pathway-violin|分组小提琴与统计标注（GSE251716）]]
- [[layouts/2026-10-22-scp-example__fig11-chord|分组流向和弦图]]
- [[layouts/2026-10-22-scp-example__fig10-sankey|分组流向桑基图]]
- [[layouts/2026-10-22-scp-example__fig16-cell-density|分组表达密度图]]
- [[layouts/2026-10-22-scp-example__fig17-group-heatmap-dot|分组表达点阵热图]]
- [[layouts/2026-10-22-scp-example__fig09-bar|分组计数柱图]]
- [[layouts/2026-10-19-regression-stability__fig04-boxplot-panel|多模型逐折指标：箱线、散点与均值]]
- [[layouts/2026-10-22-scp-example__fig13-upset|多集合交集 UpSet 图]]
- [[layouts/2026-10-22-scp-example__fig12-venn|多集合交集维恩图]]
- [[layouts/2026-10-22-scp-example__fig01-volcano|火山图：Endocrine vs 其余细胞（SCP 示例）]]
- [[layouts/2026-10-22-scp-example__fig14-feature-heatmap|特征表达热图]]
- [[layouts/2026-10-22-scp-example__fig04-rose|玫瑰图组成：计数 dodge（SCP 示例）]]
- [[layouts/2026-10-22-scp-example__fig02-ring|环形组成图（SCP 示例）]]
- [[layouts/2026-10-22-scp-example__fig07-dot|组成点阵图（SCP 示例）]]
- [[layouts/2026-10-22-scp-example__fig05-trend|组成趋势图：计数（SCP 示例）]]
- [[layouts/2026-10-22-scp-example__fig06-area|组成面积图：百分比（SCP 示例）]]
- [[layouts/2026-10-22-glaucoma-scrna__fig04-cell-proportion-flow|细胞比例堆叠与流带（GSE251716）]]
- [[layouts/2026-10-22-scp-example__fig15-cell-cor-heatmap|细胞相似度热图]]
- [[layouts/2026-10-22-glaucoma-scrna__fig03-topjournal-bubble|顶刊样式气泡点图（GSE251716）]]
- [[layouts/2026-10-22-scp-example__fig03-pie|饼图组成（SCP 示例）]]

### ready


### archived

- [[layouts/2026-10-19-regression-stability__fig01-density-grid|六模型验证预测密度散点组图（整图存档）]]
- [[layouts/2026-08-17-shap-feature-mechanism__fig01-shap-a-f|双模型 SHAP 特征贡献组图]]
- [[layouts/2026-10-19-regression-stability__fig02-metric-boxplots|多模型 RMSE、R² 与 MAE 箱线组图（整图存档）]]

## 历史归档索引

- [[index-archive|历史归档配方目录]] — 共 146 条只读历史配方（ready: 109 / draft: 37 / archived: 0），已拆离以保持主索引精简。
