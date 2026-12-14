---
type: template
id: shap-sample-force
title: SHAP单样本对向特征推力图
status: draft
layouts: []
sources:
- methods/shap-explanation
panels: []
language: r
primary_method: shap-explanation
style_tier: variant
craft_tier: gold
journal_style: shapviz / Classic
tags:
- 机器学习
- machine-learning
- model-explanation-shap
chart_types:
- bar
keywords:
- SHAP
- shapviz
- sv_force
- force-plot
- local-explanation
- additivity
favorite: false
---
# SHAP单样本对向特征推力图

![[templates/shap-sample-force/preview.png]]

<!-- facts:start -->
- 来源：[[methods/shap-explanation|基于 SHAP 的模型解释]]
- 语言：r
- 标签：机器学习、machine-learning、model-explanation-shap
- 图型：[[chart-types/bar]]
- 输入接口：[[interfaces/shap-local-case-table|SHAP单样本局部特征贡献分解表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单样本模型预测的紧凑水平对向推力可视化：直接调用原生 `shapviz::sv_force()`（L1/L2）绘制单条水平对向拼接箭头带，将正向贡献（明金黄 `#F7D13D`）自左向右与负向贡献（深酒红 `#A52C60`）自右向左汇聚于最终预测值 `f(x)`，上方配 `ggrepel` 引线特征标签、下方配 `E[f(x)]` 与 `f(x)` 虚线锚标。自动校验加和守恒 `|baseline + sum(shap_value) - prediction| <= 1e-4`，并优化画布纵横比（约 `10×4.8 in`）、水平留白与长特征名折行以防两侧标签裁切。

## 不适用

本模板仅可视化单样本全量特征 SHAP 分解表，严禁在绘图脚本内重算 SHAP 或输入违背加和守恒的截断子表；如需展示全局特征平均绝对 SHAP 柱图，请使用同槽默认模板 `shap-importance-bar`；如需逐行纵向展开更多特征，请使用同接口模板 `shap-sample-waterfall`。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/shap-explanation]]，作为 `(shap-explanation, bar)` 槽位 `style_tier: variant`；绑定标准接口 [[interfaces/shap-local-case-table]]（与 `shap-sample-waterfall` 同源共享）。查重说明：同槽默认 `shap-importance-bar` 为全局柱图，本模板为原生 `shapviz::sv_force` 单样本水平对向推力箭头图。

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
- `max_display`：`6`（`shapviz 0.10.4` 总展示条数上限，**含汇总项**：当总特征数 `> max_display` 时展示 `max_display - 1` 个具名特征，并将全部其余特征先求单一净和合并为 1 条 `other features` 再按符号置于对应侧；总特征数 `<= max_display` 时全量具名展示，副标题不显示折叠文案）
- `feature_wrap`：`22`（超长下划线特征名安全折行宽）
- `title`：`"Feature Contributions (Force Plot)"`
- `subtitle`：`null`
- `bar_label_size`：`3.0`
- `annotation_size`：`3.2`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（测试样本 `sonar_002` 全量 60 特征 `kernelshap` 局部贡献分解，`baseline = 0.536014`，`prediction = 0.55`，严格满足加和守恒），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/shap-local-case-table.csv`（60 行，5,315 字节，SHA-256 `c60ebaaa8e17d5a660ae5d5ec686ca0a28ce55c574fad50cdf1ca74e77ad82f8`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）与原生 `shapviz`（0.10.4, GPL-2+，隔离安装于 E 盘扩展库 `i385-overlay`）；上游 SHAP 值由 `kernelshap`（0.9.1, GPL-2+）导出。
- **T2 科学边界**：本示例取自 20 行全为真值 `R` 的测试子集中的单一样本 `sonar_002`，解释目标为模型预测概率 `P(M)`；推力图仅解释当前模型对该个例的预测推拉分解，不代表两类总体分布或临床因果机制。

## 使用记录

<!-- user:start -->
<!-- user:end -->
