---
type: method
id: shap-explanation
title: 基于 SHAP 的模型解释
status: ready
tags:
- 机器学习
- 模型解释与特征重要性
inputs:
- model-prediction-shap
outputs:
- shap-summary
- shap-samples
source:
  kind: post
  gallery_entry: 2026-08-17-shap-feature-mechanism/figures/fig01-shap-a-f
license: none
cite:
- Lundberg & Lee. A Unified Approach to Interpreting Model Predictions. NeurIPS, 2017.
- Lundberg et al. From local explanations to global understanding with explainable
  AI for trees. Nature Machine Intelligence, 2020.
- SHAP TreeExplainer official documentation. https://shap.readthedocs.io/en/latest/generated/shap.TreeExplainer.html
- SHAP LinearExplainer official documentation. https://shap.readthedocs.io/en/latest/generated/shap.LinearExplainer.html
- SHAP Explainer official documentation. https://shap.readthedocs.io/en/latest/generated/shap.Explainer.html
- 'Ribeiro MT, Singh S, Guestrin C. "Why Should I Trust You?": Explaining the Predictions
  of Any Classifier. KDD, 2016. DOI: 10.1145/2939672.2939778.'
favorite: false
figure_relations:
- figure: templates/shap-importance-bar
  compatibility: direct
  reason: 特征级平均绝对 SHAP 及其占比对应汇总图契约。
  prerequisites:
  - 同一已明确模型输出、解释对象和背景定义；不可混合不同输出单位。
  - 使用真实 SHAP 表；示例估读/合成数据仅作画法参考。
  - 模板为历史固定尺寸实现；任意 n、长标签与配色须另查可读性，尚未迁移为自适应模板。
  adaptation: ''
  evidence:
  - methods/shap-explanation.md#输出
  - templates/shap-importance-bar/spec.json
  - interfaces/shap-summary.md
  verification:
    state: not_run
    scope: 本轮仅核对知识含义与现存契约，未做实际课题分析→出图联调。
    evidence: []
- figure: templates/shap-beeswarm
  compatibility: direct
  reason: 逐样本×特征的带符号 SHAP 和着色特征值对应蜂群图契约。
  prerequisites:
  - 同一已明确模型输出、解释对象和背景定义；不可混合不同输出单位。
  - 使用真实 SHAP 表；示例估读/合成数据仅作画法参考。
  - 模板为历史固定尺寸实现；任意 n、长标签与配色须另查可读性，尚未迁移为自适应模板。
  adaptation: ''
  evidence:
  - methods/shap-explanation.md#输出
  - templates/shap-beeswarm/spec.json
  - interfaces/shap-samples.md
  verification:
    state: not_run
    scope: 本轮仅核对知识含义与现存契约，未做实际课题分析→出图联调。
    evidence: []
- figure: templates/shap-radial-bar
  compatibility: direct
  reason: 特征级平均绝对 SHAP 及其占比对应汇总图契约。
  prerequisites:
  - 同一已明确模型输出、解释对象和背景定义；不可混合不同输出单位。
  - 使用真实 SHAP 表；示例估读/合成数据仅作画法参考。
  - 模板为历史固定尺寸实现；任意 n、长标签与配色须另查可读性，尚未迁移为自适应模板。
  adaptation: ''
  evidence:
  - methods/shap-explanation.md#输出
  - templates/shap-radial-bar/spec.json
  - interfaces/shap-summary.md
  verification:
    state: not_run
    scope: 本轮仅核对知识含义与现存契约，未做实际课题分析→出图联调。
    evidence: []
keywords:
- SHAP
- 方法家族
- 模型解释
method_kind: analysis
purposes:
- 模型解释
summary: 对既定模型输出作 SHAP 归因并输出汇总/逐样本贡献表；另提供 R LIME 局部线性解释分支，其系数不是 SHAP 值。各分支不训练、不划分数据。
data_contract:
  input: 已拟合模型、背景/训练 DataFrame、解释样本 DataFrame；特征列同名同序、有限数值，分类标签显式声明。
  output: 样本×特征 SHAP 矩阵、summary/samples 表或 R 侧 waterfall/force 表；LIME 分支输出逐样本局部线性权重与符号汇总；均不产生训练或预测指标。
implementations:
- id: shap-explain-model
  title: SHAP 纯函数封装
  impl_tier: default
  language: Python
  modality: Tabular / Multi-omics
  entrypoint: code/explain_model.py:explain_model
  dependencies:
  - shap
  - numpy
  - pandas
  verification: verification/shap-explain-model.json
- id: kernelshap-shapviz-export
  title: R kernelshap/shapviz 单输出 SHAP 矩阵、Waterfall 与 Force 表导出
  impl_tier: variant
  language: R
  modality: Tabular / Multi-omics
  entrypoint: code/kernelshap_shapviz_export.R:run_kernelshap_shapviz_export
  dependencies:
  - kernelshap
  - shapviz
  - stats
  - utils
  verification: verification/kernelshap-shapviz-export.json
- id: lime-local-explanation
  title: R LIME 数值表格单标签局部线性解释权重导出
  impl_tier: variant
  language: R
  modality: Tabular / Multi-omics
  entrypoint: code/lime_local_explanation.R:run_lime_local_explanation
  dependencies:
  - lime
  - stats
  - utils
  verification: verification/lime-local-explanation.json
next_steps:
- direction: 方向 1：SHAP 蜂群图、重要度条形图与环形图渲染
  when: 已计算出训练集/验证集 SHAP 矩阵，准备输出论文级可解释性图表时
  analysis_templates:
  - methods/regression-resampling-evaluation
  intermediate_interface: shap-samples
  viz_templates:
  - templates/shap-beeswarm
  - templates/shap-importance-bar
  - templates/shap-radial-bar
- direction: 方向 2：临床预后 KM、Time-ROC、列线图与 DCA 净获益验证
  when: 需要将经 SHAP 筛选解释的核心模型在外部队列评估生存分层与临床效用时
  analysis_templates:
  - methods/survival-prognosis-analysis
  - templates/km-paired-topbox-survminer
  - templates/ml-single-roc-bootstrap-ci
  - templates/rmda-dual-axis-dca
  intermediate_interface: model-prediction-shap
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
data_domains:
- clinical-prognosis
- general-viz-stats
---
# 基于 SHAP 的模型解释

<!-- facts:start -->
- 来源：[[layouts/2026-08-17-shap-feature-mechanism__fig01-shap-a-f|双模型 SHAP 特征贡献组图]]
- 许可证：仅供个人研究参考
- 引用：Lundberg & Lee. A Unified Approach to Interpreting Model Predictions. NeurIPS, 2017.；Lundberg et al. From local explanations to global understanding with explainable AI for trees. Nature Machine Intelligence, 2020.；SHAP TreeExplainer official documentation. https://shap.readthedocs.io/en/latest/generated/shap.TreeExplainer.html；SHAP LinearExplainer official documentation. https://shap.readthedocs.io/en/latest/generated/shap.LinearExplainer.html；SHAP Explainer official documentation. https://shap.readthedocs.io/en/latest/generated/shap.Explainer.html；Ribeiro MT, Singh S, Guestrin C. "Why Should I Trust You?": Explaining the Predictions of Any Classifier. KDD, 2016. DOI: 10.1145/2939672.2939778.
- 标签：机器学习、模型解释与特征重要性
- 分析用途：模型解释
- 输入接口：[[interfaces/model-prediction-shap|临床模型预测风险与 SHAP 贡献表]]
- 输出接口：[[interfaces/shap-summary|SHAP 特征贡献汇总表]] · [[interfaces/shap-samples|SHAP 逐样本值表]]
- 接口结构匹配的图（仅结构候选，未核实语义）：[[templates/shap-beeswarm|SHAP 蜂群图]]（ready） · [[templates/shap-importance-bar|SHAP 条形图（含环形 inset）]]（ready） · [[templates/shap-radial-bar|SHAP 环形贡献图]]（ready）
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/shap-explanation/code/explain_model.py](/files/wiki/methods/shap-explanation/code/explain_model.py) · [methods/shap-explanation/code/kernelshap_shapviz_export.R](/files/wiki/methods/shap-explanation/code/kernelshap_shapviz_export.R) · [methods/shap-explanation/code/lime_local_explanation.R](/files/wiki/methods/shap-explanation/code/lime_local_explanation.R)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：SHAP 蜂群图、重要度条形图与环形图渲染**（触发条件：已计算出训练集/验证集 SHAP 矩阵，准备输出论文级可解释性图表时；中间表：shap-samples；分析模版：methods/regression-resampling-evaluation；可视化模版：templates/shap-beeswarm、templates/shap-importance-bar、templates/shap-radial-bar）
  - **方向 2：临床预后 KM、Time-ROC、列线图与 DCA 净获益验证**（触发条件：需要将经 SHAP 筛选解释的核心模型在外部队列评估生存分层与临床效用时；中间表：model-prediction-shap；分析模版：methods/survival-prognosis-analysis、templates/km-paired-topbox-survminer、templates/ml-single-roc-bootstrap-ci、templates/rmda-dual-axis-dca；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）

- 方法配图关系（语义审查）：
  - [[templates/shap-importance-bar|SHAP 条形图（含环形 inset）]]（ready）：直接可接（direct）；调用验证：not_run；范围：本轮仅核对知识含义与现存契约，未做实际课题分析→出图联调。
    - 依据：特征级平均绝对 SHAP 及其占比对应汇总图契约。；前提：同一已明确模型输出、解释对象和背景定义；不可混合不同输出单位。；使用真实 SHAP 表；示例估读/合成数据仅作画法参考。；模板为历史固定尺寸实现；任意 n、长标签与配色须另查可读性，尚未迁移为自适应模板。；适配：无格式适配声明
    - 关系证据：methods/shap-explanation.md#输出；templates/shap-importance-bar/spec.json；interfaces/shap-summary.md；运行证据：无
  - [[templates/shap-beeswarm|SHAP 蜂群图]]（ready）：直接可接（direct）；调用验证：not_run；范围：本轮仅核对知识含义与现存契约，未做实际课题分析→出图联调。
    - 依据：逐样本×特征的带符号 SHAP 和着色特征值对应蜂群图契约。；前提：同一已明确模型输出、解释对象和背景定义；不可混合不同输出单位。；使用真实 SHAP 表；示例估读/合成数据仅作画法参考。；模板为历史固定尺寸实现；任意 n、长标签与配色须另查可读性，尚未迁移为自适应模板。；适配：无格式适配声明
    - 关系证据：methods/shap-explanation.md#输出；templates/shap-beeswarm/spec.json；interfaces/shap-samples.md；运行证据：无
  - [[templates/shap-radial-bar|SHAP 环形贡献图]]（ready）：直接可接（direct）；调用验证：not_run；范围：本轮仅核对知识含义与现存契约，未做实际课题分析→出图联调。
    - 依据：特征级平均绝对 SHAP 及其占比对应汇总图契约。；前提：同一已明确模型输出、解释对象和背景定义；不可混合不同输出单位。；使用真实 SHAP 表；示例估读/合成数据仅作画法参考。；模板为历史固定尺寸实现；任意 n、长标签与配色须另查可读性，尚未迁移为自适应模板。；适配：无格式适配声明
    - 关系证据：methods/shap-explanation.md#输出；templates/shap-radial-bar/spec.json；interfaces/shap-summary.md；运行证据：无
<!-- facts:end -->

## 用途

对既定模型输出作特征归因，分别保存逐样本带符号贡献和特征级平均绝对贡献。此页是有条件的方法家族说明；家族范围、代码分支、实际验证三个维度分开。解释训练模型的行为，不提供因果或临床效用结论。

## 原始实现与家族范围

来源是公众号的 XGBoost＋SHAP 示例；原生片段只保留在画廊条目 `2026-08-17-shap-feature-mechanism/figures/fig01-shap-a-f` 的 `original_code/`，manifest 记录字节哈希。历史混合脚本 `code/shap_explain.py` 已在档位二治理中退库清理；`code/explain_model.py`（`shap-explain-model`）是本页唯一已验证的纯函数封装，不训练、不划分、不调参。

可推广的核心是“明确模型输出→选择适用解释器/背景→计算归因→整理结果”，而非承诺所有模型都支持同一入口：
- 树分支：TreeExplainer 支持列出的模型家族，输出模式与特征依赖假设有条件。
- 线性分支：LinearExplainer 可解释线性模型，背景与特征相关性处理影响归因。
- 通用分支：Explainer 依据模型、masker 和算法选择估计器；成本与解释含义须核对。



## 来源与实现选择

| 策略 / 实现 | 原始来源 | 输入与目标 | 本库状态 |
|---|---|---|---|
| 原帖 XGBoost + SHAP 示例 | 画廊 `2026-08-17-shap-feature-mechanism/figures/fig01-shap-a-f` `original_code/` | 训练/预测/归因的组合脚本 | 画廊原字节留存溯源；Wiki 历史孤立脚本已退库 |
| 纯函数 `explain_model` | 从旧归因分支提炼并固化为 `shap-explain-model`；`code/explain_model.py` | 已拟合模型 + background + samples；values/summary/samples/diagnostics/params_used | verified：解析线性模型、二分类类索引语义/越界拦截与树解释器均通过回归验证 |
| 树/线性/通用解释器 | 同上 | 不同模型/输出 | 代码分支存在；真实模型/课题未运行 |
### Sonar 公开验证示例

Sejnowski, T. 与 Gorman, R.（1988），[Connectionist Bench (Sonar, Mines vs. Rocks)](https://doi.org/10.24432/C5T01Q)，UCI Machine Learning Repository，许可为 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。

`example/sonar_uci151_features.csv` 按 `sonar.all-data` 原顺序保留全部 208 行，将原末列移到第二列并命名为 `label`，按原列序把 60 个数值字段命名为 `band_01` 至 `band_60`，数值未变。首列 `sample_id` 是新增的顺序键（`sonar_001` 至 `sonar_208`）。示例按行分层切分，缺少可验证独立性的采集组标识。

两个 R 分支只在训练集或背景集中检查零方差。解释集可以只有一行，也可以包含子集内恒定的列，列名与顺序仍须匹配。显式提供 `bg_X` 时使用全部背景行，`bg_n_requested` 记录传入的采样数，`bg_n_effective` 和 `bg_n` 记录实际行数。

## 适用

已明确研究任务、训练好的模型、特征处理、背景/解释样本及模型输出。`explain_model` 面向数值表格的回归/分类；真实课题先审查训练/验证边界、类别编码、缺失值与重复测量。标签名或模型名不能代替这些前提。

## 不适用

不能直接据此处理多分类、多输出、时序/分组划分或任意原生类别特征；需要另核接口和实现。特征归因不等于因果、预测校准、外部验证或模型临床有效性。相关特征与背景选择必须说明，不能仅看排名定机制。

## 输入

`explain_model(model, background, samples, ...)` 接收已拟合模型、背景 DataFrame 和解释样本 DataFrame；两者特征列必须同名同序、非空、有限数值。`explainer_kind` 取 `tree`/`linear`/`model_agnostic`；分类通用分支用 `predict_proba[:, output_index]`。训练、数据划分、样本选择和背景定义都由调用方负责，函数不隐式重做。

## 怎么做

1. 在课题中先固定模型、特征处理、背景和解释样本；不要用全数据回代或测试集调参后的模型冒充独立解释。
2. 选择与实际模型匹配的解释器；树/线性/通用分支的前提不同。
3. 显式传入 `task`、`output_index`、`top_n`、`min_mean_abs_shap` 和解释器/调用参数；随机方法要传 seed。
4. 运行后检查 SHAP 矩阵形状、summary 百分比、样本表行数和特征顺序；用已知线性模型做数值 sanity check。
5. 解释图只描述模型行为；需要因果/临床结论时另做设计和验证。

## 代码

本目录现有三条已验证实现分支，覆盖 Python `shap`、R `kernelshap`/`shapviz` 与 R `lime` 的不同解释语义，不可互换：

- `shap-explain-model`（`default`, Python）：`code/explain_model.py:explain_model`，依赖 numpy、pandas、shap；已在解析线性模型与决策树模型上验证闭式解数值一致性、百分比守恒、负向输入拦截，并输出向后兼容的 `diagnostics` 与标准 `params_used` 收据。
- `kernelshap-shapviz-export`（`variant`, R）：`code/kernelshap_shapviz_export.R:run_kernelshap_shapviz_export`，对有限数值训练/解释矩阵执行单输出 kernelshap 精确或采样估计，校验加性重构误差，并经 shapviz 导出 SHAP 矩阵、mean(|SHAP|) 汇总、单个样本 waterfall 与 force 表。验证使用公开 UCI 151 sonar 真实表、行不重叠训练/测试切分与 exact 8 特征分支；特征列顺序、NA、重复样本键和模糊多输出预测函数均被拒绝。
- `lime-local-explanation`（`variant`, R）：`code/lime_local_explanation.R:run_lime_local_explanation`，仅支持数值表格和单一显式标签，包装模型为 classifier 后导出逐样本局部线性权重、符号汇总、局部模型 R² 与标签概率。验证使用同一公开 sonar 切分并拒绝 NA、重复键、不存在标签、训练/解释列错位与过低置换数。

## 输出

`values`：样本×特征 SHAP 矩阵；`summary`：feature、shap（平均绝对归因）、percent（筛选前总贡献占比）；`samples`：每行样本×特征的带符号 shap 和 feature_value（解释样本内各特征 min/max 缩放，常量=0）；`diagnostics`：解释器、任务、输出索引、样本/背景数、特征顺序、shap 版本等。TOP_N/MIN_MEAN_ABS_SHAP 筛选后不重新归一化 percent。R `kernelshap` 分支返回 `shap_matrix`（`row_id` + 各特征 SHAP 列）、独立 `baseline/predictions/reconstruction_error` 字段、全局 summary、单样本 waterfall/force（两表内含 baseline/prediction）与 `params_used`；R `lime` 分支返回 `local_weights` 与 `sign_summary`，其权重是扰动近似局部线性系数，不是 SHAP 值。

## 使用记录

2026-10-21：方法边界、代码来源和关系核查，未运行真实课题分析。
2026-10-23：新增 `explain_model` 并用解析线性模型做数值验证；未运行真实模型或课题出图。

## 知识关联检查

2026-10-23 检查现存方法页、单 panel 来源、模板与接口，包括另一来源的回归评估。SHAP 汇总可配条形/环形，逐样本贡献可配蜂群，同一方法对应多图，关系唯一记在 frontmatter，反向由程序派生。三个历史模板为 direct（表结构无需改名/整形），但不证明上游分支或当前课题已联调；模板仍为历史固定尺寸。

[[methods/regression-resampling-evaluation]] 与 SHAP 是互补参考：前者评估预测，后者归因。预测/指标表没有 SHAP 所需模型、特征及背景，不能直接串联；未发现第二个有依据的现存方法可直接读取 SHAP 图表契约。

## 本机组学课题来源增量（2026-11-02）

kernelshap/shapviz/LIME 和 Python 解释脚本曾作为本机组学课题来源候选；2026-12-14 已新增并验证通用 R `kernelshap-shapviz-export` 与 `lime-local-explanation` 分支，但它们验证的是公开 sonar 表格接口和解释器行为，不是任何哮喘私有模型或课题出图联调。来源清单见 [[methods/uc-ptm-source-catalog]]、[[methods/asthma-lactylation-source-catalog]]；具体实现与原始路径对照见 [[methods/local-omics-analysis-guide]]，图形调用见 [[methods/local-omics-visualization-guide]]。

<!-- user:start -->
<!-- user:end -->
