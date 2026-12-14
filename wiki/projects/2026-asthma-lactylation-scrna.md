---
type: project
slug: 2026-asthma-lactylation-scrna
title: 哮喘单细胞与 Bulk 多队列乳酸代谢相关基因集、共识分型与机器学习诊断挖掘
playbook: scrna-stepwise-playbook
status: active
templates:
- cellchat-signaling-role-heatmap
- irgsea-rra-tile-heatmap
- metabolite-class-annotated-heatmap
- metabolomics-vip-volcano
- mfuzz-fuzzy-cluster-trends
- oplsda-score-ellipse-plot
- ora-richfactor-dotplot
- pathway-da-score-lollipop
- pvalue-gradient-bubble-volcano
- dl-epoch-loss-accuracy-curves
- gmm-cluster-auc-rank-ribbon
- gmm-model-auc-cluster-scatter
- hdwgcna-module-kme-hubs
- lime-local-explanation-bars
- rf-feature-importance-spectrum
- rf-oob-error-convergence
- scrna-qc-multi-violin
- shap-feature-dependence-scatter
- shap-sample-force
- shap-sample-waterfall
- wgcna-soft-threshold-diagnostic
- shap-importance-bar
- shap-beeswarm
methods:
- cell-quality-control
- batch-integration
- cell-clustering
- cell-type-annotation
- gene-set-scoring
- coexpression-ppi-network
- molecular-subtyping-clustering
- differential-expression
- gene-set-enrichment
- bulk-expression-preprocessing
- binary-ml-benchmark
- shap-explanation
- set-intersection-and-group-stats
- cell-cell-communication
- trajectory-inference
- dynamic-feature-analysis
summary: 历史原创课题（来源键 asthma-lactylation）的只读证据核准与增量走线实录：基于公开单细胞 GSE193816 与多套公开 GEO 哮喘 Bulk 队列（GSE63142、GSE43696 及 4 套跨队列探索矩阵；来源存在已知受试者重叠），对账乳酸化转录代理打分、Mono/Mac hdWGCNA、单细胞代谢共识分型（MBC1/MBC2）、历史多算法 ML/GMM-LR 8 基因 LMBDs 签名、114 通路随机森林、CellChat 与气道上皮（AEC）Monocle2 拟时序及 RCC2 功能关联探索产物，诚实纠偏旧卡主张并严格区分历史产物、非独立工程回放与当前 Wiki 新加固实现。
---
# 哮喘单细胞与 Bulk 多队列乳酸代谢相关基因集、共识分型与机器学习诊断挖掘

- **所属决策树**：[[scenarios/scrna-stepwise-playbook|单细胞转录组步进决策树]] · [[scenarios/geneset-theme-playbook|特定修饰与主题基因集挖掘决策树]] · [[scenarios/sc-bulk-integration-playbook|单细胞 × Bulk 多组学联合决策树]]
- **课题来源账本与流程**：[[methods/asthma-lactylation-source-catalog|乳酸化研究脚本来源索引]]（登记范围内 159/159 份代码 / 154 唯一 SHA-256 核对一致）· [[methods/asthma-lactylation-workflow|乳酸化与代谢研究分析流程]]
- **模板归属诚实声明**：**未见原课题主图使用本知识库 2026 年新建 5 套 L2 绘图模板的证据**（原目录脚本直接调用 `SCpubr`、`ggplot2`、`gghalves`、`pheatmap`、`ComplexHeatmap`、`CellChat`、`SCP`、`pROC`、`shapviz`、`lime` 等原生绘图）。本卡的 `templates` 登记后续补齐与复用的资源，详见下文。原目录中的技术适配记录不证明原图使用了这些模板。
- **隐私、权属与排除边界**：仅整合基于公开 GEO 队列与通用分析方法的非敏感科学走线；原目录中的投稿正文/返修稿/评审材料、本地私有实验代谢组原始数据与商业检测表、湿实验图像、编排成图源文件及历史废弃/第三方代码目录均已严格排除在 Wiki 与 Git 之外，不复制任何私有输入输出、逐人映射或个人绝对路径。
- **公开队列与底层方法原始归属（仅说明原始队列/方法设计，不背书本项目结论）**：
  - 单细胞与 Bulk 公开队列：`GSE193816`（Alladina et al., PMID 37146132）、`GSE63142`（Modena et al., PMID 25338189）、`GSE43696`（Voraphani et al., PMID 24518246）、`GSE143303`（Sánchez-Ovando et al., PMID 34245071）、`GSE64913`（Singhania et al., PMID 28045928）、`GSE67472`（Christenson et al., PMID 25611785）、`GSE67940`（Li et al., PMID 26119467）。
  - 跨队列受试者重叠公开反证：Lee et al.（*Am J Respir Cell Mol Biol*, 2025;73(1):73, PMID 39700523）明载 `GSE63142` 与 `GSE43696` 存在受试者重叠，且 `GSE67472` 与 SARP 队列存在部分重叠；**本项目历史跨数据集比较及工程切片均不得宣称为“独立外部验证”或“零泄漏泛化证明”**。
  - 底层方法文献：`hdWGCNA`（Morabito et al., PMID 37426759）、`mclust`（Scrucca et al., PMID 27818791）、`ConsensusClusterPlus`（Wilkerson & Hayes, 2010）、`PERMANOVA`（Anderson, 2001）。

## 2026-12-14 补齐的通用方法与绘图资源（Item 385）

下列实现和模板供后续分析选用。公开示例的工程验证不代表原课题已重跑，也不改变历史结论或私有分支的排除范围。下文的缺包记录描述旧卡核准时的环境。

### 新增方法实现

- [[methods/coexpression-ppi-network|共表达网络]] 的 `hdwgcna-metacell-network` 用于构建 metacell 共表达网络。
- [[methods/shap-explanation|模型解释]] 的 `kernelshap-shapviz-export` 导出 SHAP 矩阵和单样本解释表，`lime-local-explanation` 导出 LIME 局部权重。
- [[methods/dynamic-feature-analysis|动态特征分析]] 的 `mfuzz-soft-clustering` 用于时序软聚类。
- [[methods/molecular-subtyping-clustering|分型与聚类]] 的 `ropls-oplsda-ordination` 用于 OPLS-DA 排序。

### 第一批新增模板（gold）

- [[templates/cellchat-signaling-role-heatmap|细胞通讯发出与接收信号角色双联热图]]（`draft`）
- [[templates/irgsea-rra-tile-heatmap|多方法 RRA 双向显著性矩形热图]]（`draft`）
- [[templates/metabolite-class-annotated-heatmap|差异代谢物大类分块与引线聚类热图]]（`draft`）
- [[templates/metabolomics-vip-volcano|代谢组 VIP 与显著性双阈值火山图]]（`draft`）
- [[templates/mfuzz-fuzzy-cluster-trends|模糊聚类时序表达趋势折线网格图]]（`draft`）
- [[templates/oplsda-score-ellipse-plot|OPLS-DA 判别得分与置信椭圆图]]（`draft`）
- [[templates/ora-richfactor-dotplot|单队列通路富集因子气泡点图]]（`draft`）
- [[templates/pathway-da-score-lollipop|代谢类别差异丰度得分棒棒糖图]]（`draft`）
- [[templates/pvalue-gradient-bubble-volcano|显著性渐变气泡差异火山图]]（`draft`）

### 第二批新增模板（gold）

- [[templates/dl-epoch-loss-accuracy-curves|深度学习损失与准确率双联学习曲线图]]（`draft`）
- [[templates/gmm-cluster-auc-rank-ribbon|单簇模型AUC逆序排名丝带与密度图]]（`draft`）
- [[templates/gmm-model-auc-cluster-scatter|GMM模型组合AUC聚类椭圆散点图]]（`draft`）
- [[templates/hdwgcna-module-kme-hubs|hdWGCNA分模块kME与Hub基因网格图]]（`draft`）
- [[templates/lime-local-explanation-bars|LIME单样本双向局部权重条图]]（`draft`）
- [[templates/rf-feature-importance-spectrum|高维特征重要性升序全谱条图]]（`draft`）
- [[templates/rf-oob-error-convergence|随机森林OOB与类别误差收敛曲线图]]（`draft`）
- [[templates/scrna-qc-multi-violin|单细胞多指标QC小提琴联图]]（`draft`）
- [[templates/shap-feature-dependence-scatter|SHAP特征依赖与交互着色散点图]]（`draft`）
- [[templates/shap-sample-force|SHAP单样本对向特征推力图]]（`draft`）
- [[templates/shap-sample-waterfall|SHAP单样本瀑布分解图]]（`draft`）
- [[templates/wgcna-soft-threshold-diagnostic|WGCNA软阈值双联诊断图]]（`draft`）

### 复用的既有 SHAP 模板

- [[templates/shap-importance-bar|SHAP 条形图（含环形 inset）]]（`ready`）
- [[templates/shap-beeswarm|SHAP 蜂群图]]（`ready`）

## 2026-12-13 旧卡主张逐项核准与纠偏摘要

| 旧卡原始表述 | 磁盘脚本与实际输出核对结论 | 本次修订口径 |
|---|---|---|
| 标题与定位仅写“哮喘气道上皮与巨噬细胞乳酸化单细胞挖掘”，且宣称“准备向外部 Bulk 队列投射验证” | 原目录存在公开单细胞（`GSE193816`）与多套公开 Bulk 矩阵（`GSE63142`、`GSE43696`、`GSE143303`/`GSE64913`/`GSE67472`/`GSE67940`）跨队列分析与功能关联探索产物（含 85 行 AUC 表、2,047 行模型表、8 基因表与 5 套比较图），但部分步骤衔接未证实且来源队列存在受试者重叠 | 补齐 6 阶段跨组学探索走线，删除“准备投射”旧表述，同时不称“独立验证”或“机制闭环” |
| Step 1 宣称“发现哮喘组单核/巨噬细胞亚群比例升高” | `3.单细胞注释/annotation.R` 仅按 `orig.ident` 绘制堆叠比例图（`celltypebar.pdf`），未检出供体级 `AA vs ANA` 细胞比例统计检验代码或结果表 | 诚实降级为无供体级统计检验的描述性注释结果，删去无证据比例升高主张 |
| Step 2 提及 AUCell/UCell/ssGSEA 多算法打分并建议合并前做 Z-score 标准化 | `4.乳酸化评分/lactylation.R` 实际对 **4 套糖酵解/HIF-1/乳酸代谢代理 GMT 基因集**用 **5 种算法**（`AddModuleScore`/`AUCell`/`ssGSEA`/`UCell`/`singscore`）在各通路内直接原始 `rowSums` 求和（无 Z-score）；脚本另 `source("./1.R")`（该文件不在目录内）并在后续直接读取 `Scoreing` 列，跨通路 `Scoreing` 构造未闭合；`AA vs ANA` 仅做细胞级 Wilcoxon | 明确区分**转录组基因集代理分数**与**蛋白乳酸化实测**；记明各通路内五法原分求和、跨通路 `Scoreing` 构造未核及细胞级伪重复边界 |
| Step 3 宣称“按乳酸化打分中位数划分巨噬细胞 High vs Low，提取单核-巨噬谱系做拟时序与 CellChat” | `14.细胞通讯/1.R` 先按各细胞类型内 **`Retinoic_Acid_Metabolism` 中位数**划 `high_*/low_*`，再在 `RA_high` 子集按 **`RCC2` 中位数**拆 `RCC2_high_AEC` vs `RCC2_low_AEC`；`16.细胞轨迹/1.R` 虽残留一行旧注释，实际代码 `subset(oc, subset = celltype == "high_AEC")`（整理版为全 `AEC`）是对**气道上皮细胞（AEC）**运行 `SCP::RunMonocle2` | 纠正靶谱系与分组变量错误，按脚本与相符产物记录主目录与整理版分支（不推断作者终版或时间先后） |
| frontmatter 列出 5 套 Wiki L2 模板 | 未见原图使用该 5 套新建 L2 模板的证据 | 核准当日已清空旧卡误列项，后续资源按用途另列 |

## 6 阶段历史探索走线实录（历史产物、非独立工程回放与新实现严格分述）

### Stage 1：公开单细胞预处理、Harmony 整合与 7 大气道细胞注释（模块 1–3）

- **【规范方法家族】**：[[methods/cell-quality-control]] + [[methods/batch-integration]] + [[methods/cell-clustering]] + [[methods/cell-type-annotation]]
- **【脚本与磁盘产物核对】**：基于公开单细胞队列 `GSE193816`（Alladina et al., PMID 37146132；筛选过敏原激发 `sample == "Ag"`，`phenotype` 区分 `AA` 与 `ANA`；`04.cellAnn.txt` 含 13,089 个细胞）。`2.单细胞标准流程/seurat.R` 执行质控（`300 <= nFeature_RNA <= 6000`、`percent.mt <= 15%`、`percent.hb <= 0.1%`、`percent.rp >= 1%`）、`NormalizeData`、2,000 HVG、`PCA(50)`、`RunHarmony(orig.ident)`、`UMAP(1:30)` 与多分辨率 `clustree`（选定 `RNA_snn_res.0.8`，21 簇）；`3.单细胞注释/annotation.R` 结合 `SingleR(ref_Human_all)` 与经典 Marker 注释为 **7 大谱系**：`T cells`、`B cells`、`NK cells`、`Mast cells`、`DCs`、`Mono/Mac`、`AEC`（气道上皮细胞）。
- **【边界与纠偏】**：未执行细胞比例的供体级差异检验；脚本末尾残留少量跨课题探索片段（如 `RBM25`），无对应主线输出文件，不计入正式结论。

### Stage 2：4 套乳酸/糖酵解/HIF-1 代理基因集 5 算法单细胞打分（模块 4）

- **【规范方法家族】**：[[methods/gene-set-scoring]]（课题特定 5 法求和边界见 [[methods/scrna-pathway-signature-ensemble]]）
- **【脚本与磁盘产物核对】**：`4.乳酸化评分/lactylation.R` 与 `dotplot.R`（`DotPlotScores`）读取 4 套 MSigDB v2024.1 人类 GMT（`KEGG_GLYCOLYSIS_GLUCONEOGENESIS` 62 基因、`KEGG_MEDICUS_REFERENCE_HIF_1_SIGNALING_PATHWAY` 9 基因、`GOMF_LACTATE_DEHYDROGENASE_ACTIVITY` 6 基因、`GOBP_LACTATE_METABOLIC_PROCESS` 18 基因），在各通路内以 `AddModuleScore`、`AUCell`、`ssGSEA`、`UCell`、`singscore` 计算 5 套分数并直接 `rowSums` 求和。
- **【边界与未闭合断点】**：① 4 套 GMT 仅表征**糖酵解/乳酸代谢/HIF-1 转录代理信号**，**不是**蛋白质组或赖氨酸乳酸化修饰水平的直接测定；② 5 法原始量纲不同，直接 `rowSums` 仅为本课题历史策略，不得视作通用共识标准；③ `lactylation.R:133` 引用的 `./1.R` 不在该目录，`:354` 直接读取 `Scoreing`（`5.hdWGCNA/hdwgcna.R:166` 亦仅转数值），**跨通路 `Scoreing` 列的合成代码未闭合/未核**；④ `wilcox.test` 以单细胞为单位存在供体伪重复偏倚，仅作探索性假设生成。

### Stage 3：`Mono/Mac` 单细胞 hdWGCNA、代谢共识分型（MBC1/MBC2）与候选基因收敛（模块 5、6、6.2）

- **【规范方法家族】**：[[methods/coexpression-ppi-network]] + [[methods/molecular-subtyping-clustering]]（新加固变体 `consensus-cluster-pcoa-permanova` 与历史脚本分述）+ [[methods/differential-expression]] + [[methods/set-intersection-and-group-stats]]
- **【脚本与磁盘产物核对】**：
  - `5.hdWGCNA/hdwgcna.R`：在 `Mono/Mac` 亚群（`SetDatExpr(group_name = "Mono/Mac")`，尽管模块名前缀沿用 `Epi1..Epi5`）含 `k = 10, 25, 50` metacell 稀疏度诊断（`k_sweep_diagnostic.pdf`；整理版不含该段），选 `k = 25`、软阈值 `power = 5`、`signed` TOM，关联 `Scoreing` 与 `phenotype` 并导出 `Epi1` 模块 3,934 基因（`hdWGCNAgene.txt`）。
  - `6.一致性聚类/consensus.R`：**实际运行对象为单细胞 `Mono/Mac`（非 Bulk 队列）**——基于 `IOBR::signature_metabolism`（114 条代谢通路）ssGSEA + 行标准化，调用 `ConsensusClusterPlus(maxK=3, reps=1000, pItem=0.8, clusterAlg="pam", distance="euclidean")` 取 $K=2$ 划分 **`MBC1` vs `MBC2`**；PCoA 前另对原 `result` 做全局 min-max 归一化并过滤 `sd > 0.01`，随后在同源矩阵上跑 Bray-Curtis PCoA + `adonis2` PERMANOVA 及 KEGG `Th1_Th2_diff`/`NFKB`/`JAK_STAT` ssGSEA 比较。
  - `6.2.Degs与cor/cor.R`：在 `Mono/Mac` 内筛选与 `Scoreing` Spearman `|rho| > 0.2 & p < 0.05` 的基因（`hdWGCNA` 599 个、`MBC2 vs MBC1` DEG 662 个、`AA vs ANA` DEG 609 个），与 332 基因 `Lactylation.txt` 四集合交集与 32 基因清单（`8.百种机器学习/14.MLdata/intersectGenes.txt`）一致（`6.一致性聚类/intersectGenes.txt` 含 108 个）。
- **【边界与新算法分述】**：① `hdWGCNA` metacell 与单细胞聚类均非独立患者单位；对同一矩阵自生成簇再做同源距离 PERMANOVA 属于选择后循环检验（即使 sample 级别亦仅作描述性分离，不产生有效 P 值）；② 旧卡核准时本库 R 4.5.0 环境未安装 `hdWGCNA`（Morabito et al., PMID 37426759），仅补理论边界不造空壳；③ 新增实现的 `methods/molecular-subtyping-clustering` → **`consensus-cluster-pcoa-permanova`** 为通用加固变体（**非 `6.一致性聚类/consensus.R` 算法等价回放**），自生成簇严禁输出有效 P 值（`p_value = NA`，仅报 PAC、PCoA 排序与描述性距离 $R^2$），并在公开 `GSE63142` 24×36 Bulk 切片上完成非复现工程回放验证。

### Stage 4：公开 GEO Bulk 矩阵、历史 ML 探索、GMM-LR 8 基因签名与可解释性（模块 7–9、11–12）

- **【规范方法家族】**：[[methods/bulk-expression-preprocessing]] + [[methods/binary-ml-benchmark]]（新加固变体 `gmm-lr-subset-benchmark` 与历史脚本分述）+ [[methods/shap-explanation]]
- **【公开矩阵样本数与队列异质性核对（矩阵样本数 ≠ 独立供体数）】**：
  - 核心建模队列：`GSE63142`（Modena et al., PMID 25338189；155 个矩阵样本：27 对照 / 128 哮喘，项目内作 `merge`）与 `GSE43696`（Voraphani et al., PMID 24518246；108 个矩阵样本：20 对照 / 88 哮喘）。**受试者重叠证据**：Lee et al.（PMID 39700523）明载二者存在受试者重叠；两系列解压元数据对齐 `!Sample_supplementary_file`（去开头 `^GSM[0-9]+_`）显示 105 个共享文件名（含 1 对分组冲突），不可宣称独立验证。
  - 其余 4 套历史比较矩阵（不可一概视作独立同质气道上皮队列）：`GSE143303`（Sánchez-Ovando et al., PMID 34245071；60 个支气管活检样本）、`GSE64913`（Singhania et al., PMID 28045928；70 个矩阵样本来自 17+23 名受试者的中央/外周气道重复采样）、`GSE67472`（Christenson et al., PMID 25611785；105 个样本，Lee et al. 载其与 SARP 存在部分受试者重叠）、`GSE67940`（Li et al., PMID 26119467；104 个样本，总体设计与 BAL 灌洗细胞标签与系列摘要中支气管上皮描述不一致，不能仅凭摘要归为同质上皮样本）。
  - 预处理冲突：`7.转录组数据下载/bulk.R:215–216, 275–280, 336–339` 存在标签 `GSE67940` 与对象 `GSE46171` 冲突；本卡以模型目录内现存矩阵文件为历史比较依据，不认证 `bulk.R` 预处理。
- **【历史脚本产物与未闭合断点】**：
  - `8.百种机器学习/`：基于 32 交集基因产出 85 行 `model.AUCmatrix.txt` 与随机森林/ROC/混淆矩阵。`14.MLdata/1.R` 对训练+测试合并执行 `ComBat` 且其输出的训练/测试文件与 `15.ML` 输入哈希一致；`15.ML/1.R` 使用测试集自身统计量缩放并按 `mean(Train, GSE43696)` 排序，`refer2.ML.R:368` 未锁定 ROC 方向；`3个/2.R` 虽停用 ComBat，但**不能证明历史产物已重算**。
  - **13 → 11 基因未追溯断点**：`8.百种机器学习/15.ML/model.genes.txt:792–804` 中 RF 选出 **13** 个基因，而 `9.GMM与LR/intersectGenes.txt:2–12` 仅含 **11** 个基因，磁盘未见可追溯剔除脚本或规则。
  - `9.GMM与LR/`：`GMM-LR.R` 与 `model_compare.R` 虽无联合 ComBat，但仍先跨队列取基因交集（不能断言从未使用外部信息）；`GMM-LR.R` 在 11 基因上拟合 $2^{11}-1 = 2,047$ 个 5 折 CV Logistic 模型，对 `(model_index, auc)` 二维聚类并固定取 Cluster 6 选出 **8 基因 `LMBD`**（`FKBP3, RBM14, MAGOH, TMSB4X, CACYBP, RCC2, SMARCC1, WAS`）；`model_compare.R` 重新训练模型且未锁 ROC 方向。`2_SHAP_Feature_Importance_Barplot.pdf` 第 1 页降序前三依次为 **`TMSB4X`、`RCC2`、`RBM14`**。
  - 辅助探索产物：`11.深度学习/DL-asthma.ipynb`（PyTorch MLP + SHAP，未重训）、`11.ROC/ROC.R`、`12.箱式图/1.R`。
- **【新算法与非独立工程回放分述】**：本次在 `methods/binary-ml-benchmark` 加固并验证的新变体 **`gmm-lr-subset-benchmark`** 仅用于**单层 CV 探索性子集选优与输入键互斥回放**（取消误导性 OOF/外部 bootstrap CI，双报全量 `epv_full` 与折内最小 `epv_in_fold_min`，强制双表字段互斥与外部标签反转预测不变）。其 `GSE63142`（60 例）+ `GSE43696`（40 例）6 基因 63 子集示例夹具含 **15 对疑似共文件名高相关样本**（12 对照、3 哮喘，19,567 共同基因上互为跨队列最高相关 `r = 0.9522–0.9612`；无法由此断言供体身份或原文件字节相同，已足以否定独立性背书），**仅作非独立工程回放，不复现原课题，不报告或背书任何泛化 AUC**。

### Stage 5：`LMBDs` 评分、114 通路随机森林、CellChat、AEC 拟时序与 `RCC2` 功能探索（模块 10、13–14、16–17）

- **【规范方法家族】**：[[methods/gene-set-scoring]] + [[methods/cell-cell-communication]] + [[methods/trajectory-inference]] + [[methods/dynamic-feature-analysis]] + [[methods/gene-set-enrichment]]
- **【脚本与磁盘产物核对（含实核冲突披露）】**：
  - `10.MBDs评分/LMBDs.R`：以 8 基因 `LMBD`（结合 `MBDS.xls`）做 ssGSEA 与通路关联，脚本注释写 `PTMD_up - PTMD_down`，实际代码为 `mutate(PTMDs = PTMD_up)`。
  - `13.114种代谢通路的量化/1.R`：对全单细胞对象计算 114 条代谢通路与 `LMBDs` 五法原始求和分，用随机森林回归（`ntree = 1000`）排序，旧图首位标为 **`Retinoic_Acid_Metabolism`**；但脚本存在**指标与轴标冲突**：`:307` 按 `%IncMSE` 排序，`:322` 纵轴标签写作 `IncNodePurity`。
  - `14.细胞通讯/1.R`：先按各细胞类型内 `Retinoic_Acid_Metabolism` 中位数划 `high_*/low_*`，进而在 `RA_high` 子集内按 `RCC2` 中位数拆 `RCC2_high_AEC` vs `RCC2_low_AEC` 计算 CellChat（`Secreted Signaling`）及信号角色中心性；归档整理版仅含前半段 `Retinoic_Acid_Metabolism` 划组。
  - `16.细胞轨迹/1.R` + `DynamicPlot.R`：**主目录代码（`:44–55, 89, 864, 883–887, 904, 922, 1000`）在 `high_AEC` 上运行 `SCP::RunMonocle2` 并比较 State 1 vs State 2，归档整理版 `trajectory_aec_monocle2_analysis.R` 在全 `AEC` 上比较 State 1 vs State 5；磁盘历史表 `pathway_diff_state1_vs_state.csv` 列名写作 `Avg_State4` 且脚本注释/轴标冲突，无法仅据表头绑定运行版本**；另存 `pseudotime_correlation_results.csv`。
  - `17.RCC2基因功能探究/`：主目录并存 `1.R`（`AA` `Mono/Mac` 按 `RCC2 > 0` 分组做 DEG/`gseKEGG`）与 `2.R`（`AEC` 按 `RCC2` 中位数分 `RCC2high/low AEC` 做 114 代谢通路相关性与 `irGSEA` Hallmark 5 法 RRA）；整理版 `rcc2_expression_group_comparison.R` 对象为 `Mono/Mac`。按 `2.R:197–201` 绝对相关排序及 `cor_results.xls:2–6`，前五依次为 **`Oxidative_Phosphorylation` (+0.325)、`Purine_Metabolism` (+0.307)、`Transsulfuration` (-0.300)**、`Caffiene_Metabolism` (-0.294)、`Glycolysis` (+0.293)。
- **【边界声明】**：表达驱动的 CellChat 推断、随机森林关联排序与拟时序均属探索性关联产物，不构成因果或真实时间序列；所有历史脚本均按 `not_run` 归档，未重跑课题对象。

### Stage 6：受限私有分支与未验证缺口登记（代谢组学与湿实验）

- **【去敏与边界】**：原目录含本地实验代谢组学分析脚本（`metabolism.R`）及 `RCC2` 湿实验图像目录。因涉及未公开私有实验数据与商业检测表，全部原始数据、样本编号与图像严格排除出 Wiki/Git；旧卡核准时 Wiki R 4.5.0 环境未安装 `hdWGCNA`、`MetaboAnalystR`、`FELLA`、`kernelshap`、`shapviz`、`lime`，均按缺口列明，不造空壳实现。

## 历史产物、非独立工程回放与新实现边界总览

- **历史课题产物（未重跑、不作独立验证或临床效能背书）**：原目录 `.Rdata`/`.rds`/`.txt`/`.csv`/`.pdf` 仅记录历史跨队列分析与功能关联探索痕迹，存在跨队列受试者重叠、部分分支联合 ComBat、细胞级检验、`Scoreing` 与 13→11 未闭合断点及列名/轴标冲突。
- **本次增量沉淀的新加固实现（非原脚本等价复现，仅作工程与方法规范回放）**：
  1. [[methods/molecular-subtyping-clustering]] → `consensus-cluster-pcoa-permanova`（`verified`：公开 `GSE63142` 24×36 切片非复现工程回放，自生成簇禁用循环 P 值，仅报 PAC、PCoA 排序与描述性距离 $R^2$，双 locale 确定性通过）；
  2. [[methods/binary-ml-benchmark]] → `gmm-lr-subset-benchmark`（`verified`：公开 `GSE63142` 60 例 + `GSE43696` 40 例非独立工程回放，仅验证单层 CV 探索性选优、全量/折内 EPV、输入键互斥与负例护栏，未核供体独立，不估计泛化性能，双 locale 确定性通过）。
