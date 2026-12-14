---
type: method
id: asthma-lactylation-source-catalog
title: 乳酸化研究脚本来源索引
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
method_kind: technical
summary: 159 份研究代码、154 个不同字节版本的来源及去重索引；只编译知识，未运行。
keywords:
- asthma-lactylation
- 去重
- SCP
- irGSEA
- CellChat
data_contract:
  input: 来源脚本、静态调用、对象/表结构与来源版本；数据和图片留在课题目录。
  output: 来源去重、规范方法映射、依赖绘图/自定义实现与工作流导航；不提供已验证可执行实现。
---
# 乳酸化研究脚本来源索引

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

查找作者指定目录中的研究代码、整理副本、历史分支及方法/绘图归属。来源键为 `asthma-lactylation`；原目录由本机外部快照的 `source-roots.local.json` 解析。

## 适用

定位原脚本与版本、核对对象输入和参数、选择后续要验证的具体分支。

## 不适用

来源归档阶段只编译知识，整份来源脚本执行状态仍为 not_run。未安装依赖、未重跑课题分析、未提炼可执行 L2、未新增 ready，原图不作回放证据。 文件哈希一致只说明字节一致；文件名、目录名、既有 PDF 和脚本里的 PASS 字样不证明科学正确或可迁移。

## 输入

研究代码扩展名 .R/.Rmd/.py/.ipynb/.sh；排除 node_modules、Skill、skills-main、隐藏缓存与 paper-harness。文章、投稿正文、表格数据、对象文件和图片不复制入 Wiki。notebook 只登记原文件哈希，不将输出识别为代码。

## 怎么做

先看 [[methods/asthma-lactylation-workflow]]；分析去重见 [[methods/local-omics-analysis-guide]]；绘图见 [[methods/local-omics-visualization-guide]]。来源文件逐项记录在 [inventory.json](/files/wiki/methods/asthma-lactylation-source-catalog/inventory.json)，含相对路径、SHA-256、角色、原语言、编码、canonical 字节别名和静态调用。

## 来源盘点

共 159 份文件、154 个不同 SHA-256；角色数量：active=33、historical=91、organized-copy=34、auxiliary=1。角色是目录上下文判断，active 仅指非归档目录候选，不表示作者选定科学终版。

| 来源模块 | 内容与链路 | 入库判断 |
|---|---|---|
| 1.单细胞转录组数据下载 | 下载材料入口 | 未发现本批支持的研究代码扩展名；不凭目录名认定完整下载实现 |
| 2.单细胞标准流程 | Seurat/Harmony/聚类 | 引用已有规范家族；对象 oc 等隐式上下文不视作独立闭包 |
| 3.单细胞注释 | marker 注释与表达展示 | 与 UC 的注释问题同家族，保留细胞标签和 marker 差别 |
| 4.乳酸化评分 | 四组基因集合、五种分数求和、DotPlotScores | 是转录表达签名；不代表乳酸化蛋白的直接测定 |
| 5.hdWGCNA | metacell 参数扫描、网络模块、ModuleExprScore(UCell) | metacell 不是独立患者；bulk WGCNA 不直接互换 |
| 6.一致性聚类 | 单细胞 `Mono/Mac` 的 114 代谢通路 ssGSEA（行标准化、$K=2$ 生成 `MBC1`/`MBC2`）+ 全局 min-max/`sd > 0.01` Bray-Curtis PCoA/同源 PERMANOVA | 非 Bulk 队列；新加固通用变体见 [[methods/molecular-subtyping-clustering]] 的 `consensus-cluster-pcoa-permanova`（非原脚本等价回放，自生成簇禁有效 P 值） |
| 6.2.Degs与cor | 差异与相关筛选 | 与差异家族关联；筛选与后续模型切分边界须复核 |
| 7.转录组数据下载 | GEO/bulk 整理与批次处理 | 与单细胞输入的计数/单位区别保留 |
| 8.百种机器学习 | MLdata、refer.ML、模型训练、ROC 与混淆矩阵 | 同字节 refer.ML 合并来源；refer2 编码未可靠解码，不修原版 |
| 9.GMM与LR | 11 基因穷举 2,047 个 Logistic 回归（5 折 CV，无联合 ComBat 但先跨队列取基因交集）→ `(model_index, auc)` GMM 固定取第 6 簇选 8 基因 `LMBD` → 历史跨队列探索性比较与 SHAP/LIME | 来源队列 `GSE63142`/`GSE43696` 存在受试者重叠（PMID 39700523），仅作历史跨数据集探索性比较；新加固单层 CV 探索变体见 [[methods/binary-ml-benchmark]] 的 `gmm-lr-subset-benchmark`（仅验输入键互斥，未核供体独立，不估计泛化性能） |
| 10.MBDs评分 | MBDs/LMBDs 的 ssGSEA 与关联展示 | 名称和配置依来源保留，不当作通用通路/终点定义 |
| 11.深度学习 / 11.ROC | DNN notebook 与预处理；独立 ROC 脚本 | notebook 含输出仅做文件哈希登记，未执行、不复制数据输出 |
| 12.箱式图 | 表达值与组间展示 | 统计检验参数属于分析层；不为箱图新建家族 |
| 13.114种代谢通路的量化 | 多签名五分数及后处理 | 与乳酸化/UC 打分同家族；114 是来源模块名，未据名称验收完整覆盖 |
| 14.细胞通讯 | CellChat；按 Retinoic_Acid_Metabolism 高低划组 | 分组语义属于该来源；不统一改名为乳酸化高低 |
| 16.细胞轨迹 | RunMonocle2、irGSEA、DynamicPlotMonocle2 | 有原始全局对象与子群选择；GAM 自定义实现和依赖原生入口分开 |
| 17.RCC2基因功能探究 | 差异/GSEA、irGSEA 与基因关联 | 保留两个脚本和投稿改写版，不合并参数与组名 |
| 代谢组学 | metabolism.R 与代谢物分析来源 | 行单位是样本/代谢物，与表达签名分数分开 |
| 投稿整理目录 / 废弃 | manuscript-order 方法副本；历史稿与引入外部项目 | 前者保留非同字节改写版；废弃仅历史来源，不进入默认执行推荐 |

## 原始层与许可

可解码与未解码的非历史脚本均按原字节保存在 `<sources_root>/local-omics-2026-11-02/objects/<sha256>.<ext>`，同字节共享一份对象。历史导入包与 notebook 原件留在作者项目；清单明确哪些条目只有原目录来源，未声称全目录快照。快照不含项目数据或成图。项目总许可未明确；SCP/irGSEA/CellChat/数据库、基因集和第三方代码各自权利不因作者持有文件而转移。本批不提交原代码、不推送、不把未知许可宣称为开源许可。

## 代码

本页 source.kind=written 仅指 agent 编译说明，原脚本仍归相应作者/上游。没有 code/、运行清单或声明实现，不能对本页调用 use/run/render 来承诺执行。适配器目前仅支持 FigureYa Rmd，未将普通 R/Python 文件伪装成 L0/L1。

## 输出

可检索来源与导航、逐文件来源账本、字节去重与语义归属；没有新运行收据、图像回放或科学结果。

## 知识关联检查

[[methods/local-omics-analysis-guide]] 统一映射既有家族；依赖原生图与自定义图见 [[methods/local-omics-visualization-guide]]。具体代码变化和参数差异保留在来源，不能继承已有 SCP 或 FigureYa 的运行/作者确认状态。

## 使用记录

2026-11-02：作者指定两个本机目录按 Wiki 规则入库，并要求去重及区分依赖直接出图；本页 draft，待作者审阅知识内容。

## 代码复用层增量（2026-11-02）

已有函数的独立加载、显式 arguments/bindings、去重代码、源码哈希和逐文件去向集中在 [[methods/local-omics-analysis-guide]]；依赖原生绘图和消费预计算结果的 ROC 绘图在 [[methods/local-omics-visualization-guide]]。请 use 对应代码页，不对本来源/流程页承诺 run/render。532 处函数定义中 448 处可选取，84 处有安装、清理、路径/工作树或连带闭包缺口而隔离。两个代码页的 40 个实现分支中，19 个具有限定用例的当前运行与异目录证据（含 1 个纯环境工具），21 个保留 not_run；另有 4 个既有 SCP 闭包完成课题集成/独立回放，不重复建实现；整份源码、整个课题流程与科学有效性不随之提升。此前“无 code/、未提炼”的说明描述来源归档阶段，本次代码资产集中在上述两页，未复制数据与原图进 Wiki。

## 资料确认记录（2026-11-02）

作者在对话中明确授权 agent 代处理当前“待你确认”队列。本轮核对笔记用途、输入边界、知识关联和现有收据后，经正式批量确认入口记录资料审阅。ready 仅表示本技术/流程资料已确认；不会把未运行、缺依赖、未覆盖参数或其他版本变成已验证，也不代表整个课题或科学有效性验收。正文此前带日期的 draft/来源归档说明为当时历史记录，当前资料状态以前置信息和本次验收记录为准。

## 2026-12-13 全量来源核准、版本差异与规范入库映射

2026-12-13 对原目录文件清单（共 3,625 个文件）中**登记范围内的 159/159 份研究代码（154 个唯一 SHA-256）完成逐字节 SHA-256 核对，全部一致、未发现新增同口径代码**（该核对仅限定于 159 份登记代码范围，不扩展为全目录 3,625 文件字节证明），确认来源身份一致。原 `local-omics-analysis-guide` / `local-omics-visualization-guide` 已归档，当前科学复用请直接转向对应规范分析家族与课题走线实录卡 [[projects/2026-asthma-lactylation-scrna]]。

### 关键分支差异（主目录 `active` vs 归档整理副本 `organized-copy`，仅按脚本与相符产物分述，不推断作者终版或时间先后）

- **`5.hdWGCNA/hdwgcna.R` vs `hdwgcna_mono_mac_network.R`**：主目录脚本含 `k = 10, 25, 50` metacell 稀疏度诊断扫描（匹配 `k_sweep_diagnostic.pdf`）；整理副本无该扫描段。
- **`8.百种机器学习/14.MLdata/1.R` vs `3个/2.R`**：`1.R`（对应 `build_train_test_mldata_combat.R`）对训练+测试合并执行 `ComBat`，其输出的训练/测试文件与 `15.ML` 输入哈希一致；`3个/2.R`（对应 `build_train_test_mldata_no_combat_quiet_labels.R`）停用联合 `ComBat`，但不能据此推断历史基准产物已重算。
- **`14.细胞通讯/1.R` vs `cellchat_retinoic_acid_high_low_analysis.R`**：主目录脚本在 `Retinoic_Acid_Metabolism` 高/低划组之外另含 `RA_high` 子集内按 `RCC2` 中位数拆 `RCC2_high_AEC` vs `RCC2_low_AEC` 与 `netAnalysis_signalingRole_*`（匹配目录内 `RCC2_high/low_AEC_to_Merged_bubble.pdf`）；整理副本仅含前半段 `Retinoic_Acid_Metabolism` 划组。
- **`16.细胞轨迹/1.R` vs `trajectory_aec_monocle2_analysis.R`**：主目录脚本对 `high_AEC` 运行 `SCP::RunMonocle2`（`npcs=30, dims=1:20`）并比较 **State 1 vs State 2**；整理副本对全部 `AEC` 运行（`npcs=50, dims=1:30`）并比较 **State 1 vs State 5**（另附 `epithelial_pseudotime_monocle2_analysis.R`）；磁盘历史表 `pathway_diff_state1_vs_state.csv` 列名写作 `Avg_State4` 且脚本注释/轴标冲突，无法仅据表头绑定运行版本。
- **`17.RCC2基因功能探究/1.R`、`2.R` vs `rcc2_expression_group_comparison.R`**：主目录 `1.R` 对象为 `AA` `Mono/Mac`（`RCC2 > 0`），`2.R` 对象为 `AEC`（`RCC2high/low AEC`）；整理副本 `rcc2_expression_group_comparison.R` 对象为 `Mono/Mac`。
- **其余角色界定**：`organized-copy` 另含 2 份表格/打包辅助脚本（`make_ml_summary_tables.py`、`make_github_release_snapshot.py`）；`historical` 91 份（含 `废弃/` 与 `16.细胞轨迹/废弃/` 及外部导入代码）与所有投稿文档、私有实验代谢组数据表、湿实验图像、编排图件均严格排除，不入 Wiki/Git。

### 规范家族去重与新增可复用实现（与历史脚本分述）

- **复用既有已验证规范家族**：[[methods/cell-quality-control]]、[[methods/batch-integration]]、[[methods/cell-clustering]]、[[methods/cell-type-annotation]]、[[methods/gene-set-scoring]]（`aucell-scrna-scoring`/`ssgsea-bulk-scoring`/`irgsea-multi-method-rra`）、[[methods/differential-expression]]、[[methods/gene-set-enrichment]]、[[methods/bulk-expression-preprocessing]]、[[methods/shap-explanation]]、[[methods/cell-cell-communication]]、[[methods/trajectory-inference]]、[[methods/dynamic-feature-analysis]]。
- **本次增量沉淀的新加固实现（非历史脚本等价复现，仅作非独立工程回放与方法规范验证）**：[[methods/molecular-subtyping-clustering]] 的 `consensus-cluster-pcoa-permanova`（自生成簇禁用循环 P 值，仅报 PAC、PCoA 排序与描述性距离 $R^2$）与 `ropls-oplsda-ordination`；[[methods/binary-ml-benchmark]] 的 `gmm-lr-subset-benchmark`（单层 CV 探索性选优，取消误导性 CI，双报全量与折内 EPV，仅验证输入键互斥与计算流程，未核供体独立，不估计泛化性能）；[[methods/coexpression-ppi-network]] 的 `hdwgcna-metacell-network`；[[methods/shap-explanation]] 的 R 端 `kernelshap-shapviz-export` 与 `lime-local-explanation`；[[methods/dynamic-feature-analysis]] 的 `mfuzz-soft-clustering`。后五者均用公开接口数据验证方法行为，不证明任何私有哮喘课题分析已重跑。
- **缺包/受限未验证缺口（不造空壳）**：`MetaboAnalystR`/`FELLA`（未装包且源数据为私有实验代谢组）、`DL-asthma.ipynb` PyTorch 深度学习分支（按原创存量整合约束未重训；公开 sonar 的 GP-20 小型 PyTorch 示例只证明训练日志导出流程，不代表该 notebook 分支已验证）。

<!-- user:start -->
<!-- user:end -->
