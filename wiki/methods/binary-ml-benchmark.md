---
type: method
id: binary-ml-benchmark
title: 二分类机器学习多算法组合基准与嵌套防泄漏泛化评估
status: ready
tags:
- 机器学习
- 实验统计
data_domains:
- bulk-transcriptomics
- clinical-prognosis
inputs: []
outputs: []
render_bridges: []
source:
  kind: written
license: CC-BY-NC-ND-4.0
cite:
- 'Sun J, et al. AI-driven multi-omics identifies SPP1+ tumor-associated macrophages
  as a therapeutic target and predicts lymph node metastasis in papillary thyroid
  cancer. npj Precision Oncology, 2026;10:452. DOI: 10.1038/s41698-026-01774-7.'
- 'Scrucca L, Fop M, Murphy TB, Raftery AE. mclust 5: Clustering, Classification and
  Density Estimation Using Gaussian Finite Mixture Models. The R Journal, 2016;8(1):289-317.
  PMID: 27818791.'
favorite: false
method_kind: analysis
purposes:
- 模型评价
summary: 面向临床二分类结局（如淋巴结转移 pN1 vs pN0）执行患者级零交集分层划分、折内独立标准化与向量化 Rao 稳定性特征筛选、多算法组合嵌套交叉验证选型、固定方向
  pROC 评估（levels=c(0,1), direction="<" 杜绝 AUC 翻转）及折外冻结 Youden 阈值泛化验证（含患者级 Bootstrap
  95% CI）。
data_contract:
  input: 含唯一 patient_id、二元结局 label (0/1) 及候选基因/生物标志物数值特征的宽表（每行一名患者）。
  output: 多算法组合基准汇总表（nested OOF / train / test AUROC）、独立冻结泛化摘要表（冻结阈值、AUROC 与 Bootstrap
    95% CI、Sens/Spec/Acc、零患者交集验证）及逐样本验证预测概率表。
implementations:
- id: nested-cv-ml-benchmark
  title: 患者级零泄漏嵌套 CV 多算法二分类基准与冻结阈值评估
  impl_tier: default
  language: R
  modality: Bulk RNA-seq / Microarray
  source_paper: pmc13788201
  entrypoint: code/nested_cv_ml_benchmark.R:run_nested_cv_ml_benchmark
  dependencies:
  - glmnet
  - mboost
  - randomForest
  - MASS
  - naivebayes
  - xgboost
  - pROC
  - stats
  - utils
  verification: verification/nested-cv-ml-benchmark.json
- id: lodo-infold-signature-benchmark
  title: 零泄漏 Leave-One-Dataset-Out（LODO）折内单细胞签名重建与 AUCell/PRROC 泛化基准
  impl_tier: variant
  language: R
  modality: scRNA-seq
  source_paper: 2026-wang-arthritis-cnbp
  entrypoint: code/lodo_infold_signature_benchmark.R:run_lodo_infold_signature_benchmark
  dependencies:
  - Seurat
  - AUCell
  - pROC
  - PRROC
  - Matrix
  - stats
  verification: verification/lodo-infold-signature-benchmark.json
- id: binomial-glm-epv-separation-screen
  title: 批量单因素二项式 Logistic GLM 风险基因筛查（精确拟合 EPV 与 1D 分离门禁）
  impl_tier: variant
  language: R
  modality: Bulk RNA-seq / Microarray
  source_paper: 2026-wang-arthritis-cnbp
  entrypoint: code/binomial_glm_epv_separation_screen.R:run_binomial_glm_epv_separation_screen
  dependencies:
  - stats
  verification: verification/binomial-glm-epv-separation-screen.json
- id: gmm-lr-subset-benchmark
  title: 穷举子集二项式 Logistic 回归单层 CV 探索性选优与原生 mclust GMM 聚类（输入键互斥回放，不估计泛化性能）
  impl_tier: variant
  language: R
  modality: Bulk RNA-seq / Microarray
  source_paper: 2026-asthma-lactylation-scrna
  entrypoint: code/gmm_lr_subset_benchmark.R:run_gmm_lr_subset_benchmark
  dependencies:
  - mclust
  - pROC
  - stats
  - utils
  verification: verification/gmm-lr-subset-benchmark.json
keywords:
- machine learning
- binary classification
- nested CV
- 111 combinations
- anti-leakage
- Youden threshold
- glmBoost
- randomForest
- xgboost
- 二分类基准
- 嵌套交叉验证
- 防泄漏
figure_relations: []
next_steps:
- direction: 方向 1：最优分类模型的 SHAP 可解释性归因
  when: 经嵌套交叉验证与冻结泛化锁定最优二分类模型后，量化各关键标志基因对个体转移概率的边际贡献时
  analysis_templates:
  - methods/shap-explanation
  intermediate_interface: model-prediction-shap
  viz_templates:
  - templates/shap-beeswarm
  - templates/shap-importance-bar
- direction: 方向 2：预测风险分层与队列预后生存验证
  when: 将冻结模型输出的二分类风险概率投射至临床随访队列评估 OS/PFI 预后价值时
  analysis_templates:
  - methods/survival-prognosis-analysis
  intermediate_interface: survival-time-event-group
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
---
# 二分类机器学习多算法组合基准与嵌套防泄漏泛化评估

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：CC-BY-NC-ND-4.0
- 引用：Sun J, et al. AI-driven multi-omics identifies SPP1+ tumor-associated macrophages as a therapeutic target and predicts lymph node metastasis in papillary thyroid cancer. npj Precision Oncology, 2026;10:452. DOI: 10.1038/s41698-026-01774-7.；Scrucca L, Fop M, Murphy TB, Raftery AE. mclust 5: Clustering, Classification and Density Estimation Using Gaussian Finite Mixture Models. The R Journal, 2016;8(1):289-317. PMID: 27818791.
- 标签：机器学习、实验统计
- 分析用途：模型评价
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/binary-ml-benchmark/code/binomial_glm_epv_separation_screen.R](/files/wiki/methods/binary-ml-benchmark/code/binomial_glm_epv_separation_screen.R) · [methods/binary-ml-benchmark/code/gmm_lr_subset_benchmark.R](/files/wiki/methods/binary-ml-benchmark/code/gmm_lr_subset_benchmark.R) · [methods/binary-ml-benchmark/code/lodo_infold_signature_benchmark.R](/files/wiki/methods/binary-ml-benchmark/code/lodo_infold_signature_benchmark.R) · [methods/binary-ml-benchmark/code/nested_cv_ml_benchmark.R](/files/wiki/methods/binary-ml-benchmark/code/nested_cv_ml_benchmark.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：最优分类模型的 SHAP 可解释性归因**（触发条件：经嵌套交叉验证与冻结泛化锁定最优二分类模型后，量化各关键标志基因对个体转移概率的边际贡献时；中间表：model-prediction-shap；分析模版：methods/shap-explanation；可视化模版：templates/shap-beeswarm、templates/shap-importance-bar）
  - **方向 2：预测风险分层与队列预后生存验证**（触发条件：将冻结模型输出的二分类风险概率投射至临床随访队列评估 OS/PFI 预后价值时；中间表：survival-time-event-group；分析模版：methods/survival-prognosis-analysis；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

针对肿瘤转移、治疗响应或疾病诊断等临床二分类问题，建立严格防泄漏的多算法组合建模与独立泛化评估基准（支持单算法与特征选择器+分类器两阶段组合，覆盖原文 12 类算法 × 111 组合范式），避免全队列联合标准化、特征筛选泄漏与 ROC 方向自动翻转等常见偏差。

## 适用

- 具备明确二元金标准结局（0/1）且样本已完成患者级去重与标签核验（剔除 pNX/缺失）的转录组或临床特征队列。
- 需要公平比较多种线性/正则化/树集成/贝叶斯/梯度提升算法并输出可迁移至新患者的冻结阈值与 95% CI 时。

## 不适用

- **跨队列联合做 Z-score 或 ComBat 批校正后再划分训练/测试集**（存在严重数据泄漏）。
- **在整份训练集完成单因素特征筛选后再拿回同一训练集做交叉验证**（导致 CV AUROC 虚高）。
- **外部跨平台队列存在未校准尺度漂移却直接宣称外部特异度可直接临床落地**（须显式区分单样本安全参考变换与整批依赖探索对照，并如实报告冻结阈值下的特异度）。

## 输入

患者级特征宽表：`patient_id`（唯一患者标识）、`label`（0=对照/pN0，1=事件/pN1）及数值特征列。

## 怎么做

1. **患者级分层划分**：在任何填补、标准化或特征筛选之前，按 `patient_id` 执行分层 7:3 划分，断言训练/测试患者零交集。
2. **嵌套 CV 内层防泄漏**：在训练集内做 $K$ 折交叉验证，每折内层训练集独立拟合中位数填补、均值/标准差缩放器与向量化 Rao Score Test 稳定性特征筛选，折外预测（OOF）严格不碰验证折信息。
3. **固定 ROC 方向与阈值冻结**：所有 `pROC::roc` 调用强制锁定 `levels = c(0, 1), direction = "<"`（概率越高越倾向正类，严禁 `direction="auto"` 将 `AUC < 0.5` 翻转为 `1 - AUC`）；按 OOF AUROC 选型并基于 OOF 预测锁定 Youden 指数阈值，原值冻结应用至独立测试集与外部单样本队列。
4. **不确定性量化与可复现性**：在测试集执行患者级 Bootstrap 评估 AUROC 95% CI；在 Windows 环境下若涉及按基因名字符排序，需显式注明 `LC_COLLATE` 区域设置对字符排序的影响。

## 代码

可执行独立封装见 `code/nested_cv_ml_benchmark.R:run_nested_cv_ml_benchmark`（不依赖本机路径，显式传参，配套真实验证脚本 `example/verify_nested-cv-ml-benchmark.R`）。

## 输出

本家族 4 套实现各自返回独立结构化列表（仅 `nested-cv-ml-benchmark` 返回 `benchmark`/`frozen_eval`/`test_preds`，不混写各实现契约）：

- `nested-cv-ml-benchmark`（来源 Sun et al., PMID 43064763，许可 `CC-BY-NC-ND-4.0`）：返回 `benchmark`、`frozen_eval` 与 `test_preds`。
- `lodo-infold-signature-benchmark`（来源 `2026-wang-arthritis-cnbp`，许可 `CC-BY-4.0`）：返回折外 LODO 汇总与 `params_used`。
- `binomial-glm-epv-separation-screen`（来源 `2026-wang-arthritis-cnbp`，许可 `CC-BY-4.0`）：返回逐基因风险筛查表（对接 [[interfaces/gene-risk-glm-screen-table]]）与 `params_used`。
- `gmm-lr-subset-benchmark`（来源本地哮喘原创项目改写 `LicenseRef-Project-Unresolved`，不套用 Sun et al. 署名或许可；依赖 `mclust` GPL >=2 [Scrucca et al., PMID 27818791] 与 `pROC` GPL >=3）：返回 `model_table`（含 `oof_selection_auc`、`epv_full`、`epv_in_fold_min`、`gmm_cluster`）、`selected_model`、`eval_summary`（`train_oof_selection`、`train_apparent` 及可选 `secondary_key_disjoint_replay`，全部 `auc_ci_low`/`auc_ci_high` 留 `NA`）、`secondary_predictions`（默认 `NULL`）与全精度 `params_used`；**不直接返回** `benchmark`/`frozen_eval`/`test_preds`，对接标准接口前须显式适配。

## 知识关联检查

当前为本库首个二分类机器学习多算法嵌套基准方法（与连续结局 `regression-resampling-evaluation` 互补，无语义重复）；后续由文献复刻衍生模板（如 111 组合热图、多曲线对比图与混淆矩阵指标卡）补齐 `figure_relations` 直连，下游衔接 [[methods/shap-explanation]] 与 [[methods/survival-prognosis-analysis]]。

## 使用记录

- `lodo-infold-signature-benchmark`（`2026-wang-arthritis-cnbp`）：折内零泄漏 Leave-One-Dataset-Out 单细胞特征签名验证，严格在每个训练折内重算 `Seurat::FindMarkers` 与可选非髓系排斥基因集，强断言 `donor_overlap == 0`，结合 `AUCell` 折外打分与 `PRROC` 顺序无关并列安全 AUPRC，并通过 `label_mode` 显式区分 `in_atlas_signature_replay` 与 `independent_external_label`。
- `binomial-glm-epv-separation-screen`（`2026-wang-arthritis-cnbp`）：批量单因素二项式 Logistic GLM 风险基因筛查，基于实际拟合 `model.frame` 计算精确 `epv_fitted = min(n_ctrl, n_case) / df_predictors`，严格识别并分流 `zero_variance`、`complete_separation`、`quasi_complete_separation` 与 `numerical_instability`，禁止分离或常数特征进入显著风险基因集合。
- `gmm-lr-subset-benchmark`（`2026-asthma-lactylation-scrna`，原创改写许可 `LicenseRef-Project-Unresolved`，不继承 Sun et al. 署名/许可）：受哮喘乳酸化原创课题（`9.GMM与LR/GMM-LR.R`）启发但**非原脚本等价复现**，面向候选基因数受控（默认硬上限 `max_features = 12`）的探索性子集排名：单层折内标准化分层 $K$ 折 CV + 锁定 `pROC::roc(levels=c(0,1), direction="<")` + 双报全量 `epv_full` 与折内最小 `epv_in_fold_min` + 原生 `mclust::Mclust` 对 `oof_selection_auc`（默认 `auc_1d`）聚类动态取最高均值簇简约模型。**严格边界**：① OOF 分数仅用于探索性选优，取消误导性 bootstrap CI，估计无偏泛化性能须将选子集、GMM 与阈值完整置入外层嵌套 CV；② 双表强制拒绝重名/空名/首尾空白列与 ID、在字符转换前拒绝非有限数字（`NaN`/`Inf`/`-Inf`/`NA`）及非一维 ID、`id_col`/`label_col`/`feature_cols` 严格互斥，并明确 `input_id_disjoint_only = TRUE`、`donor_independence_verified = FALSE`（输入键互斥不等于供体互斥，外部标签反转不改变预测）；③ 示例夹具（`GSE63142` 60 例 + `GSE43696` 40 例）已知公开队列存在受试者重叠（Lee et al., PMID 39700523）且切片含 15 对疑似共文件名高相关样本（`r = 0.9522–0.9612`），仅作非独立工程回放，不作独立外部验证或泛化背书。

<!-- user:start -->
<!-- user:end -->
