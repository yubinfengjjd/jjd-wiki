---
type: method
id: asthma-lactylation-workflow
title: 乳酸化与代谢研究分析流程
status: ready
tags:
- single-cell
- transcriptomics
- multi-omics
inputs: []
outputs: []
source:
  kind: written
license: LicenseRef-Project-Unresolved
cite:
- 作者指定本机研究来源 uc-ptm（UC-20种修饰）与 asthma-lactylation（哮喘乳酸化单细胞开篇）；2026-11-02 逐文件 SHA-256
  账本，快照 local-omics-2026-11-02；编译说明不替代上游作者和各软件许可。
favorite: false
method_kind: workflow
summary: 保留来源步骤、参数与分组差异的研究流程；共同分析引用现有家族，所有来源分支未重跑。
keywords:
- asthma-lactylation
- 流程
- GMM-LR
- WGCNA
- hdWGCNA
- ConsensusClusterPlus
- CellChat
- irGSEA
- Monocle2
data_contract:
  input: 来源脚本、静态调用、对象/表结构与来源版本；数据和图片留在课题目录。
  output: 来源去重、规范方法映射、依赖绘图/自定义实现与工作流导航；不提供已验证可执行实现。
---
# 乳酸化与代谢研究分析流程

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：LicenseRef-Project-Unresolved
- 引用：作者指定本机研究来源 uc-ptm（UC-20种修饰）与 asthma-lactylation（哮喘乳酸化单细胞开篇）；2026-11-02 逐文件 SHA-256 账本，快照 local-omics-2026-11-02；编译说明不替代上游作者和各软件许可。
- 标签：single-cell、transcriptomics、multi-omics
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

单细胞标准流程（`GSE193816`）→ 7 类细胞注释 → 4 套乳酸/糖酵解/HIF-1 转录代理 5 算法打分（各通路内原分求和，`Scoreing` 跨通路合成未闭合）→ `Mono/Mac` `hdWGCNA` 与单细胞 114 代谢通路 `ConsensusClusterPlus`（`MBC1`/`MBC2`）→ 四集合交集（32 基因）；公开 GEO Bulk 矩阵（`GSE63142`/`GSE43696` 及 4 套跨队列探索矩阵；来源存在受试者重叠，非独立验证）→ 85 组历史 ML 与 2,047 模型 `GMM-LR` 选出 8 基因 `LMBD`（SHAP/LIME 解释）→ `LMBDs` 评分与 114 通路随机森林 → `Retinoic_Acid_Metabolism`/`RCC2` 分层 CellChat → `high_AEC`/`AEC` Monocle2 拟时序与 `RCC2` 功能关联探索。这是来源工作流索引，完整证据对账、未闭合断点、纠偏与当前回放边界见 [[projects/2026-asthma-lactylation-scrna]]。

## 适用

查明某张图之前需要哪个对象、哪一列分组、哪套基因集合与哪个模型输出；挑选真实课题所需的步骤。

## 不适用

来源归档阶段只编译知识，整份来源脚本执行状态仍为 not_run。未安装依赖、未重跑课题分析、未提炼可执行 L2、未新增 ready，原图不作回放证据。 多段脚本依赖全局对象、硬编码目录、重复重定义和来源已保存对象；不得 source 全文件来试探可运行性。

## 输入

bulk：基因×样本表达、探针/基因映射、队列/批次/表型、独立训练与验证单位；单细胞：Seurat 对象及 counts/data、orig.ident/样本、celltype、基因集；轨迹：选定细胞、拟时序根/特征与状态；模型：样本级预测概率/真实结局与切分；通信：表达对象及分组。缺列不猜映射。

## 怎么做

从 [[methods/asthma-lactylation-source-catalog]] 的清单定位原字节；用 [[methods/local-omics-analysis-guide]] 找到规范家族，再核对具体实现而不是继承 ready。依赖图走 [[methods/local-omics-visualization-guide]]；UC 空间内容另见 [[methods/uc-spatial-workflows]]。需要实际使用时才按 Wiki v2 提炼最小闭包，确认输入、统计单位与包清单后验证。

## 来源步骤与选择

| 来源模块 | 内容与链路 | 入库判断 |
|---|---|---|
| 1.单细胞转录组数据下载 | 下载材料入口 | 未发现本批支持的研究代码扩展名；不凭目录名认定完整下载实现 |
| 2.单细胞标准流程 | Seurat/Harmony/聚类 | 引用已有规范家族；对象 oc 等隐式上下文不视作独立闭包 |
| 3.单细胞注释 | marker 注释与表达展示 | 与 UC 的注释问题同家族，保留细胞标签和 marker 差别 |
| 4.乳酸化评分 | 四组基因集合、五种分数求和、DotPlotScores | 是转录表达签名；不代表乳酸化蛋白的直接测定 |
| 5.hdWGCNA | metacell 参数扫描、网络模块、ModuleExprScore(UCell) | metacell 不是独立患者；bulk WGCNA 不直接互换 |
| 6.一致性聚类 | 单细胞 `Mono/Mac` 的 114 代谢通路 ssGSEA（行标准化、$K=2$ 划分 `MBC1`/`MBC2`）+ 全局 min-max/`sd > 0.01` PCoA/同源 PERMANOVA | 非 Bulk 队列；新加固通用变体见 [[methods/molecular-subtyping-clustering]]（`consensus-cluster-pcoa-permanova`，非原脚本等价回放，自生成簇禁用循环 P 值） |
| 6.2.Degs与cor | 差异与相关筛选 | 与差异家族关联；筛选与后续模型切分边界须复核 |
| 7.转录组数据下载 | GEO/bulk 整理与批次处理 | 与单细胞输入的计数/单位区别保留 |
| 8.百种机器学习 | MLdata、refer.ML、模型训练、ROC 与混淆矩阵 | 同字节 refer.ML 合并来源；refer2 编码未可靠解码，不修原版 |
| 9.GMM与LR | 11 基因穷举 2,047 个 Logistic 回归（5 折 CV，无联合 ComBat 但先跨队列取基因交集）→ `mclust` 二维固定取第 6 簇选 8 基因 `LMBD` → 历史跨队列探索性比较与 SHAP/LIME | `GSE63142`/`GSE43696` 存在受试者重叠（PMID 39700523），仅作历史跨数据集探索性比较；新加固单层 CV 探索变体见 [[methods/binary-ml-benchmark]]（`gmm-lr-subset-benchmark`，仅验输入键互斥，未核供体独立，不估计泛化性能） |
| 10.MBDs评分 | MBDs/LMBDs 的 ssGSEA 与关联展示 | 名称和配置依来源保留，不当作通用通路/终点定义 |
| 11.深度学习 / 11.ROC | DNN notebook 与预处理；独立 ROC 脚本 | notebook 含输出仅做文件哈希登记，未执行、不复制数据输出 |
| 12.箱式图 | 表达值与组间展示 | 统计检验参数属于分析层；不为箱图新建家族 |
| 13.114种代谢通路的量化 | 多签名五分数及后处理 | 与乳酸化/UC 打分同家族；114 是来源模块名，未据名称验收完整覆盖 |
| 14.细胞通讯 | CellChat；按 Retinoic_Acid_Metabolism 高低划组 | 分组语义属于该来源；不统一改名为乳酸化高低 |
| 16.细胞轨迹 | RunMonocle2、irGSEA、DynamicPlotMonocle2 | 有原始全局对象与子群选择；GAM 自定义实现和依赖原生入口分开 |
| 17.RCC2基因功能探究 | 差异/GSEA、irGSEA 与基因关联 | 保留两个脚本和投稿改写版，不合并参数与组名 |
| 代谢组学 | metabolism.R 与代谢物分析来源 | 行单位是样本/代谢物，与表达签名分数分开 |
| 投稿整理目录 / 废弃 | manuscript-order 方法副本；历史稿与引入外部项目 | 前者保留非同字节改写版；废弃仅历史来源，不进入默认执行推荐 |

## 统计单位与科学边界

细胞、metacell、spot 与患者/样本不同，细胞水平分组检验不自动构成患者层证据；拟时序不是实测时间；表达驱动的 CellChat 通信和虚拟敲除不是干预实验。乳酸化/代谢/修饰签名是表达分数，不是蛋白修饰或通量实测。多算法分数直接求和保留为课题特定策略，不命名为通用 consensus 标准。模型筛选、GMM 性能分组、批次校正与最终 ROC 必须保留训练/验证的时间顺序与独立样本边界；本批未核验任何临床效能。

## 代码

原代码来源见 [[methods/asthma-lactylation-source-catalog]]；整理版不是当然的最新版，不同 SHA-256 保留独立版本。只有字节一致的文件合并存储与别名，未归一化行尾或删去注释后宣称同版。

## 输出

流程顺序与依赖对象、方法/图形复用入口以及需要验证的来源分支；不输出课题数据、预测、p 值或成图。

## 知识关联检查

共用 [[methods/cell-quality-control]]、[[methods/batch-integration]]、[[methods/cell-clustering]]、[[methods/cell-type-annotation]]、[[methods/gene-set-scoring]]、[[methods/coexpression-ppi-network]]、[[methods/molecular-subtyping-clustering]]、[[methods/differential-expression]]、[[methods/gene-set-enrichment]]、[[methods/bulk-expression-preprocessing]]、[[methods/binary-ml-benchmark]]、[[methods/shap-explanation]]、[[methods/cell-cell-communication]]、[[methods/trajectory-inference]] 与 [[methods/dynamic-feature-analysis]] 等规范家族。2026-12-13 已新增两项与历史脚本分述的加固变体：[[methods/molecular-subtyping-clustering]] 的 `consensus-cluster-pcoa-permanova`（自生成簇禁用循环 P 值，仅报 PAC、排序与描述性距离 $R^2$）与 [[methods/binary-ml-benchmark]] 的 `gmm-lr-subset-benchmark`（单层 CV 探索性选优、取消误导 CI、仅验输入键互斥不估计泛化性能）；`hdWGCNA` 仅补齐方法理论与 metacell 边界（本库未装包，不造空壳）；私有实验代谢组学与湿实验严格排除在 Wiki 之外。

## 2026-12-13 走线核准与纠偏记录

1. **修正模块 6 对象与自生成簇检验边界**：`6.一致性聚类/consensus.R` 实际在单细胞 `Mono/Mac` 上对 114 条代谢通路 ssGSEA 做共识聚类生成 `MBC1`/`MBC2`；对同一矩阵自生成簇再做同源距离 PERMANOVA 仅作描述性分离，不构成有效统计显著性。
2. **明确单细胞下游谱系分流与脚本冲突**：经 `LMBDs` + 114 通路随机森林（存在 `%IncMSE` 排序 vs `IncNodePurity` 轴标冲突）后，`14.细胞通讯`、`16.细胞轨迹` 与 `17.RCC2/2.R` 分别出现 `AEC`/`high_AEC` 与 `Mono/Mac` 分支；`16.细胞轨迹/1.R` 实比 `high_AEC` State 1 vs State 2、整理版比全 `AEC` State 1 vs State 5，与历史表头 `Avg_State4` 冲突。
3. **跨队列重叠与未闭合断点留痕**：`GSE63142` 与 `GSE43696` 存在公开受试者重叠证据（PMID 39700523），`GSE64913` 含重复采样、`GSE67940` 存在样本类型描述冲突、`bulk.R` 存在 `GSE67940`/`GSE46171` 命名冲突；同时留痕 `Scoreing` 跨通路构造未闭合、RF 13 基因→GMM-LR 11 基因无追溯规则、`14.MLdata/1.R` 联合 ComBat 与 `3个/2.R` 未证重算、`15.ML/1.R` 测试集自缩放与未锁 ROC 方向、`LMBDs.R` `PTMDs = PTMD_up` 代码与注释差异，完整账本见 [[projects/2026-asthma-lactylation-scrna]]。

## 使用记录

2026-11-02：来源工作流整理；所有分支 not_run，未代作者确认。

## 代码复用层增量（2026-11-02）

已有函数的独立加载、显式 arguments/bindings、去重代码、源码哈希和逐文件去向集中在 [[methods/local-omics-analysis-guide]]；依赖原生绘图和消费预计算结果的 ROC 绘图在 [[methods/local-omics-visualization-guide]]。请 use 对应代码页，不对本来源/流程页承诺 run/render。532 处函数定义中 448 处可选取，84 处有安装、清理、路径/工作树或连带闭包缺口而隔离。两个代码页的 40 个实现分支中，19 个具有限定用例的当前运行与异目录证据（含 1 个纯环境工具），21 个保留 not_run；另有 4 个既有 SCP 闭包完成课题集成/独立回放，不重复建实现；整份源码、整个课题流程与科学有效性不随之提升。此前“无 code/、未提炼”的说明描述来源归档阶段，本次代码资产集中在上述两页，未复制数据与原图进 Wiki。

## 资料确认记录（2026-11-02）

作者在对话中明确授权 agent 代处理当前“待你确认”队列。本轮核对笔记用途、输入边界、知识关联和现有收据后，经正式批量确认入口记录资料审阅。ready 仅表示本技术/流程资料已确认；不会把未运行、缺依赖、未覆盖参数或其他版本变成已验证，也不代表整个课题或科学有效性验收。正文此前带日期的 draft/来源归档说明为当时历史记录，当前资料状态以前置信息和本次验收记录为准。

<!-- user:start -->
<!-- user:end -->
