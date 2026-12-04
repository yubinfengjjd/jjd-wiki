---
type: method
id: survival-prognosis-analysis
title: 生存分析与临床预后建模
status: ready
tags:
- survival-analysis
- diagnostic-roc
- transcriptomics
data_domains:
- clinical-prognosis
- bulk-transcriptomics
inputs:
- survival-time-event-group
outputs:
- subgroup-effect-table
- candidate-biomarker-list
render_bridges: []
source:
  kind: written
license: none
cite:
- 'Therneau TM, Grambsch PM. Modeling Survival Data: Extending the Cox Model. Springer,
  2000.'
- 'Kamarudin AN, et al. Time-dependent ROC curve analysis in medical research: current
  methods and applications. BMC Medical Research Methodology, 2017.'
- 'Vickers AJ, Elkin EB. Decision curve analysis: a novel method for evaluating prediction
  models. Medical Decision Making, 2006.'
favorite: false
method_kind: analysis
purposes:
- 生存与预后建模
summary: 面向单队列与多队列临床随访数据开展 Kaplan-Meier 生存分层（median/quartile/maxstat 最佳切点）、单/多因素 Cox
  比例风险回归以及 meta::metagen 多队列随机效应 HR Meta 合并森林图分析（2 套已验证 R 实现）。
data_contract:
  input: 个体随访生存表 survival-time-event-group（time, event, group）及可选临床协变量与候选基因表达/风险评分；event
    规范为 0=删失、1=结局事件。
  output: 亚组效应量汇总表 subgroup-effect-table（label, estimate, lower, upper, n, percent,
    p）与候选预后标志物表 candidate-biomarker-list。
implementations:
- id: cox-km-fixed-cutpoint
  title: 预设固定切点（median/quartile/external_fixed）Cox 与 KM 生存分层检验
  impl_tier: default
  language: R
  modality: Bulk / TCGA Clinical
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/cox_km_fixed_cutpoint.R:run_cox_km_fixed_cutpoint
  dependencies:
  - survival
  - stats
  verification: verification/cox-km-fixed-cutpoint.json
- id: cox-km-maxstat-exploratory
  title: 探索发现队列 maxstat 最优切点（含冻结切点与 Lau92/Bonferroni 校正）生存分层
  impl_tier: variant
  language: R
  modality: Bulk / TCGA Clinical
  source_paper: 2022-nirmal-melanoma-spatial
  entrypoint: code/cox_km_maxstat_exploratory.R:run_cox_km_maxstat_exploratory
  dependencies:
  - survival
  - maxstat
  - stats
  verification: verification/cox-km-maxstat-exploratory.json
- id: meta-prognosis-forest
  title: 原生 meta::metagen 多队列预后随机效应 Meta 分析
  impl_tier: variant
  language: R
  modality: Bulk / Multi-Cohort Clinical
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/meta_prognosis_forest.R:run_meta_prognosis
  dependencies:
  - meta
  verification: verification/meta-prognosis-forest.json
- id: coxph-final-zph-rmst-tt-gate
  title: 终模 PH 门禁与 RMST 时变效应
  impl_tier: variant
  language: R
  modality: Bulk RNA-seq
  source_paper: 2026-cai-brca-stromal
  entrypoint: code/coxph_final_zph_rmst_tt_gate.R:run_coxph_final_zph_rmst_tt_gate
  dependencies:
  - survival
  - stats
  verification: verification/coxph-final-zph-rmst-tt-gate.json
keywords:
- Kaplan-Meier
- Cox regression
- hazard ratio
- LASSO Cox
- time-dependent ROC
- nomogram
- DCA
- 生存分析
- 预后建模
- meta
- Meta分析
- 森林图
- metagen
- 多队列预后
- 最佳切点
figure_relations: []
next_steps:
- direction: 方向 1：预后模型重采样评估与 SHAP 可解释性归因
  when: 已构建连续风险评分或机器学习预后模型，需评估交叉验证稳定性及核心特征 SHAP 贡献时
  analysis_templates:
  - methods/regression-resampling-evaluation
  - methods/shap-explanation
  intermediate_interface: model-prediction-shap
  viz_templates:
  - templates/shap-beeswarm
  - templates/shap-importance-bar
  - templates/resampling-metric-box
  - templates/roe-centered-colorbar-heatmap
- direction: 方向 2：高低风险组间差异表达与生物学通路机制解析
  when: 按预后风险评分划分高低风险组后，解析两组间的差异驱动基因与富集信号通路时
  analysis_templates:
  - methods/differential-expression
  - methods/gene-set-enrichment
  intermediate_interface: deg-result-table
  viz_templates:
  - templates/libra-deltapct-volcano
- direction: 方向 3：风险分层与肿瘤免疫微环境浸润关联
  when: 评估高/低风险患者在免疫细胞浸润、免疫检查点或肿瘤微环境评分上的差异时
  analysis_templates:
  - methods/immune-infiltration-tme
  intermediate_interface: pathway-score-table
  viz_templates:
  - templates/borderless-violin-pointrange
- direction: 方向 4：Time-ROC、列线图校准与临床决策曲线（DCA）参考配方
  when: 需要补充多时间点 AUC、诺莫图校准曲线或净临床获益曲线以支撑临床转化评估时
  analysis_templates:
  - templates/ml-single-roc-bootstrap-ci
  - methods/survival-prognosis-analysis
  - templates/rmda-dual-axis-dca
  intermediate_interface: subgroup-effect-table
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
---
# 生存分析与临床预后建模

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Therneau TM, Grambsch PM. Modeling Survival Data: Extending the Cox Model. Springer, 2000.；Kamarudin AN, et al. Time-dependent ROC curve analysis in medical research: current methods and applications. BMC Medical Research Methodology, 2017.；Vickers AJ, Elkin EB. Decision curve analysis: a novel method for evaluating prediction models. Medical Decision Making, 2006.
- 标签：survival-analysis、diagnostic-roc、transcriptomics
- 分析用途：生存与预后建模
- 输入接口：[[interfaces/survival-time-event-group|个体随访生存表]]
- 输出接口：[[interfaces/subgroup-effect-table|亚组效应量汇总表]] · [[interfaces/candidate-biomarker-list|多算法筛选候选特征基因表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/aligned-table-arrow-forest|表图锁行截断箭头森林图]]（ready） · [[templates/scdist-perturbation-ci-forest|单细胞亚群扰动距离 95% 置信区间点须森林图（scDist风格）]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/survival-prognosis-analysis/code/cox_km_fixed_cutpoint.R](/files/wiki/methods/survival-prognosis-analysis/code/cox_km_fixed_cutpoint.R) · [methods/survival-prognosis-analysis/code/cox_km_maxstat_exploratory.R](/files/wiki/methods/survival-prognosis-analysis/code/cox_km_maxstat_exploratory.R) · [methods/survival-prognosis-analysis/code/coxph_final_zph_rmst_tt_gate.R](/files/wiki/methods/survival-prognosis-analysis/code/coxph_final_zph_rmst_tt_gate.R) · [methods/survival-prognosis-analysis/code/meta_prognosis_forest.R](/files/wiki/methods/survival-prognosis-analysis/code/meta_prognosis_forest.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：预后模型重采样评估与 SHAP 可解释性归因**（触发条件：已构建连续风险评分或机器学习预后模型，需评估交叉验证稳定性及核心特征 SHAP 贡献时；中间表：model-prediction-shap；分析模版：methods/regression-resampling-evaluation、methods/shap-explanation；可视化模版：templates/shap-beeswarm、templates/shap-importance-bar、templates/resampling-metric-box、templates/roe-centered-colorbar-heatmap）
  - **方向 2：高低风险组间差异表达与生物学通路机制解析**（触发条件：按预后风险评分划分高低风险组后，解析两组间的差异驱动基因与富集信号通路时；中间表：deg-result-table；分析模版：methods/differential-expression、methods/gene-set-enrichment；可视化模版：templates/libra-deltapct-volcano）
  - **方向 3：风险分层与肿瘤免疫微环境浸润关联**（触发条件：评估高/低风险患者在免疫细胞浸润、免疫检查点或肿瘤微环境评分上的差异时；中间表：pathway-score-table；分析模版：methods/immune-infiltration-tme；可视化模版：templates/borderless-violin-pointrange）
  - **方向 4：Time-ROC、列线图校准与临床决策曲线（DCA）参考配方**（触发条件：需要补充多时间点 AUC、诺莫图校准曲线或净临床获益曲线以支撑临床转化评估时；中间表：subgroup-effect-table；分析模版：templates/ml-single-roc-bootstrap-ci、methods/survival-prognosis-analysis、templates/rmda-dual-axis-dca；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

对带有随访时间与结局事件（OS、PFS、DFS、RFS 等）的临床队列进行生存分层比较（Kaplan-Meier 与 log-rank 检验）、风险因素回归建模（单因素/多因素 Cox 比例风险模型、LASSO-Cox 与多算法预后组合）、亚组效应量森林图汇总，以及时间依赖 ROC、列线图校准和临床决策曲线（DCA）验证。

## 适用

- 拥有清晰随访起点、随访时长 `time`、明确二分类删失/事件编码 `event`（0/1）及独立外部验证队列（或严格划分的训练/验证集）的临床研究。
- 验证比例风险（PH）假定基本成立的 Cox 回归；若存在交叉生存曲线（非比例风险），应改用 RMST 或分段分析。
- 评估连续生物标志物或风险评分在性别、年龄、临床分期等关键临床亚组中的效应稳健性。

## 不适用

- **忽略比例风险假定与竞争风险**：曲线明显交叉仍机械报告 log-rank P 值，或存在高比例竞争死亡事件却直接按普通删失处理。
- **训练集泄露与过拟合**：在全队列上搜索最佳 cutoff（`surv_cutpoint`）或用全队列做 LASSO 选基因后再在同批数据上宣称高 C-index / AUC。
- **混淆删失编码**：将 `1/2` 编码直接喂给期望 `0/1` 编码的模板或函数。

## 输入

读取标准输入接口 [[interfaces/survival-time-event-group|个体随访生存表]]（`time`、`event`、`group`），建模阶段通常还需结合样本临床协变量（分期、年龄、治疗方式）与规范化基因表达矩阵或风险评分。

## 怎么做

1. **随访数据清洗与划分**：统一随访时间单位与 `event`（0/1）编码；在特征筛选前严格锁定训练集与外部/留出验证集边界。
2. **单因素筛查与正则化建模**：在训练集内开展单因素 Cox 回归、LASSO-Cox 或多算法生存机器学习（如 RSF、SuperPC、StepCox）筛选特征并固定模型权重，冻结风险评分公式。
3. **独立队列分层与临床效用检验**：在验证集计算风险评分、绘制 KM 曲线与风险表，并用 Time-ROC、多因素 Cox（检验独立预后价值）、列线图校准曲线及 DCA 评估临床净获益。
4. **亚组异质性分析与输出**：在各临床亚组内分别拟合 Cox 模型并计算交互检验 P 值，汇总为 `subgroup-effect-table` 与 `candidate-biomarker-list`。

## 代码

本目录已封装独立可运行的 R 实现（已通过 `verify-method` 实跑 Nirmal 2022 真实 TCGA-SKCM 120 例临床队列并附 SHA256 收据，依赖声明见 `runtime.json`）：

- `cox-km-fixed-cutpoint`（`default`, R, Bulk / TCGA Clinical）：`code/cox_km_fixed_cutpoint.R:run_cox_km_fixed_cutpoint`，面向确认性推断的预设固定切点生存分层（支持 `median`、`quartile` 与外部锁定 `external_fixed`，严禁队列内搜索最优切点）。
- `cox-km-maxstat-exploratory`（`variant`, R, Bulk / TCGA Clinical）：`code/cox_km_maxstat_exploratory.R:run_cox_km_maxstat_exploratory`，仅限发现队列的探索性 `maxstat` 最优切点搜索，输出 `frozen_cutpoint` 与 Lau92 / Bonferroni 校正 P 值（零有效候选切点直接报错，禁静默退回中位数）。

多类扩展生存与临床模型流程亦可参考已收录源码配方：

## 输出

- [[interfaces/subgroup-effect-table|亚组效应量汇总表]]：含 `label`、`estimate`、`lower`、`upper`、`n`、`percent`、`p`。
- [[interfaces/candidate-biomarker-list|多算法筛选候选特征基因表]]：含 `gene`、`source_module`、`selection_methods`、`importance_score`。

## 知识关联检查

已核对关联模板  与 ：
- `km-paired-topbox-survminer` 读取 `survival-time-event-group`（位于本方法 `inputs` 而非 `outputs`），故严格登记为 `adaptable`（经分析阶段完成分层并导出规范 0/1 随访分组表后接入，不可误标为 `direct`）。
- `aligned-table-arrow-forest` 读取 `subgroup-effect-table`（位于本方法 `outputs`），契约直接对齐，故登记为 `direct`（当前 `verification.state: not_run`，尚未执行真实课题分析→出图联调）。

## 使用记录

<!-- user:start -->
<!-- user:end -->


## 乳腺癌基质复刻方法与复用边界

连续丰度先转 Z-score，以实际终模计算 n、events、df 与 EPV。再检验目标项比例风险，违背时恒定 HR 留空。`rmst_5yr_diff_days → rmst_diff_5yr` 是未校正中位分组差，`tt_time_slope_loghr → tt_slope` 是协变量校正的时变 log-HR 斜率，分别解释。
