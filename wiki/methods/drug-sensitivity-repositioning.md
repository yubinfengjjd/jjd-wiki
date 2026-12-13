---
type: method
id: drug-sensitivity-repositioning
title: 药物敏感性预测、CMap 重定位与靶点关联分析
status: ready
tags:
- computational-drug-design
- network-pharmacology
- transcriptomics
data_domains:
- bulk-transcriptomics
- multi-omics
- drug-design
inputs:
- bulk-de-table
- candidate-biomarker-list
outputs:
- subgroup-effect-table
render_bridges: []
source:
  kind: written
license: none
cite:
- Subramanian A, et al. A Next Generation Connectivity Map (CMap) L1000 Platform and
  the First 1,000,000 Profiles. Cell, 2017.
- 'Maeser D, Gruener RF, Huang RS. oncoPredict: an R package for predicting in vivo
  or cancer patient drug response and biomarkers from cell line screening data. Briefings
  in Bioinformatics, 2021.'
- 'Geeleher P, Cox NJ, Huang RS. pRRophetic: an R package for prediction of clinical
  chemotherapeutic response from tumor gene expression levels. PLoS ONE, 2014.'
favorite: false
method_kind: analysis
purposes:
- 差异与功能分析
- 靶点发现与药敏重定位
summary: 基于体外细胞系药敏特征库（GDSC/CTRP/PRISM）、Bulk 队列 pRRophetic 岭回归药敏预测、单细胞药敏重定位模拟（beyondcell
  PSc）及 DepMap CRISPR 基因依赖性验证预测细胞亚群与分子分型的治疗脆弱性；已内置原生 R beyondcell 单细胞与 pRRophetic
  Bulk CTRP 两条可执行实现。
data_contract:
  input: 组间差异基因表达特征 bulk-de-table（供 CMap 富集）、临床队列标准化表达谱（供 pRRophetic/oncoPredict 药敏预测）及候选靶点基因
    list candidate-biomarker-list。
  output: subgroup-effect-table（各亚组/高风险组预测药物反应差异统计量，或 CMap 化合物逆转富集评分与机制 MoA）。
keywords:
- CMap
- drug sensitivity
- pRRophetic
- oncoPredict
- GDSC
- CTRP
- drug repositioning
- 药敏预测
- 药物重定位
- beyondcell
- 单细胞药敏
- 药敏模拟
- 虚拟筛选
- 虚拟细胞
- DepMap
- CRISPR
- in silico
- 治疗靶点
figure_relations:
- figure: templates/notched-box-violin-jitter
  compatibility: adaptable
  reason: 按分组比较逐样本预测药敏指标（如 pRRophetic/oncoPredict 预测 IC50/AUC，对应上游两组示例 est.ic50 ×
    DNAmAge）时，可将逐样本值映射为 group-continuous-values 并可选附上游预计算 slice-group-stats，由本模板同图展示小提琴、凹口箱线、逐样本黑框散点与
    P 值标注；模板不重算预测值或检验，不接受聚合摘要表 subgroup-effect-table。
  prerequisites:
  - 须导出逐样本原尺度预测药敏值（非聚合效应量摘要），在 style.ylab / style.unit 注明指标口径，不把体外细胞系回归预测等同于临床给药有效率。
  adaptation: 将逐样本预测表的分组列与单药物敏感性列经 rwiki render --bindings 映射为 (group, value)，可选附同源预计算
    slice-group-stats.csv。
  evidence:
  - methods/drug-sensitivity-repositioning.md#输出
  - templates/notched-box-violin-jitter/spec.json
  - interfaces/group-continuous-values.md
  - interfaces/slice-group-stats.md
  verification:
    state: not_run
    scope: 2026-12-13 核对逐样本药敏语义与模板接口契约，并已用两组 est.ic50 真实示例与同源预计算 Wilcoxon 统计通过回放；尚未执行方法→绘图端到端课题联调。
    evidence: []
next_steps:
- direction: 方向 1：联合高风险亚组生存特征筛选获益人群
  when: 验证候选药物敏感组或目标基因抑制表型与患者临床预后的关系时
  analysis_templates:
  - methods/survival-prognosis-analysis
  intermediate_interface: survival-time-event-group
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
- direction: 方向 2：探索候选药物靶点在共表达/PPI 网络中的拓扑位置
  when: 进一步分析敏感药物对应靶蛋白在核心互作模块或信号通路中的协同调控角色时
  analysis_templates:
  - methods/coexpression-ppi-network
  - methods/gene-set-enrichment
  intermediate_interface: highlight-gene-sets
  viz_templates: []
implementations:
- id: beyondcell-scrna-drug
  title: 原生 beyondcell 单细胞药敏特征打分与覆盖度质控
  impl_tier: default
  language: R
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/beyondcell_scrna_drug.R:run_beyondcell_drug
  dependencies:
  - beyondcell
  - utils
  verification: verification/beyondcell-scrna-drug.json
- id: ctrp-prrophetic-bulk-drug
  title: 原生 pRRophetic Bulk 队列 CTRP 岭回归药敏预测与亚组关联分析
  impl_tier: variant
  language: R
  modality: bulk-RNA
  source_paper: 2025-sun-hcc-cacnb1
  entrypoint: code/ctrp_prrophetic_bulk_drug.R:run_ctrp_prrophetic_bulk_drug
  dependencies:
  - pRRophetic
  - stats
  - utils
  verification: verification/ctrp-prrophetic-bulk-drug.json
---
# 药物敏感性预测、CMap 重定位与靶点关联分析

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Subramanian A, et al. A Next Generation Connectivity Map (CMap) L1000 Platform and the First 1,000,000 Profiles. Cell, 2017.；Maeser D, Gruener RF, Huang RS. oncoPredict: an R package for predicting in vivo or cancer patient drug response and biomarkers from cell line screening data. Briefings in Bioinformatics, 2021.；Geeleher P, Cox NJ, Huang RS. pRRophetic: an R package for prediction of clinical chemotherapeutic response from tumor gene expression levels. PLoS ONE, 2014.
- 标签：computational-drug-design、network-pharmacology、transcriptomics
- 分析用途：差异与功能分析、靶点发现与药敏重定位
- 输入接口：[[interfaces/bulk-de-table|bulk 差异表达结果表]] · [[interfaces/candidate-biomarker-list|多算法筛选候选特征基因表]]
- 输出接口：[[interfaces/subgroup-effect-table|亚组效应量汇总表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/aligned-table-arrow-forest|表图锁行截断箭头森林图]]（ready） · [[templates/scdist-perturbation-ci-forest|单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/drug-sensitivity-repositioning/code/beyondcell_scrna_drug.R](/files/wiki/methods/drug-sensitivity-repositioning/code/beyondcell_scrna_drug.R) · [methods/drug-sensitivity-repositioning/code/ctrp_prrophetic_bulk_drug.R](/files/wiki/methods/drug-sensitivity-repositioning/code/ctrp_prrophetic_bulk_drug.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：联合高风险亚组生存特征筛选获益人群**（触发条件：验证候选药物敏感组或目标基因抑制表型与患者临床预后的关系时；中间表：survival-time-event-group；分析模版：methods/survival-prognosis-analysis；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）
  - **方向 2：探索候选药物靶点在共表达/PPI 网络中的拓扑位置**（触发条件：进一步分析敏感药物对应靶蛋白在核心互作模块或信号通路中的协同调控角色时；中间表：highlight-gene-sets；分析模版：methods/coexpression-ppi-network、methods/gene-set-enrichment；可视化模版：无）

- 方法配图关系（语义审查）：
  - [[templates/notched-box-violin-jitter|凹口箱线小提琴与黑框抖动散点对比图]]（draft）：需要适配（adaptable）；调用验证：not_run；范围：2026-12-13 核对逐样本药敏语义与模板接口契约，并已用两组 est.ic50 真实示例与同源预计算 Wilcoxon 统计通过回放；尚未执行方法→绘图端到端课题联调。
    - 依据：按分组比较逐样本预测药敏指标（如 pRRophetic/oncoPredict 预测 IC50/AUC，对应上游两组示例 est.ic50 × DNAmAge）时，可将逐样本值映射为 group-continuous-values 并可选附上游预计算 slice-group-stats，由本模板同图展示小提琴、凹口箱线、逐样本黑框散点与 P 值标注；模板不重算预测值或检验，不接受聚合摘要表 subgroup-effect-table。；前提：须导出逐样本原尺度预测药敏值（非聚合效应量摘要），在 style.ylab / style.unit 注明指标口径，不把体外细胞系回归预测等同于临床给药有效率。；适配：将逐样本预测表的分组列与单药物敏感性列经 rwiki render --bindings 映射为 (group, value)，可选附同源预计算 slice-group-stats.csv。
    - 关系证据：methods/drug-sensitivity-repositioning.md#输出；templates/notched-box-violin-jitter/spec.json；interfaces/group-continuous-values.md；interfaces/slice-group-stats.md；运行证据：无
<!-- facts:end -->

## 用途

将转录组分子分型、高/低风险分组或疾病差异表达特征转化为治疗敏感性假设：通过细胞系药物筛选参考库（GDSC / CTRP / PRISM）估算组织队列的体外药物半数抑制浓度趋势（`oncoPredict`/`pRRophetic`），或通过 CMap 查询可逆转疾病基因表达谱的潜在候选小分子与作用机制（MoA）。

## 适用

- 已经完成差异表达分析（具备高质量 Top 150 上/下调基因签名）用于 CMap 化合物检索与泛癌化合物 MoA 汇总。
- 拥有标准化组织 RNA-seq/芯片表达谱且平台基因覆盖度满足药敏训练集要求的亚组药物反应比较。

## 不适用

- **将细胞系回归模型预测值直接当成真实临床有效率或具体给药剂量（IC50 绝对值）**。
- **跨瘤种混杂对比而未校正组织谱系效应或样本质量**。
- **输入基因签名过短或随机噪声基因导致 CMap 富集结果不可重复**。

## 输入

关联 [[interfaces/bulk-de-table|Bulk 差异表达结果表]]（上下调特征基因签名）、[[interfaces/candidate-biomarker-list|核心候选标志物列表]] 以及统一归一化的临床队列与药物参考表达矩阵。

## 怎么做

1. **特征构建或药敏建模**：CMap 分支提取差异显著的上下调基因（通常各 100–150 个）提交 CLUE/CMap 查询连接分数（Connectivity Score）及 MoA 分类；药敏分支确保测试队列与 GDSC/CTRP 训练集基因交集并做均值中心化处理后运行岭回归预测。
2. **组间差异检验**：按分子亚型、风险分组或关键基因高低表达对比各组预测敏感性与药物-靶点相关性（Wilcoxon + FDR 校正）。
3. **多证据交叉**：筛选在 CMap 负相关逆转强、组间 IC50/AUC 预测差异显著且具备蛋白靶点关联证据的候选药物。

## 代码

已内置两条独立可执行的原生 R 实现分枝（均带隔离验证夹具与 `params_used` 收据）：
- **单细胞药敏打分（`beyondcell-scrna-drug`）**：`code/beyondcell_scrna_drug.R:run_beyondcell_drug`，面向 `scRNA-seq` 计数矩阵执行原生 `beyondcell::bcScore()` 药敏特征打分。
- **Bulk 队列 CTRP 药敏预测（`ctrp-prrophetic-bulk-drug`）**：`code/ctrp_prrophetic_bulk_drug.R:run_ctrp_prrophetic_bulk_drug`，面向 `bulk-RNA` 表达矩阵调用原生 `pRRophetic::calcPhenotype()`（默认 `batch_correct="eb"`、`power_transform=TRUE`、`fdr_method="BH"`、`min_overlap_genes=200L`），输出按完整可检药家族校正的 Pearson/Wilcoxon 关联表与 `direction_note = "CTRP lower predicted AUC = higher sensitivity"`。

## 输出

输出 [[interfaces/subgroup-effect-table|分组药物敏感性与富集效应表]]，同时记录参考药敏库版本、基因匹配比例与计算假设边界。

## 参数

- `drug_reference`：GDSC1 / GDSC2 / CTRP / PRISM / CMap L1000。
- `signature_size`：CMap 上下调输入基因数阈值。
- `batch_correct`（`batchCorrect`）：原生 `pRRophetic::homogenizeData()` 支持的批次校正方式，严格限定 `eb`（ComBat 经验贝叶斯，默认）/ `qn`（分位数归一化）/ `none`（不校正），传入不支持取值在拟合前显式报错。
- `remove_low_varying_genes` 与基因计数口径：`params_used` 中的 `n_genes_overlap` 为训练/测试矩阵原始基因名交集数，`n_genes_pre_prrophetic_positive_var`（同 `n_genes_effective`）为进入 `pRRophetic::calcPhenotype()` 前在双队列均具正方差的基因数；随后 `pRRophetic` 内部按 `remove_low_varying_genes`（默认 `0.2`）调用 `doVariableSelection()` 剔除低方差基因再拟合岭回归。

## 上一步 / 下一步

- 上一步通常衔接 [[methods/differential-expression]]、[[methods/molecular-subtyping-clustering]] 或 [[methods/survival-prognosis-analysis]]；下游可接入 [[methods/coexpression-ppi-network]] 与 [[methods/gene-set-enrichment]]。

## 知识关联检查

已核对输入接口 [[interfaces/bulk-de-table]]、[[interfaces/candidate-biomarker-list]] 与输出接口 [[interfaces/subgroup-effect-table]] 的命名一致；同时明确区分细胞系回归预测值与真实临床药效证据边界。2026-12-13：补充核对 [[templates/notched-box-violin-jitter]]（消费 [[interfaces/group-continuous-values]] 与可选 [[interfaces/slice-group-stats]]），建立 `adaptable` 关系用于逐样本预测药敏分布与预计算 P 值展示（须由逐样本表映射，不能直接消费 `subgroup-effect-table` 摘要）。

## 使用记录

<!-- user:start -->
<!-- user:end -->
