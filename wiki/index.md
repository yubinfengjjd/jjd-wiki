<!-- 由 wiki.py 生成，不要手改 -->

# 目录

检索请用 `catalog.jsonl` 或 `wiki.py find`；本页列出活跃知识主干，历史只读配方已拆离至 `index-archive.md`。

## 场景

- [[scenarios/bulk-ml-biomarker-playbook|Bulk 转录组与机器学习临床标志物决策树（Playbook）]] — Bulk 转录组与临床队列标志物全流程决策树：从多队列批次校正、DEG/WGCNA 交集筛选、101 种机器学习组合建模到 SHAP 解释、预后验证与免疫药敏分析。
- [[scenarios/clinical-prediction-survival|临床预测与生存分析]] — 队列随访或二分类结局：生存曲线、HR 森林图、预后模型构建与评价（区分度、校准、临床获益）。
- [[scenarios/sc-bulk-integration-playbook|单细胞 × Bulk 多组学联合决策树（Playbook）]] — 连接单细胞机制发现与大样本 Bulk 临床队列验证的联合决策树：从单细胞关键亚群 Marker/轨迹基因出发，经交集收敛、Bulk 投射/反卷积与机器学习建模完成临床转化验证。
- [[scenarios/scrna-stepwise-playbook|单细胞转录组步进决策树（Playbook）]] — 单细胞转录组“走一步看一步”步进决策树：从 QC、去批次整合到细胞注释后，展开 7 大下游科研探索分支（含 Branch 7 单细胞 × 空转基质微环境子树），并用标准中间表衔接可视化模板。
- [[scenarios/differential-enrichment|差异表达与富集分析]] — 两组或多组的差异基因展示（火山图）与通路层面的结果（GSEA、GSVA、富集气泡/柱图）。
- [[scenarios/model-explanation|模型解释与特征重要性]] — 机器学习模型的特征重要性与 SHAP 解释图，以及特征筛选。
- [[scenarios/geneset-theme-playbook|特定修饰与主题基因集挖掘决策树（Playbook）]] — 面向乳酸化、泛素化/乙酰化等 PTM 修饰、铁死亡及代谢主题基因集的专病挖掘决策树：从基因集定义、多算法打分到单细胞高活亚群深挖与 Bulk 分子分型闭环。
- [[scenarios/correlation|相关性分析]] — 变量两两相关、基因与免疫浸润/通路的相关，以及相关结果的热图、连线、散点展示。
- [[scenarios/composition-flow|组成与流向]] — 分类变量的构成比例、层级之间的流向与分型对应关系。
- [[scenarios/group-comparison|组间比较]] — 两组或多组连续指标的分布与差异展示：箱线、小提琴、密度、均值柱。
- [[scenarios/virtual-cell-perturbation-playbook|虚拟细胞与计算机内扰动预测全链路决策树（Virtual Cell Playbook）]] — 虚拟细胞（Virtual Cell）端到端研究与选型决策树：按数据前提分流野生型零扰动虚拟敲除（scTenifoldKnk/GenKI）、TF 调控流场与剪接动力学命运偏移（CellOracle/RegVelo）、单与组合扰动转录组外推（GEARS）及去系统偏移强制基线基准评测（Systema+cell-eval），并链接 32 项前沿方法全景选型雷达与 7 大标准接口。
- [[scenarios/drug-discovery-cadd-playbook|计算药物设计与结构药理全链路决策树（CADD Phase 1 Playbook）]] — 计算药物设计与结构药理（Phase 1）端到端决策树：串联药敏重定位、临床表达∩DepMap CERES 可成药靶点发现、RDKit ADMET/PAINS 卫生过滤到确定性 AutoDock Vina 对接、原地对称 RMSD 红对接对照与 ProLIF 真氢键解析，并明确本机 cadd-python 与 Phase 2 算力/科学边界。
- [[scenarios/dimension-reduction-single-cell|降维与单细胞]] — 样本或细胞的降维展示、单细胞注释与 marker、细胞通讯和轨迹。

## 课题

- [[projects/2026-asthma-lactylation-scrna|哮喘单细胞与 Bulk 多队列乳酸代谢相关基因集、共识分型与机器学习诊断挖掘]] — 历史原创课题（来源键 asthma-lactylation）的只读证据核准与增量走线实录：基于公开单细胞 GSE193816 与多套公开 GEO 哮喘 Bulk 队列（GSE63142、GSE43696 及 4 套跨队列探索矩阵；来源存在已知受试者重叠），对账乳酸化转录代理打分、Mono/Mac hdWGCNA、单细胞代谢共识分型（MBC1/MBC2）、历史多算法 ML/GMM-LR 8 基因 LMBDs 签名、114 通路随机森林、CellChat 与气道上皮（AEC）Monocle2 拟时序及 RCC2 功能关联探索产物，诚实纠偏旧卡主张并严格区分历史产物、非独立工程回放与当前 Wiki 新加固实现。
- [[projects/2026-uc-ptm-multiomics|溃疡性结肠炎 20 种翻译后修饰（PTM）多组学挖掘]] — 溃疡性结肠炎（UC）单细胞与 Bulk 队列联合的 20 种 PTM 修饰基因集筛选、101 种机器学习诊断建模与 SHAP 可解释性记录。
- [[projects/2026-sun-ptc-spp1-tam|甲状腺乳头状癌 SPP1+ TAM 多组学机制与 111 组合机器学习转移预测（Sun et al., 2026）]] — Sun et al. (npj Precision Oncology, 2026;10:452, DOI 10.1038/s41698-026-01774-7, PMID 43064763, PMC13788201) 甲状腺乳头状癌 SPP1+ TAM 多组学机制与 111 组合防泄漏机器学习淋巴结转移预测全流程复刻实录：覆盖 12/12 主附图（92 原子 Panel，12 份铁律 7 伴随披露）、18 份分析脚本（27 唯一 1:1 步骤）、37 套铁律 7 gold 绘图模板（含 9 项 promote-default 与 2 项跨槽迁移）、5 份最小标准接口与 7 个本篇衍生 verified 方法实现。
- [[projects/_template|课题步进记录卡模板]] — 新建科研课题的极简 3 行式步进追踪卡模板，记录每一步所用模版、观察现象与触发的下一步决策方向。

## 模板

### draft

- [[templates/gmm-model-auc-cluster-scatter|GMM模型组合AUC聚类椭圆散点图]]
- [[templates/lime-local-explanation-bars|LIME单样本双向局部权重条图]]
- [[templates/oplsda-score-ellipse-plot|OPLS-DA 判别得分与置信椭圆图]]
- [[templates/shap-sample-force|SHAP单样本对向特征推力图]]
- [[templates/shap-sample-waterfall|SHAP单样本瀑布分解图]]
- [[templates/shap-feature-dependence-scatter|SHAP特征依赖与交互着色散点图]]
- [[templates/wgcna-soft-threshold-diagnostic|WGCNA软阈值双联诊断图]]
- [[templates/hdwgcna-module-kme-hubs|hdWGCNA分模块kME与Hub基因网格图]]
- [[templates/pathway-da-score-lollipop|代谢类别差异丰度得分棒棒糖图]]
- [[templates/metabolomics-vip-volcano|代谢组 VIP 与显著性双阈值火山图]]
- [[templates/consensus-cluster-matrix-heatmap|共识聚类矩阵分块热图]]
- [[templates/consensus-cdf-curve|共识聚类经验CDF曲线图]]
- [[templates/gmm-cluster-auc-rank-ribbon|单簇模型AUC逆序排名丝带与密度图]]
- [[templates/scrna-qc-multi-violin|单细胞多指标QC小提琴联图]]
- [[templates/ora-richfactor-dotplot|单队列通路富集因子气泡点图]]
- [[templates/irgsea-rra-tile-heatmap|多方法 RRA 双向显著性矩形热图]]
- [[templates/density-gradient-ridgeline|多组连续梯度山脊图]]
- [[templates/multiset-ellipse-venn|多集合交集维恩图]]
- [[templates/metabolite-class-annotated-heatmap|差异代谢物大类分块与引线聚类热图]]
- [[templates/pvalue-gradient-bubble-volcano|显著性渐变气泡差异火山图]]
- [[templates/mfuzz-fuzzy-cluster-trends|模糊聚类时序表达趋势折线网格图]]
- [[templates/dl-epoch-loss-accuracy-curves|深度学习损失与准确率双联学习曲线图]]
- [[templates/split-diagonal-cor-pval-heatmap|相关系数与检验概率分格热图]]
- [[templates/cellchat-signaling-role-heatmap|细胞通讯发出与接收信号角色双联热图]]
- [[templates/pcoa-ellipse-marginal-box|降维排序分布椭圆与边际箱线图]]
- [[templates/rf-oob-error-convergence|随机森林OOB与类别误差收敛曲线图]]
- [[templates/rf-feature-importance-spectrum|高维特征重要性升序全谱条图]]

### ready

- [[templates/ml-111-combo-auc-heatmap|111 种机器学习组合多队列 AUC 热图与均值条形图]]
- [[templates/monocle2-ddrtree-pseudotime-ridges|DDRTree 拟时序分支轨迹与亚群密度山脊组合图]]
- [[templates/deg-rank-waterfall-ribbon|DEG排序渐变瀑布丝带图]]
- [[templates/diffusionmap-loess-bifurcation-trajectory|DiffusionMap 单双联拟时序与分岔平滑轨迹图]]
- [[templates/gam-pseudotime-gene-curves|GAM 拟时序多基因平滑预测曲线分面图]]
- [[templates/nmf-metaprogram-sensitivity|GeneNMF 共识元程序数量（nMP）多指标敏感性趋势图]]
- [[templates/visium-he-aspectfit-spatial-panel|H&E 病理等比留白与空转共高点/解卷积联展面板]]
- [[templates/libra-deltapct-volcano|Libra双向DeltaPct火山图]]
- [[templates/monocle3-umap-pseudotime|Monocle3 UMAP 连续 PiYG 拟时序映射图]]
- [[templates/sctour-velocity-stream-scatter|RNA速率网格流场与潜空间拟时序散点图]]
- [[templates/shap-importance-bar|SHAP 条形图（含环形 inset）]]
- [[templates/shap-radial-bar|SHAP 环形贡献图]]
- [[templates/shap-beeswarm|SHAP 蜂群图]]
- [[templates/spatial-nn-kde-overlap|Visium 空间跨点最近邻共同带宽 KDE 重叠密度曲线图]]
- [[templates/visium-compact-card-paired-box|Visium空间卡片配对窄竖箱线图]]
- [[templates/coexpr-sphere-network|hdWGCNA 共表达模块球体网络图]]
- [[templates/rmda-dual-axis-dca|rmda双底轴临床决策曲线]]
- [[templates/stacked-cox-phhatch-roe-heatmap|三段纵向对齐 Cox 生存 PH 斜线与双层 Ro/e 热图]]
- [[templates/ggtern-gradient-spatial-ternary|三色渐变背景空间比例三元图]]
- [[templates/corrplot-hclust-box-leader-matrix|全对称 corrplot 层次聚类黑框与右侧引线相关矩阵图]]
- [[templates/circlize-quarterarc-multitrack-roe|共尺多轨90度circlize富集环图]]
- [[templates/coexpr-module-enrich-bars|共表达模块功能富集分面条图]]
- [[templates/notched-box-violin-jitter|凹口箱线小提琴与黑框抖动散点对比图]] — 直接复用 FigureYa162boxViolin 原生 ggplot2 组合层适配的单图模板：同图保留全小提琴（黑轮廓 0.8、填色 alpha 0.4）、凹口箱线与中位线（notch=TRUE、alpha 0.7）、固定种子黑框抖动散点（shape=21）及可选分离式预计算 P 值文字/多组比较括号，兼容 2 组金蓝与多组原配色，零内联统计检验并防旧统计沿用。
- [[templates/docking-3d-2d-panel|分子对接三维口袋与二维互作组合图]]
- [[templates/grouped-spearman-lm-scatter|分组Spearman回归散点图]]
- [[templates/seurat-faceted-multibox-dotplot|分面独立多框标志基因气泡点图（Seurat风格+谱系色条）]]
- [[templates/ml-decile-calibration-curve|十分位校准曲线+左上框图例]]
- [[templates/split-half-violin-raincloud-box|半小提琴嵌白箱线雨云对比图]]
- [[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]
- [[templates/ml-single-roc-bootstrap-ci|单模型pROC+Bootstrap置信带]]
- [[templates/scdist-perturbation-ci-forest|单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）]]
- [[templates/infercnv-chromosome-heatmap|单细胞全染色体拷贝数变异（inferCNV）分裂热图]]
- [[templates/scrna-celltype-umap|单细胞细胞类型 UMAP（铁律7金标版）]]
- [[templates/cellchat-single-prgn-bottomleft-bubble|单队列 PRGn 黑描边 CellChat 气泡图（左下双列同源尺寸）]]
- [[templates/irgsea-bidirectional-rra-bubble|双向多亚群通路富集气泡图（含左聚类树与未检叉号标记）]]
- [[templates/scdist-perturbation-diverging-bar|双向条件扰动基因贡献水平条形图（scDist风格）]]
- [[templates/dual-strip-lr-arrow-dotplot|双条带配受体表达点图与定向配对连线图]]
- [[templates/km-paired-topbox-survminer|双栏顶框分层KM生存曲线]]
- [[templates/dual-scale-pathway-comp-heatmap|双色阶 M1/M2 与 CancerSEA 通路热图对齐组织/样本/计数条]]
- [[templates/concentric-funnel-ml-upset|同心漏斗+ML特征UpSet图]]
- [[templates/ml-threshold-tradeoff-facets|四指标阈值权衡白框分面图]]
- [[templates/kegg-ora-multicluster-dotmatrix|多亚群 KEGG-ORA 通路气泡矩阵图]]
- [[templates/scmetabolism-multidot-ribbon-lollipop|多亚群代谢通路活性横向灰带多点棒棒糖图]]
- [[templates/kegg-ora-faceted-burgundy-bars|多亚群分面酒红水平 KEGG-ORA 富集条图]]
- [[templates/multi-cluster-strip-volcano|多亚群并列条带全基因组火山图]]
- [[templates/visium-multichannel-coexpr-slimbar-grid|多切片多通道空转共表达等框网格与纤细纵色条图]]
- [[templates/multivar-lm-adjusted-forest|多变量线性回归Beta与FDR森林图]]
- [[templates/column-split-zscore-pathway-heatmap|多块列拆分功能基因与 PROGENy 通路 Z-score 热图]]
- [[templates/split-condition-umap|多条件分面共享图例 UMAP（铁律7金标版）]]
- [[templates/ml-multimodel-pr-curve|多模型PR曲线+精确AUPRC]]
- [[templates/ml-multimodel-roc-panel|多模型ROC+下三角阶梯AUC]]
- [[templates/cancersea-multitrack-oncoplot|多轨对齐 TCGA 突变瀑布图+CancerSEA ssGSEA 热图+临床色带]]
- [[templates/gseavis-multigrid-running-es|多通路运行富集曲线网格图（GseaVis条码红蓝带）]]
- [[templates/multichannel-score-blend-embedding|多通道极性得分混溶降维散点与紧凑纵色条图]]
- [[templates/pred-density-scatter|密度散点与边缘分布]]
- [[templates/split-half-violin-pointrange|左右真拼合半小提琴与偏置点须双条件对比图（纯画布）]]
- [[templates/irgsea-activated-upset|左彩色集合条与斑马点阵多集合交集 UpSet 图（irGSEA风格）]]
- [[templates/batch-umap-ratio-patient-prop-panel|批次 UMAP 与组织占比柱及患者级比例箱线组合图]]
- [[templates/outlier-free-classic-grouped-boxplot|无外框去离群点经典轴多特征分组箱线图（纯画布）]]
- [[templates/borderless-violin-pointrange|无描边纯色小提琴与内嵌点须均值标准差图（顶标注中位数）]]
- [[templates/unrooted-transcriptomic-tree-hull|无根转录组相似树与谱系包络图]]
- [[templates/scrna-feature-umap-grid|标志基因表达 UMAP 网格（铁律7金标版）]]
- [[templates/functional-grouped-physical-cell-heatmap|物理锁格功能分组基因表达热图]]
- [[templates/feature-umap-contrast-grid|独立色条异量纲特征 UMAP 网格（铁律7金标版）]]
- [[templates/visium-multislice-uniform-square-grid|白底多切片等大正方框空转特征与解卷积网格图]]
- [[templates/discrete-1dkde-quantile-band|离散分列1D-KDE分位带图]]
- [[templates/spatial-perturbation-comm-dualslice|空间反事实扰动双切片热点与细胞间通讯重塑三联图]]
- [[templates/resampling-metric-box|箱线、散点与均值]]
- [[templates/ml-thick-gap-confusion-card|粗白缝4色混淆矩阵+7指标卡]]
- [[templates/black-canvas-kde-umap-density|纯黑底2D-KDE等高线UMAP密度网格]]
- [[templates/spatial-black-canvas-hotspot|纯黑底高对比空间转录组活性热点图（单特征/多通路）]]
- [[templates/cell-prop-flow-bar|细胞比例堆叠流带图]]
- [[templates/cellchat-circos-multi|细胞通讯多轨环形图（配受体互作+表达热图+柱状轨）]]
- [[templates/cellphonedb-marginal-bar-heatmap|细胞通讯成对互作计数热图与边缘总计柱图]]
- [[templates/cellchat-zero-collision-circle|细胞通讯零碰撞定向圆环网络图（计数与权重双模式）]]
- [[templates/seurat-classic-openaxis-dotplot|经典开放 L 轴 Seurat 标志基因气泡点图]]
- [[templates/classic-grouped-boxplot-outliers-bh|经典开放轴留离群点与预计算 BH 星号分组箱线图]]
- [[templates/perturbation-fate-vector-triptych|虚拟扰动发育流场与内积命运偏移三联图]]
- [[templates/perturbation-benchmark-systema-heatmap|虚拟细胞扰动模型去偏移综合评测热图与基线红线图]]
- [[templates/beeswarm-median-iqr-brackets|蜂群散点+中位IQR与P括号]]
- [[templates/aligned-table-arrow-forest|表图锁行截断箭头森林图]]
- [[templates/cellchat-dual-cohort-highlight-bubble|跨双队列配受体通讯概率对比气泡图（支持双色标高亮）]]
- [[templates/virtual-ko-gene-rank-lollipop|野生型虚拟敲除受扰动基因排序棒棒糖与FDR双联图]]
- [[templates/stacked-zero-gap-multi-method-violin|零间距多算法纵向堆叠纯色小提琴图（VlnPlot堆叠风格）]]
- [[templates/roe-centered-colorbar-heatmap|顶居中色条 Ro/e 与有符号 Z-score 富集矩阵热图]]
- [[templates/ml-prob-threshold-boxplot|预测概率空心箱线+冻结阈值]]
- [[templates/cellchat-dense-fanspread-circle|高密度全 TME 定向 CellChat 分层扇形箭头零碰撞环形网络图]]

### archived


## 分析家族

### ready

- [[methods/bulk-expression-preprocessing|Bulk 转录组表达定量、探针重注释与批次校正]] — 完成 Bulk RNA-seq 原始 Counts 向 TPM/FPKM 的标化换算、芯片探针向 Gene Symbol/lncRNA 的重注释、子集表达矩阵提取与多队列 limma/ComBat 批次效应校正；已内置原生 R `limma::removeBatchEffect` 可执行实现并在真实 TCGA-PAAD 队列验证。
- [[methods/depmap-ceres-target-screen|DepMap CERES 依赖性与临床表达联合靶点筛选]] — 联合临床肿瘤表达-表型相关性与 DepMap 细胞系 CERES 基因依赖-表型相关性，交叉可成药基因清单筛选候选治疗靶点；输出双侧 Pearson p 值、BH FDR、有效样本/基因计数与体外依赖性边界说明。
- [[methods/protein-ligand-docking|RDKit/Meeko 三维配体准备与确定性 Vina 分子对接]] — 对接前严格校验受体、非空配体表、合法 SMILES、三维非平面构象、正尺寸对接盒与显式随机种子；用 RDKit ETKDGv3 加 MMFF/UFF 生成三维构象、Meeko 写 PDBQT，并以固定 seed、CPU=1 的 AutoDock Vina 输出构象、打分、几何互作摘要和参数收据。
- [[methods/rna-velocity|RNA 速度与细胞速率向量场分析]] — 推断单细胞转录动态方向与细胞速率向量场：支持基于 spliced/unspliced 剪接动力学的 scVelo，以及无需内含子计数的 VECTOR（PCA 分位数极化 + UMAP 网格方向流场）和 scTour（PyTorch VAE + Neural ODE 潜空间细胞速率向量场），后者两套原生实现已在真实 PDAC 切片实跑验证。
- [[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]] — 面向临床二分类结局（如淋巴结转移 pN1 vs pN0）执行患者级零交集分层划分、折内独立标准化与向量化 Rao 稳定性特征筛选、多算法组合嵌套交叉验证选型、固定方向 pROC 评估（levels=c(0,1), direction="<" 杜绝 AUC 翻转）及折外冻结 Youden 阈值泛化验证（含患者级 Bootstrap 95% CI）。
- [[methods/coexpression-ppi-network|共表达网络（WGCNA）与分子互作网络分析]] — 基于标准化表达谱构建基因共表达网络（Spearman/WGCNA）识别核心枢纽基因 1-hop 邻域与性状关联模块，并结合 STRING/PPI 证据挖掘候选生物标志物集合；已封装 Python Spearman/Hub 实现与 R hdWGCNA 单细胞 metacell 网络实现，二者数据粒度不可互换。
- [[methods/prnet-chemical-perturbation|分子指纹与细胞上下文化学扰动响应预测（PRnet）]] — 调用官方 Perturbation-Response-Prediction/PRnet 原生扰动生成网络（PGM + RDKit Morgan FCFP4 剂量加权指纹编码），在配对对照细胞上下文中以高斯负对数似然训练并预测未见小分子与剂量组合的转录组响应，输出标准 perturbation-response-profile-table。
- [[methods/regvelo-grn-knockout|剪接动力学与调控网络联合虚拟敲除（RegVelo）]] — 调用原生 RegVelo 1.0.0（PyTorch CUDA + scVelo）将剪接动力学（spliced/unspliced）神经常微分方程与先验 TF-target 调控矩阵耦合，执行计算机内 TF 调控权重清零模拟（in_silico_block_simulation）并投影至二维扰动速度场与潜时间偏移，输出标准 perturbation-vector-field-table。
- [[methods/gears-perturbation-prediction|单基因与组合扰动转录组图神经网络预测（GEARS）]] — 调用原生 cell-gears（PyTorch Geometric CUDA）双图神经网络（基因共表达图 + Gene Ontology 生物学知识图），基于 Perturb-seq 单细胞扰动数据预测未见单基因与双基因组合扰动表达谱及相对加性模型的遗传互作（GI）协同分数，输出标准 perturbation-response-profile-table。
- [[methods/batch-integration|单细胞批次整合]] — 在保留生物学差异的前提下对齐多样本/跨数据集技术批次，内置 Seurat 锚点整合、SCP Harmony 封装与原生 R harmony::RunHarmony 独立可执行实现（3 套已验证 R 实现）。
- [[methods/cell-clustering|单细胞聚类分析]] — 在低维嵌入上构建邻居图并划分 cluster；cluster 是分析单位，不是细胞类型。
- [[methods/cell-quality-control|单细胞质量控制]] — 按显式阈值计算逐细胞 UMI、基因数与线粒体/核糖体比例以标记 Pass/Fail（SCP RunCellQC），并内置原生 R ROGUE 转录组熵模型定量单细胞聚簇纯度与亚群异质性（2 套已验证 R 实现）。
- [[methods/dimensionality-reduction|单细胞降维分析]] — 在标准化/缩放后的表达上计算 PCA 与 UMAP，为聚类、可视化和轨迹提供低维表示。
- [[methods/reference-mapping|参考图谱映射]] — 把查询细胞映射到参考标签并返回预测分数；Seurat 标签转移已验证，UMAP 投影分支未通过。
- [[methods/doublet-detection|双细胞检测]] — 按样本识别双细胞；scDblFinder 分支在批准公开用例与直接 scDblFinder 结果一致（非全量 SCP 等价），DoubletFinder 等其他分支未运行。
- [[methods/scgen-perturbation-extrapolation|变分自编码器潜空间向量算术跨细胞类型扰动预测（scGen）]] — 调用原生 scgen 2.1.1（scvi-tools + PyTorch CUDA）训练变分自编码器，严格留出目标细胞类型受扰动细胞防止泄漏，在潜空间执行跨细胞类型向量算术（z_pred = z_ctrl + delta_pert）外推未见细胞类型的刺激响应表达谱，输出标准 perturbation-response-profile-table。
- [[methods/regression-resampling-evaluation|回归模型的重采样评估与折外预测]] — 汇总已有折外回归预测，计算逐折 RMSE/MAE/R2/r；不训练模型、不生成重采样。
- [[methods/shap-explanation|基于 SHAP 的模型解释]] — 对既定模型输出作 SHAP 归因并输出汇总/逐样本贡献表；另提供 R LIME 局部线性解释分支，其系数不是 SHAP 值。各分支不训练、不划分数据。
- [[methods/genomic-epigenomic-landscape|基因组突变、CNV 与表观遗传图谱]] — 涵盖体细胞突变景观（oncoplot / TMB / TiTv / 共现互斥 / COSMIC 突变签名）、拷贝数变异（GISTIC CNV / 单细胞 infercnvpy TotalCNV）、DNA 甲基化年龄/差异及 ChIP-seq/bigWig 信号轨迹分析；已内置原生 Python `infercnvpy` 单细胞拷贝数负荷可执行实现。
- [[methods/gene-set-scoring|基因集与通路签名打分]] — 覆盖单细胞与 Bulk 通路签名打分（AddModuleScore / AUCell / GSVA）、14 通路活性推断（PROGENy）、DoRothEA + VIPER 转录因子调控子与虚拟蛋白活性推断（Virtual Inference of Protein-activity）、scMetabolism + VISION 代谢通路打分，以及 scFEA PyTorch 图神经网络单细胞代谢通量与化学计量平衡动力学模拟（8 套已验证原生 R/Python 实现）。
- [[methods/gene-set-enrichment|基因集富集分析]] — 同时支持过代表检验（clusterProfiler ORA）与排序基因集富集分析（原生 R fgseaMultilevel + msigdbr 及 Python 预排序 GSEA），覆盖 GO、KEGG 与 Hallmark 基因集（3 套已验证 R/Python 实现）。
- [[methods/admet-druglikeness-filter|小分子 ADMET 药物相似性与结构警示过滤]] — 用 RDKit 计算小分子 MW、cLogP、HBD、HBA、TPSA、可旋转键、Lipinski 违例数与 QED，并用 FilterCatalog 标注 PAINS/Brenk 结构警示；文献复刻模式保留全部药物透明披露，原创虚拟筛选模式可按预设阈值过滤并输出漏斗计数。
- [[methods/differential-expression|差异表达分析]] — 在明确对比组之间检验单细胞与 Bulk 表达差异：覆盖单细胞 Wilcoxon 秩和检验（Seurat/SCP）、Bulk 原始计数负二项模型（DESeq2）与经验贝叶斯线性模型（原生 R limma::eBayes）（3 套已验证 R 实现）。
- [[methods/trajectory-inference|拟时序与轨迹推断]] — 在低维嵌入或潜空间推断单细胞分化轨迹、分支拟时序与发育潜能：涵盖 Slingshot、Monocle2/3、destiny DiffusionMap 扩散拟时序（DPT）、CytoTRACE2 干性/发育潜能评分，以及 scTour PyTorch VAE + Neural ODE 无根拟时序与细胞速率向量场（8 套已验证 R/Python 实现）。
- [[methods/dynamic-feature-analysis|拟时序动态特征分析]] — 沿 pseudotime 拟合每个特征的平滑趋势，输出变化显著性、解释度和峰/谷时间；另对显式有序时间/条件 profile 提供 Mfuzz 模糊 c-means 动态聚类与隶属度导出。
- [[methods/dbdiffusion-cfg-perturbation|无分类器引导潜空间扩散与预测赋能去偏扰动预测（dbDiffusion）]] — 调用官方 ergan-shang/dbDiffusion 原生潜空间 VAE 与无分类器引导扩散 U-Net（Cell_Unet_classifier_free + SpacedDiffusion），结合严格仅限训练集的预测赋能推理（PPI）去偏校正器外推未见扰动单细胞表达谱，输出标准 perturbation-response-profile-table。
- [[methods/cellflow-ot-perturbation|最优传输流匹配单细胞扰动分布生成（CellFlow）]] — 在 WSL2 Ubuntu CUDA 12.6 上调用原生 Theis Lab cellflow-tools（JAX 0.12.1 + OTT-JAX 0.6.0）最优传输流匹配模型（CellFlow solver='otfm'），在严格仅限训练集拟合的 PCA 空间将对照分布连续传输至未见扰动分布并反投影回基因空间，输出标准 perturbation-response-profile-table。
- [[methods/perturbnet-cinn-perturbation|条件可逆神经网络化学扰动分布生成（PerturbNet）]] — 联合原生 PerturbNet 0.0.3 条件可逆流网络（ConditionalFlatCouplingFlow cINN + NLL）与 scvi-tools 单细胞计数 VAE 及 RDKit 分子指纹编码，在 CUDA 上将未见小分子结构映射为单细胞表达分布，输出标准 perturbation-response-profile-table。
- [[methods/squidiff-diffusion-trajectory|条件扩散潜空间单细胞轨迹插值与流场偏移（Squidiff）]] — 调用原生 Squidiff 1.0.8（PyTorch CUDA）语义编码器条件扩散模型与 DDIM 采样，在语义潜空间沿起点至目标态方向连续插值生成反事实状态并投影至共享二维参考流形，输出标准 perturbation-vector-field-table。
- [[methods/survival-prognosis-analysis|生存分析与临床预后建模]] — 面向单队列与多队列临床随访数据开展 Kaplan-Meier 生存分层（median/quartile/maxstat 最佳切点）、单/多因素 Cox 比例风险回归以及 meta::metagen 多队列随机效应 HR Meta 合并森林图分析（2 套已验证 R 实现）。
- [[methods/celcomen-spatial-counterfactual|空间微环境因果图神经网络反事实扰动（Celcomen）]] — 调用原生 celcomen 0.0.2（PyTorch Geometric CUDA）因果空间图神经网络（GCNConv 细胞间基因互作 + Linear 细胞内调控与平均场配分函数 MFT），并通过 simcomen 模拟局部空间基因敲除反事实响应及邻域配受体通讯重塑与空间置换 BH-FDR，输出标准 spatial-perturbation-comm-table。
- [[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]] — 面向 10x Visium 空间转录组与 CyCIF 空间蛋白组，涵盖空间邻域组成（RCN/Spatial LDA）、最近邻置换共现/排斥检验、空间滞后肿瘤群落（TCC）、Visium 多通道签名共定位，以及原生 spacexr::RCTD 空间细胞反卷积、mistyR 多视图空间依赖建模、RcppML::nmf 空间微生态因子分解与 6-NN 六边形异型连接度 CellDegree（9 套已验证 R/Python 实现）。
- [[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]] — 统计各样本或临床分组的细胞亚群计数、相对占比、Ro/e 组织偏好与样本级比例差异检验；严格区分描述性细胞汇总与以样本为独立单位的成分统计推断，并通过显式渲染桥接对接 10 类组成/流向模板。
- [[methods/cell-type-annotation|细胞类型注释]] — 综合参考标签映射（SingleR）、CyCIF 多重蛋白表型聚类（scimap GMM）与泛癌预训练监督学习恶性/正常上皮判别（scMalignantFinder），为单细胞分配细胞类型与恶性状态（3 套已验证 R/Python 实现）。
- [[methods/cell-cell-communication|细胞通讯与配受体网络分析]] — 基于已注释单细胞或空间转录组推断细胞亚群间配体-受体互作概率、信号通路层级强度及发送/接收角色；已封装原生 R CellChat 2.2 通讯网络与 Python CellPhoneDB 风格置换检验互作推断（3 套已验证 R/Python 实现）。
- [[methods/state-transition-perturbation|细胞集 Transformer 扰动状态转移预测（STATE）]] — 调用官方 Arc Institute arc-state 0.11.3 原生状态转移细胞集 Transformer（StateTransitionPerturbationModel）与 geomloss 能量距离（Energy OT）分布损失，在 RTX 3080 Ti 12 GB CUDA 上对基线细胞集执行集合级扰动分布转移预测，输出标准 perturbation-response-profile-table。
- [[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]] — 基于 Bulk 转录组表达谱结合单细胞参考图谱（BayesPrism 贝叶斯 in silico 反卷积）及 CIBERSORT/ssGSEA/ESTIMATE 等策略定量肿瘤微环境细胞浸润丰度，并关联分子分型与临床预后；已内置原生 R BayesPrism 可执行实现并在真实 TCGA-PAAD 队列验证。
- [[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]] — 基于体外细胞系药敏特征库（GDSC/CTRP/PRISM）、Bulk 队列 pRRophetic 岭回归药敏预测、单细胞药敏重定位模拟（beyondcell PSc）及 DepMap CRISPR 基因依赖性验证预测细胞亚群与分子分型的治疗脆弱性；已内置原生 R beyondcell 单细胞与 pRRophetic Bulk CTRP 两条可执行实现。
- [[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]] — 在经典 ctrl_mean 与 Systema 去系统偏移（全扰动质心 perturbation centroid）双坐标系下，用 6 维指标（Pearson Δ、Top20 DE MSE/方向一致率、Energy Distance/RBF-MMD、cell-eval-aligned PDS/DE-F1 重实现）评测虚拟细胞扰动预测模型，并强制同表运行 ctrl_mean、留一法（leave-one-out）pert_mean 与 linear_additive 简单基线计算净提升 baseline_delta。
- [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]] — 面向 Bulk 转录组、单细胞与多组学矩阵执行无监督分层聚类、共识聚类（ConsensusClusterPlus / MOVICS 等分子分型）、多供体 GeneNMF 瘤内共识元程序分解（含 SVD 矩阵秩预检与 UCell 活性评分）、PCA/PCoA/描述性距离分解，以及严格区别于无监督分型的二分类 ropls OPLS-DA 监督排序与 VIP 导出。
- [[methods/celloracle-tf-knockout|转录因子虚拟敲除信号传播流场（CellOracle）]] — 调用原生 CellOracle 0.20.0 在单细胞转录组与基础 TF-target 调控网络上拟合细胞群特异 Ridge/Bagging GRN，执行多步线性信号传播（simulate_shift）并将转移概率投影至二维分化流场及拟时序梯度内积（Perturbation Score），输出标准 perturbation-vector-field-table。
- [[methods/sctenifoldknk-virtual-knockout|野生型单细胞调控网络虚拟敲除（scTenifoldKnk）]] — 仅基于野生型单细胞计数矩阵，调用原生 R 包 scTenifoldKnk 2.0.0 构建多子采样主成分回归网络（PCNet）、CANDECOMP/PARAFAC 张量去噪、虚拟清零靶基因调控边并执行拉普拉斯流形对齐与卡方检验，输出标准 virtual-ko-gene-rank-table。
- [[methods/genki-vgae-knockout|野生型变分图自编码器虚拟敲除（GenKI）]] — 仅基于野生型 scRNA-seq 数据，调用原生 GenKI 在 pcNet 调控图上训练 PyTorch Geometric 变分图自编码器（VGAE），虚拟移除靶基因节点调控边并比较 WT vs KO 潜空间高斯分布 KL 散度与置换零分布，输出标准 virtual-ko-gene-rank-table。
- [[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]] — 提供多集合交集定量（Venn / UpSet）、多变量两两相关性与距离检验、组间分布假设检验（Wilcoxon / Kruskal-Wallis / PERMANOVA）及探索性降维排序（PCA / PCoA）的通用分析规范与模板桥接。

## 组合流程

### ready

- [[methods/paper-2025-sun-hcc-cacnb1-workflow|HCC-CACNB1 代谢障碍分型与靶向重定位复刻流程]] — 文献《Identification of CACNB1 protein as an actionable therapeutic target for hepatocellular carcinoma via metabolic dysfunction analysis in liver diseases》全量生信与计算药物重定位复刻组合流程（Fig. 1–10 共 95 个计算面板 + 1 个剥离示意图 Fig. 2A；已剔除湿实验，含双份源码存档与 4 项 Phase 1 药敏/CADD 落地方法）。
- [[methods/paper-2026-cai-brca-stromal-workflow|乳腺癌单细胞与空转基质图谱复刻流程]] — 文献《Integration of single-cell and spatial t》纯生信方法拆解与复刻组合流程（已剔除湿实验，含正文-附加材料映射与双份代码存档）。
- [[methods/asthma-lactylation-workflow|乳酸化与代谢研究分析流程]] — 保留来源步骤、参数与分组差异的研究流程；共同分析引用现有家族，所有来源分支未重跑。
- [[methods/uc-ptm-workflow|修饰分型与模型分析流程]] — 保留来源步骤、参数与分组差异的研究流程；共同分析引用现有家族，所有来源分支未重跑。
- [[methods/scrna-preprocess-doublet-qc-harmony|单细胞预处理、批次校正与聚类]] — 青光眼课题的预处理、QC、双细胞与 Harmony 组合流程记录；单步方法见对应家族。
- [[methods/paper-2026-wang-arthritis-cnbp-workflow|泛关节炎外周血-滑膜CNBP+髓系与空间免疫互作复刻]] — 文献《Single-cell and spatial profiling of per》纯生信方法拆解与复刻组合流程（已剔除湿实验，含正文-附加材料映射与双份代码存档）。
- [[methods/ptc-spp1-tam-multiomics-ml-workflow|甲状腺乳头状癌 SPP1+ TAM 多组学与111组合ML预测流程]] — 文献《AI-driven multi-omics identifies SPP1⁺ tumor-associated macrophages as a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer》（Sun et al., npj Precision Oncology 2026;10:452, PMID 43064763, PMC13788201）全原生 R/Python 多组学与防泄漏 111 组合机器学习复刻流程，覆盖 12 张计算主附图（92 原子 Panel + 17 诚实排除面板，Fig. 6A–D 另于 workflow.exclusions 排除）、18 份分析脚本（27 唯一 1:1 步骤）、37 套铁律 7 gold 模板及 12 份分层披露说明。
- [[methods/uc-spatial-workflows|空间转录组分支与推断边界]] — 区分原空间探索、整理版主线、历史 CellTrek/伪超分辨与 RCTD+CellChat 最终来源及其后处理，保留算法替代的真实含义。

## 技术资料

### ready

- [[methods/asthma-lactylation-source-catalog|乳酸化研究脚本来源索引]] — 159 份研究代码、154 个不同字节版本的来源及去重索引；只编译知识，未运行。
- [[methods/uc-ptm-source-catalog|修饰研究脚本来源索引]] — 132 份研究代码、90 个不同字节版本的来源及去重索引；只编译知识，未运行。
- [[methods/scrna-marker-annotation|单细胞标记基因注释与聚类检查]] — 青光眼 scRNA 课题的 marker 注释与聚类检查实现记录；分析问题见细胞类型注释与聚类家族。
- [[methods/scrna-pathway-signature-ensemble|单细胞通路签名打分与组间比较]] — 青光眼课题的通路签名打分与组间比较实现记录；五种分数相加是课题特定组合，不是通用标准。

### archived

- [[methods/local-omics-analysis-guide|组学课题方法去重与选择（已归档摘要）]] — 原本地课题 SHA-256 冗余脚本已移至 pending-curation 归档；请直接使用规范方法家族与步进决策树。
- [[methods/local-omics-visualization-guide|课题绘图依赖与自定义改造（已归档摘要）]] — 原本地课题依赖绘图脚本已移至 pending-curation 归档；请直接使用 L2 可视化模板与 Template Studio。

## 待分类方法

## 来源

- [[sources/figureya|FigureYa 生物医学可视化开源仓库（FigureYa162boxViolin 单目录摘录）]] — 上游开源仓库 ying-ge/FigureYa 在固定提交 8d7a02c7d004 的最小来源登记；本次仅单目录按需核验 FigureYa162boxViolin 的原生 ggplot2 凹口箱线+小提琴+黑框抖动散点绘图代码、双组金蓝/多组原配色、classic 轴、两份 PDF 与两份示例 CSV，未整库抓取且未执行上游装包脚本。
- [[sources/ks-wechat|单细胞与顶刊多轨可视化代码库 (KS-account-codes)]] — 收录自开源可视化仓库 (KS-account-codes) 的单细胞及生信多轨环形可视化代码与复现模版。

## 接口

- [[interfaces/bulk-raw-integer-counts|Bulk 原始整数基因计数]]
- [[interfaces/bulk-cell-abundance-table|Bulk 逐样本细胞亚群丰度]]
- [[interfaces/gmm-model-auc-cluster-table|GMM候选模型组合AUC聚类坐标表]]
- [[interfaces/gmm-cluster-ellipses-table|GMM拟合簇均值与协方差椭圆参数表]]
- [[interfaces/nmf-k-sensitivity-metrics|GeneNMF 元程序数量（nMP）多指标敏感性评估表]]
- [[interfaces/lime-local-explanation-table|LIME单样本局部线性解释权重表]]
- [[interfaces/shap-summary|SHAP 特征贡献汇总表]]
- [[interfaces/shap-samples|SHAP 逐样本值表]]
- [[interfaces/shap-local-case-table|SHAP单样本局部特征贡献分解表]]
- [[interfaces/shap-dependence-long-table|SHAP逐样本实测特征值与贡献长表]]
- [[interfaces/render-umap-groups|UMAP 坐标与分组表]]
- [[interfaces/render-umap-feature-long|UMAP 坐标与特征长表]]
- [[interfaces/wgcna-module-kme-table|WGCNA模块基因kME连通性与Hub排序表]]
- [[interfaces/wgcna-softpower-table|WGCNA软阈值功率扫描诊断表]]
- [[interfaces/bulk-de-table|bulk 差异表达结果表]]
- [[interfaces/survival-time-event-group|个体随访生存表]]
- [[interfaces/model-prediction-shap|临床模型预测风险与 SHAP 贡献表]]
- [[interfaces/binary-ml-predictions|二分类机器学习逐样本预测与预计算评估曲线表]]
- [[interfaces/subgroup-effect-table|亚组效应量汇总表]]
- [[interfaces/metabolite-vip-de-table|代谢组 VIP 与单变量差异汇总表]]
- [[interfaces/pathway-da-score-table|代谢通路与类别差异丰度得分汇总表]]
- [[interfaces/consensus-cdf-table|共识聚类CDF曲线表]]
- [[interfaces/docking-affinity-poses|分子对接亲和能与构象互作汇总表]]
- [[interfaces/render-category-points|分组数值与显式抖动表]]
- [[interfaces/render-group-heatmap|分组热图长表]]
- [[interfaces/render-grouped-values|分组细胞级数值表]]
- [[interfaces/slice-group-stats|切片与分面预计算统计注记表]]
- [[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]]
- [[interfaces/group-continuous-values|单因素分组连续观测数值表]]
- [[interfaces/cluster-model-auc-rank-table|单簇候选模型AUC逆序排名表]]
- [[interfaces/cnv-chromosome-matrix|单细胞全染色体拷贝数变异（CNV）窗口矩阵长表]]
- [[interfaces/scrna-raw-integer-counts|单细胞参考整数基因计数]]
- [[interfaces/scrna-qc-metrics-table|单细胞多指标质量控制元数据表]]
- [[interfaces/protein-structure-pocket|受体结构清洗与对接口袋参数表]]
- [[interfaces/regression-fold-metrics|回归模型逐折评估指标表]]
- [[interfaces/regression-predictions|回归模型逐样本验证预测表]]
- [[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]]
- [[interfaces/pathway-diff-table|多亚群通路活性差异统计表]]
- [[interfaces/spatial-spot-feature-table|多切片空转Spot坐标与特征长表]]
- [[interfaces/linear-regression-forest-table|多变量线性回归 Beta 效应量森林表]]
- [[interfaces/irgsea-rra-summary-table|多方法 RRA 双向通路显著性汇总表]]
- [[interfaces/candidate-biomarker-list|多算法筛选候选特征基因表]]
- [[interfaces/ml-multi-cohort-auc-matrix|多算法组合跨队列 AUC 基准矩阵表]]
- [[interfaces/ligand-library-table|小分子配体库 ADMET 与三维构象表]]
- [[interfaces/deg-result-table|差异表达标准结果表]]
- [[interfaces/render-de-results|差异表达结果表]]
- [[interfaces/scrna-annotated-cells|已注释单细胞元数据与降维表]]
- [[interfaces/highlight-gene-sets|待标注基因与所属基因集]]
- [[interfaces/clinical-continuous-outcome-table|患者级连续临床结局与协变量表]]
- [[interfaces/perturbation-vector-field-table|扰动流场与细胞命运偏移表]]
- [[interfaces/pseudotime-trajectory-table|拟时序细胞坐标与分支动态基因表]]
- [[interfaces/bulk-expression-case-control-table|样本键对齐 Bulk 表达矩阵与二元病例对照表]]
- [[interfaces/ordination-scatter-table|样本降维排序坐标与全局检验表]]
- [[interfaces/fuzzy-cluster-centers-table|模糊聚类各簇质心曲线汇总表]]
- [[interfaces/fuzzy-cluster-trend-table|模糊聚类时序或状态标准化轨迹长表]]
- [[interfaces/dl-epoch-metrics-table|深度学习训练与验证轮次指标表]]
- [[interfaces/render-feature-heatmap|特征×细胞表达矩阵长表]]
- [[interfaces/render-correlation-heatmap|相似度矩阵长表]]
- [[interfaces/correlation-pvalue-matrix|相关系数与检验概率长表]]
- [[interfaces/spatial-perturbation-comm-table|空间微环境扰动与细胞通讯重塑表]]
- [[interfaces/spatial-nn-distance-table|空间转录组/蛋白组最近邻距离明细表]]
- [[interfaces/spatial-ternary-table|空间转录组三元组成表]]
- [[interfaces/cell-proportion-stats|细胞亚群比例与 Ro/e 偏好统计表]]
- [[interfaces/morphology-perturbation-table|细胞形态学虚拟扰动表]]
- [[interfaces/rna-velocity-embedding-table|细胞潜空间坐标与RNA速率向量表]]
- [[interfaces/render-dotplot-long|细胞类型 × 基因点图表]]
- [[interfaces/celltype-gene-expression|细胞类型×基因平均表达表]]
- [[interfaces/celltype-interaction-count-matrix|细胞类型成对互作计数矩阵长表]]
- [[interfaces/render-cell-proportions|细胞类型比例表]]
- [[interfaces/render-cell-metadata|细胞级分组元数据表]]
- [[interfaces/render-cell-linkage|细胞级多维流向长表]]
- [[interfaces/render-cell-feature-values|细胞级特征值长表]]
- [[interfaces/render-cell-membership|细胞级集合成员表]]
- [[interfaces/cellchat-signaling-role-table|细胞通讯通路发出与接收角色强度长表]]
- [[interfaces/cellchat-lr-table|细胞通讯配受体互作表]]
- [[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]
- [[interfaces/virtual-ko-gene-rank-table|虚拟敲除扰动基因排序表]]
- [[interfaces/perturbation-benchmark-score-table|虚拟细胞扰动模型基准评测表]]
- [[interfaces/cross-modal-translation-table|跨模态虚拟细胞映射与翻译表]]
- [[interfaces/gene-risk-glm-screen-table|逐基因二项式 GLM 风险筛查与 EPV/分离审计表]]
- [[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- [[interfaces/render-scatter-rgb|配对数值散点的预设颜色表]]
- [[interfaces/rf-oob-error-curve-table|随机森林OOB与类别误差随树数收敛表]]
- [[interfaces/render-group-summaries|预计算分组分布摘要表]]
- [[interfaces/render-box-summaries|预计算分组箱线与均值表]]
- [[interfaces/render-marginal-bars|预计算边缘分布条表]]
- [[interfaces/feature-importance-rank-table|高维模型特征重要性排序表]]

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
- [[chart-types/tree|tree]]
- [[chart-types/trend|trend]]
- [[chart-types/umap|umap]]
- [[chart-types/upset|upset]]
- [[chart-types/venn|venn]]
- [[chart-types/violin|violin]]
- [[chart-types/volcano|volcano]]
- [[chart-types/waterfall|waterfall]]
- [[chart-types/docking-interaction|分子对接三维口袋与二维互作图]]

## 版式

### pending_signoff


### pending_template


### ready


### archived

- [[layouts/2026-11-19-hdwgcna-network__fig01|hdWGCNA 共表达模块球体网络图]]
- [[layouts/2026-11-19-hdwgcna-network__fig02|hdWGCNA 模块 GO 富集分面条图]]
- [[layouts/2026-10-19-regression-stability__fig01-density-grid|六模型验证预测密度散点组图（整图存档）]]
- [[layouts/2026-10-19-regression-stability__fig03-density-panel|六模型验证预测：密度散点与边缘分布]]
- [[layouts/2026-08-17-shap-feature-mechanism__fig01-shap-a-f|双模型 SHAP 特征贡献组图]]
- [[layouts/2026-10-19-regression-stability__fig02-metric-boxplots|多模型 RMSE、R² 与 MAE 箱线组图（整图存档）]]
- [[layouts/2026-10-19-regression-stability__fig04-boxplot-panel|多模型逐折指标：箱线、散点与均值]]
- [[layouts/2026-10-22-glaucoma-scrna__fig04-cell-proportion-flow|细胞比例堆叠与流带（GSE251716）]]
