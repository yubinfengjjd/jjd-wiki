---
type: template
id: shap-sample-waterfall
title: SHAP单样本瀑布分解图
status: draft
layouts: []
sources:
- methods/shap-explanation
panels: []
language: r
primary_method: shap-explanation
style_tier: default
craft_tier: gold
journal_style: shapviz / Classic
tags:
- machine-learning
- model-explanation-shap
chart_types:
- waterfall
keywords:
- SHAP
- shapviz
- sv_waterfall
- local-explanation
- additivity
- prediction-breakdown
favorite: false
---
# SHAP单样本瀑布分解图

![[templates/shap-sample-waterfall/preview.png]]

<!-- facts:start -->
- 来源：[[methods/shap-explanation|基于 SHAP 的模型解释]]
- 语言：r
- 标签：machine-learning、model-explanation-shap
- 图型：[[chart-types/waterfall]]
- 输入接口：[[interfaces/shap-local-case-table|SHAP单样本局部特征贡献分解表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单样本模型预测的 SHAP 加和性瀑布分解：基于原生 `shapviz::sv_waterfall()`（L1/L2）从背景期望基准 `E[f(x)]` 自下而上逐步累加至最终预测值 `f(x)`，保留金黄正向（`#F7D13D`）与酒红负向（`#A52C60`）定向箭头、虚线连接、自动折叠其余特征为 `<k> other features` 保持精确守恒，以及左右安全留白防 `E[f(x)]`/`f(x)` 裁切与长特征名安全折行。当输入表含 `prediction` 列时，严格校验 `|baseline + sum(shap_value) - prediction| <= 1e-4`，拒绝被截断破坏加和性的脏表。

## 不适用

本模板仅可视化单一样本的全量特征 SHAP 分解表，严禁在绘图脚本内重算 SHAP；不得传入已被截断丢失残余项导致加和性违背的 Top-K 子表；如需横向紧凑单条对向推力视图，请使用同接口变体 `shap-sample-force`。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/shap-explanation]]，填补 `(shap-explanation, waterfall)` 空白默认槽（`style_tier: default`）；绑定标准接口 [[interfaces/shap-local-case-table]]（与 `shap-sample-force` 同源共享，两图为同一单样本分解数据的不同视觉呈现，不可作为两份独立证据重复计次）。

## 数据要求

### local_case（`shap-local-case-table.csv`）：SHAP 单样本全量特征局部贡献分解表 [[interfaces/shap-local-case-table|SHAP单样本局部特征贡献分解表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| row_id | str | 必需 | 被解释样本唯一标识 |
| feature | str | 必需 | 特征名称（同一 `row_id` 内唯一） |
| feature_value | float | 必需 | 该样本在该特征上的实测取值 |
| shap_value | float | 必需 | 该特征对该样本输出的带符号 SHAP 增量 |
| baseline | float | 必需 | 背景分布期望基准值 `E[f(x)]`（同一样本全行一致） |
| prediction | float | 可选 | 模型最终预测值 `f(x)`；提供时强制校验 `|baseline + sum(shap_value) - prediction| <= 1e-4` |

### 可覆盖的 style

- `row_id`：`null`（显式指定样本标识；缺省取表内首个样本）
- `max_display`：`10`（`shapviz 0.10.4` 总展示条数上限，**含汇总项**：当总特征数 `> max_display` 时展示 `max_display - 1` 个具名特征 + 1 条其余特征净和归并条 `other features`，并统一按 `|SHAP|` 重排；总特征数 `<= max_display` 时全量具名展示无折叠）
- `feature_wrap`：`26`（超长下划线特征名折行宽）
- `title`：`"Prediction Breakdown (Waterfall Plot)"`
- `subtitle`：`null`
- `annotation_size`：`3.2`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（测试样本 `sonar_002` 全量 60 特征 `kernelshap` 局部贡献分解，`baseline = 0.536014`，`prediction = 0.55`，严格满足加和守恒），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/shap-local-case-table.csv`（60 行，6,407 字节，SHA-256 `6e81a631013679f82bf7ec99219e2013307736066a39fe2a4d03610df3d53e43`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）与原生 `shapviz`（0.10.4, GPL-2+，隔离安装于 E 盘扩展库 `i385-overlay`）；上游 SHAP 值由 `kernelshap`（0.9.1, GPL-2+）导出。
- **T2 科学边界**：本示例取自 20 行全为真值 `R` 的测试子集中的单一样本 `sonar_002`，解释目标为模型预测概率 `P(M)`；瀑布图仅解释当前模型对该个例的预测拆解，不代表两类总体分布或临床因果机制。

## 使用记录

<!-- user:start -->
<!-- user:end -->
