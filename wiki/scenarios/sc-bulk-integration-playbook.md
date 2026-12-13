---
type: scenario
id: sc-bulk-integration-playbook
title: 单细胞 × Bulk 多组学联合决策树（Playbook）
picks:
- id: methods/cell-type-annotation
  note: Step 1：单细胞注释与关键病变亚群锁定
- id: methods/differential-expression
  note: Step 2：提取关键亚群特异 Marker 与拟时序分支基因
- id: methods/gene-set-scoring
  note: Step 4A：ssGSEA / 反卷积将单细胞亚群丰度投射至 Bulk 队列
- id: methods/binary-ml-benchmark
  note: Step 4B：联合核心基因构建临床诊断/预后机器学习模型
- id: templates/km-paired-topbox-survminer
  note: Step 5：投射亚群评分/风险得分的 KM 生存分层（L2）
tags:
- multi-omics
- single-cell
- transcriptomics
- machine-learning
keywords:
- 单细胞与Bulk联合
- 反卷积
- 投射队列
- 细胞丰度预后
- 跨组学验证
summary: 连接单细胞机制发现与大样本 Bulk 临床队列验证的联合决策树：从单细胞关键亚群 Marker/轨迹基因出发，经交集收敛、Bulk 投射/反卷积与机器学习建模完成临床转化验证。
steps:
- id: scbulk-step-1-anchor
  step: 1
  title: 单细胞图谱锁定疾病关联关键亚群
  method_id: cell-type-annotation
  when: 通过单细胞比例 Ro/e 或主题基因集打分锁定 1-2 个核心病变亚群时
  inputs: []
  outputs:
  - scrna-annotated-cells
  interface: scrna-annotated-cells
  templates:
  - methods/cell-type-annotation
  - templates/cell-prop-flow-bar
  next_steps:
  - scbulk-step-2-signature
- id: scbulk-step-2-signature
  step: 2
  title: 提取亚群特异 Marker 与动态驱动基因集
  method_id: differential-expression
  when: 提取单细胞核心亚群高表达特异 Marker、高/低活差异基因或拟时序终末基因时
  inputs:
  - scrna-annotated-cells
  outputs:
  - deg-result-table
  interface: deg-result-table
  templates:
  - methods/differential-expression
  - methods/dynamic-feature-analysis
  - templates/seurat-faceted-multibox-dotplot
  next_steps:
  - scbulk-step-2b-lodo-signature-validation
  - scbulk-step-3-converge
  preconditions:
  - 提取用于 Bulk 投射的单细胞亚群特征基因时，须剔除核糖体、线粒体及通用细胞周期基因，避免非特异背景污染亚群丰度代理
  - 从 GAM 曲线筛 Bulk 签名时预先确定方向、最小效应和常见背景基因过滤规则。
- id: scbulk-step-2b-lodo-signature-validation
  step: 2
  title: （可选）单细胞跨数据集 LODO 折内特征签名稳健性验证
  method_id: binary-ml-benchmark
  when: 具备多个独立单细胞数据集与供体标识，需在向 Bulk 投射前先做跨队列零泄漏签名泛化检验时
  inputs:
  - scrna-annotated-cells
  requires:
  - scrna-annotated-cells
  outputs:
  - ml-multi-cohort-auc-matrix
  interface: ml-multi-cohort-auc-matrix
  templates:
  - methods/binary-ml-benchmark
  next_steps:
  - scbulk-step-3-converge
  preconditions:
  - 调用 lodo-infold-signature-benchmark 严格在每个训练折内重算正性 Marker 与非目标谱系排斥集，强断言 donor_overlap
    == 0，使用顺序无关并列安全 PRROC AUPRC，并按 label_mode 显式区分 in_atlas_signature_replay 与 independent_external_label。
- id: scbulk-step-3-converge
  step: 3
  title: 单细胞核心基因与 Bulk 差异/模块基因取交集
  when: 将单细胞候选基因与 Bulk DEG/WGCNA 交叉验证，选出跨组学稳定改变的核心基因时
  inputs:
  - deg-result-table
  outputs:
  - candidate-biomarker-list
  interface: candidate-biomarker-list
  templates:
  - templates/irgsea-activated-upset
  next_steps:
  - scbulk-step-4-project
  preconditions:
  - 若 Bulk 差异分析涉及跨队列正常对照（如 GTEx vs TCGA），必须先拆源核查批次与组织匹配度，再与单细胞 Marker 取交集
- id: scbulk-step-4-project
  step: 4
  title: Bulk 队列亚群丰度投射与临床建模
  method_id: regression-resampling-evaluation
  when: 用 ssGSEA 评估单细胞亚群特征在 Bulk 的浸润丰度，或训练多队列预后/诊断模型时
  inputs:
  - candidate-biomarker-list
  outputs:
  - model-prediction-shap
  interface: model-prediction-shap
  templates:
  - methods/gene-set-scoring
  - methods/molecular-subtyping-clustering
  - methods/immune-infiltration-tme
  - methods/binary-ml-benchmark
  - methods/shap-explanation
  next_steps:
  - scbulk-step-5-validate
  preconditions:
  - 基于交集基因构建临床预测模型必须执行折内防泄漏嵌套交叉验证（预处理/筛特征/调参全在训练折内）并先核实跨队列供体独立性（严禁跨训练与外部验证队列联合执行 ComBat，输入键互斥不等于供体互斥）；小规模候选基因集（<=
    12）选用 binary-ml-benchmark 的 gmm-lr-subset-benchmark 仅限单层 CV 探索性排名与输入键互斥回放，不估计泛化性能（需泛化估计时须将选子集、GMM
    与阈值整体放入外层嵌套 CV）
- id: scbulk-step-5-validate
  step: 5
  title: 外部临床队列生存验证与微环境关联
  when: 在独立验证集展示投射亚群/风险模型的 KM 分层、Time-ROC 及与免疫细胞相关性时
  inputs:
  - model-prediction-shap
  outputs:
  - model-prediction-shap
  interface: model-prediction-shap
  templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
  - templates/ml-single-roc-bootstrap-ci
  - methods/survival-prognosis-analysis
  next_steps: []
  preconditions:
  - 仅在独立随访队列可用且发现集参数锁定时进入外部预测验证。
- id: scbulk-step-4-deconvolve
  step: 4
  title: BayesPrism 反卷积估计连续细胞丰度
  method_id: immune-infiltration-tme
  when: 已有原始或重建的整数 Bulk counts 与带细胞亚群标签的单细胞参考时，调用 bayesprism-bulk-deconv。
  inputs:
  - bulk-raw-integer-counts
  - scrna-raw-integer-counts
  - scrna-annotated-cells
  requires:
  - bulk-raw-integer-counts
  - scrna-raw-integer-counts
  - scrna-annotated-cells
  outputs:
  - bulk-cell-abundance-table
  interface: bulk-cell-abundance-table
  templates:
  - methods/immune-infiltration-tme
  next_steps:
  - scbulk-step-5-cox-association
  preconditions:
  - 核对原发样本、基因 ID 与参考标签，显式传 input_scale=raw_counts。预指定目标与反卷积特征重叠时，剔除后重跑并冻结逐样本分组。
  - Bulk 计数绑定基因×样本矩阵。单细胞原始计数绑定基因×细胞参考矩阵，按唯一 cell_id 对齐细胞亚群标签。
  - theta 长表以 (sample_id, cell_type) 唯一。sample_id 沿用 Bulk 计数列键，与随访表 sample_id 一一对应。
- id: scbulk-step-5-cox-association
  step: 5
  title: 单队列连续丰度与生存结局的 Cox 关联
  method_id: survival-prognosis-analysis
  when: 以同一 Bulk 队列的连续 theta 和个体随访运行 coxph-final-zph-rmst-tt-gate，衔接 clinical-prediction-survival
    的 cox-feature-selection 节点。
  inputs:
  - bulk-cell-abundance-table
  - survival-time-event-group
  requires:
  - bulk-cell-abundance-table
  - survival-time-event-group
  outputs:
  - subgroup-effect-table
  interface: subgroup-effect-table
  templates:
  - methods/survival-prognosis-analysis
  subtree: scenarios/clinical-prediction-survival
  next_steps: []
  preconditions:
  - 先筛选预指定亚群或转为每样本一行，再按唯一 sample_id 连接连续 theta、个体随访和协变量。禁止按行序或 group 连接。记录终模 PH、实际事件数与
    EPV。终模 PH 违背时恒定 HR 留空，分列 RMST 与时变效应。
- id: scbulk-step-4c-clinical-lm-hc3
  step: 4
  title: 连续临床活动度协变量校正多因素线性回归（OLS + HC3 森林表）
  method_id: regression-resampling-evaluation
  when: 将 Bulk 投射的亚群/通路评分与患者级连续临床活动度指标（如 DAS28、ESR、CRP）做年龄/性别协变量校正关联分析时
  inputs:
  - pathway-score-table
  - clinical-continuous-outcome-table
  requires:
  - pathway-score-table
  - clinical-continuous-outcome-table
  outputs:
  - linear-regression-forest-table
  interface: linear-regression-forest-table
  templates:
  - methods/regression-resampling-evaluation
  - templates/multivar-lm-adjusted-forest
  next_steps: []
  preconditions:
  - 必须以独立受试者/样本唯一键将 pathway-score-table（entity_id）与 clinical-continuous-outcome-table（sample_id，含连续临床结局及已声明协变量列）精确联接并完成患者级去重（严禁按行序拼接，缺失任一已声明协变量列立即报错拦截）。
  - 调用 multivar-lm-hc3-clinical-forest 执行连续结局线性模型时严禁套用二分类 EPV 规则（epv_applied=false），保留完整
    OLS/HC3 双口径结果 results，并通过显式同口径参数 forest_inference = "HC3" | "OLS"（默认 "HC3"）成套映射输出满足
    linear-regression-forest-table 契约的 forest_table（label/beta/lower/upper/p_value/fdr/n/null_value），直连
    templates/multivar-lm-adjusted-forest（已完成端到端实跑验通）；本分支独立于 model-prediction-shap。
- id: scbulk-step-4d-risk-gene-glm-epv
  step: 4
  title: 批量单因素二项式 Logistic GLM 风险基因筛查（精确 EPV 与分离门禁）
  method_id: binary-ml-benchmark
  when: 面向病例-对照二元临床队列对候选单细胞特征基因批量筛查正向风险基因时
  inputs:
  - candidate-biomarker-list
  - bulk-expression-case-control-table
  requires:
  - candidate-biomarker-list
  - bulk-expression-case-control-table
  outputs:
  - gene-risk-glm-screen-table
  interface: gene-risk-glm-screen-table
  templates:
  - methods/binary-ml-benchmark
  next_steps: []
  preconditions:
  - 必须以唯一 sample_id 键精确对齐 Bulk 表达矩阵与病例/对照表（bulk-expression-case-control-table）并按 candidate-biomarker-list
    筛取候选基因；原始二元结局 outcome01 严格限定为精确 {0, 1}（非二元或小数如 0.2/1.8 直接报错拒绝）。
  - 调用 binomial-glm-epv-separation-screen 按实际拟合 model.frame 精确计算 epv_fitted = min(n_ctrl,
    n_case) / df_predictors，强制分流 zero_variance、complete_separation 与 quasi_complete_separation
    特征并禁止其进入显著风险基因集合，输出逐基因效应表 gene-risk-glm-screen-table（不误用逐样本 binary-ml-predictions，亦独立于
    model-prediction-shap）。
---
# 单细胞 × Bulk 多组学联合决策树（Playbook）

## 什么时候用

- 单细胞数据样本量通常有限（几例到十几例），需要借助大样本 Bulk 临床队列（TCGA / GEO）验证发现的细胞亚群和基因是否具有人群稳健性与临床预后价值。
- 既支持“亚群基因集 ssGSEA 投射预后”，也支持“跨组学交集基因机器学习建模”。

## 首选组合

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[methods/cell-type-annotation|细胞类型注释]] | L2 | ready · 可用 | Step 1：单细胞注释与关键病变亚群锁定 |
| [[methods/differential-expression|差异表达分析]] | L2 | ready · 可用 | Step 2：提取关键亚群特异 Marker 与拟时序分支基因 |
| [[methods/gene-set-scoring|基因集与通路签名打分]] | L2 | ready · 可用 | Step 4A：ssGSEA / 反卷积将单细胞亚群丰度投射至 Bulk 队列 |
| [[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]] | L2 | ready · 可用 | Step 4B：联合核心基因构建临床诊断/预后机器学习模型 |
| [[templates/km-paired-topbox-survminer|双栏顶框分层KM生存曲线]] | L2 | ready · 可用 | Step 5：投射亚群评分/风险得分的 KM 生存分层（L2） |
<!-- facts:end -->

## 步进决策树（走一步看一步）

| 阶段 | 跨组学桥接动作 | 判断依据 | 标准中间表 | 推荐模版与配方 |
|---|---|---|---|---|
| **Step 1** | 单细胞锁定靶亚群 | 疾病组比例显著升高（Ro/e > 1）或主题打分最高 | `scrna-annotated-cells` | [[methods/cell-type-annotation]] · [[templates/cell-prop-flow-bar]] |
| **Step 2** | 提取亚群分子特征 | 筛选亚群高特异 Marker（`pct.1` 高、`pct.2` 低）或轨迹基因 | `deg-result-table` | [[methods/differential-expression]] · [[methods/dynamic-feature-analysis]] |
| **Step 2B（可选）** | 单细胞 LODO 折内特征验证 | 多数据集供体零重叠折内 `FindMarkers` + `AUCell` + 并列安全 `PRROC` AUPRC | `ml-multi-cohort-auc-matrix` | [[methods/binary-ml-benchmark]]（`lodo-infold-signature-benchmark`） |
| **Step 3** | 跨组学交集收敛 | 单细胞核心基因 ∩ Bulk DEG/WGCNA 关键模块 | `candidate-biomarker-list` |  ·  |
| **Step 4** | Bulk 投射与建模 | ssGSEA 量化 Bulk 中该亚群特征丰度，或构建 ML 风险模型 | `model-prediction-shap` |   · [[methods/shap-explanation]] |
| **Step 5** | 外部队列临床验证 | 验证高/低亚群丰度或风险组生存差异（KM/Time-ROC/相关性） | `model-prediction-shap` | [[templates/km-paired-topbox-survminer]] · [[templates/aligned-table-arrow-forest]] ·  |
| **Step 4 · BayesPrism** | 整数 counts 与带标签单细胞参考反卷积 | 保留逐样本连续 theta | `bulk-cell-abundance-table` | [[methods/immune-infiltration-tme]] |
| **Step 5 · Cox 关联** | 同一队列连续 theta 与随访联合建模 | 按样本键对齐，检查终模 PH | `subgroup-effect-table` | [[methods/survival-prognosis-analysis]] · [[scenarios/clinical-prediction-survival]] |
| **Step 4C（独立分支）** | 连续临床活动度协变量校正线性回归 | `pathway-score-table` + `clinical-continuous-outcome-table` 按受试者键联接去重；OLS + HC3 稳健 SE 与独立终点族 BH（禁套 EPV，不连 `model-prediction-shap`） | `linear-regression-forest-table` | [[methods/regression-resampling-evaluation]]（`multivar-lm-hc3-clinical-forest`） · [[templates/multivar-lm-adjusted-forest]] |
| **Step 4D（独立分支）** | 病例-对照批量二项式 GLM 风险基因筛查 | `candidate-biomarker-list` + `bulk-expression-case-control-table` 按样本键联接；精确 `model.frame` EPV 与 1D 分离门禁（输出逐基因效应表，独立于 `model-prediction-shap`） | `gene-risk-glm-screen-table` | [[methods/binary-ml-benchmark]]（`binomial-glm-epv-separation-screen`） |

## 注意

- 投射单细胞特征到 Bulk 时，尽量优先选取不受核糖体/管家基因干扰的细胞类型特异基因；避免把非特异性的通用细胞周期/应激基因直接当亚群丰度代理。
- **实操课题走线**：[[projects/2026-asthma-lactylation-scrna|哮喘单细胞与 Bulk 多队列乳酸代谢相关基因集、共识分型与机器学习诊断挖掘]]（历史跨数据集探索性比较，来源存在受试者重叠；新变体仅验证输入键互斥与计算流程，未核供体独立，不估计泛化性能）。

<!-- user:start -->
<!-- user:end -->
