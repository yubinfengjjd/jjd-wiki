---
type: template
id: lime-local-explanation-bars
title: LIME单样本双向局部权重条图
status: draft
layouts: []
sources:
- methods/shap-explanation
panels: []
language: r
primary_method: shap-explanation
style_tier: variant
craft_tier: gold
journal_style: lime / Classic
tags:
- 机器学习
- machine-learning
- model-explanation-shap
chart_types:
- bar
keywords:
- LIME
- local-explanation
- plot_features
- rule-weights
- interpretable-ML
favorite: false
---
# LIME单样本双向局部权重条图

![[templates/lime-local-explanation-bars/preview.png]]

<!-- facts:start -->
- 来源：[[methods/shap-explanation|基于 SHAP 的模型解释]]
- 语言：r
- 标签：机器学习、machine-learning、model-explanation-shap
- 图型：[[chart-types/bar]]
- 输入接口：[[interfaces/lime-local-explanation-table|LIME单样本局部线性解释权重表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于分类或回归模型的单样本/多样本并排 LIME 局部代理线性解释可视化。直接调用原生 `lime::plot_features()`（L2），在进入原生函数前完成长规则 `feature_desc` 的安全折行与 `case = row_id` 绑定，并通过 `scale_y_continuous` 强制纳入零轴（全单侧权重退化时于零轴对侧留出 `12%` 呼吸边距）及 `drop = FALSE` 严格锁定 `Supports`（钢蓝 `#4682B4`）/ `Contradicts`（砖红 `#B22222`）色码与完整图例色块。默认按数据自动精选代表性双向与单侧样本并排（可由 `cases` 精确指定或设 `"all"` 展开全量样本）。

## 不适用

本模板仅消费上游 `lime::explain()` 导出的标准局部权重长表，严禁在绘图脚本内调用 `lime::lime()` 或 `lime::explain()` 重建局部代理模型；如需展示全局平均绝对 SHAP 贡献柱图，请使用同槽默认模板 `shap-importance-bar`。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/shap-explanation]]，作为 `(shap-explanation, bar)` 槽位 `style_tier: variant`；绑定标准接口 [[interfaces/lime-local-explanation-table]]。查重说明：同槽默认 `shap-importance-bar` 为全局 SHAP 柱图，本模板为原生 `lime::plot_features` 单样本规则区间双向/单侧权重水平条图。

## 数据要求

### lime（`lime-local-explanation-table.csv`）：LIME 单样本局部线性代理权重表 [[interfaces/lime-local-explanation-table|LIME单样本局部线性解释权重表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| row_id | str | 必需 | 被解释样本唯一标识（映射为面板 `Case` 标题） |
| model_type | str | 必需 | 模型类型（全表唯一：`classification` 或 `regression`） |
| label | str | 可选 | 被解释目标类别名（分类任务必填非空，回归任务可为空或省略） |
| label_prob | float | 可选 | 分类模型目标类别预测概率（`[0, 1]`；分类任务必填） |
| model_r2 | float | 必需 | 局部代理线性模型解释拟合度 `Explanation Fit` |
| feature | str | 必需 | 原始特征名 |
| feature_value | float | 必需 | 样本在该特征上的实测数值 |
| feature_weight | float | 必需 | LIME 局部线性代理权重（`> 0` 为 `Supports`，`< 0` 为 `Contradicts`） |
| feature_desc | str | 必需 | LIME 离散化区间或规则描述文本 |
| model_prediction | float | 可选 | 局部代理线性模型预测值（回归任务使用） |

### 可覆盖的 style

- `cases`：`null`（样本 `row_id` 列表或 `"all"`；为 `null` 时自动按 `max_cases` 选取代表性双向+单侧样本）
- `max_cases`：`2`
- `ncol`：`2`
- `desc_wrap`：`26`（长规则描述自动折行宽）
- `width_in`：`null`（按列数与最长折行规则宽度自适应）
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（基于 144 行训练集拟合的随机森林模型对 5 个测试样本各 8 条 LIME 规则的局部解释，共 40 行；默认自动展示双向样本 `sonar_002` 与全负单侧样本 `sonar_025`），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/lime-local-explanation-table.csv`（40 行，6,492 字节，SHA-256 `3fffd271db6eaf7c720854d34865a0e1c78cdb177bef50d815a0bc3185e0bde8`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）与原生 `lime`（0.5.5, MIT，隔离安装于 E 盘扩展库 `i385-overlay`）。
- **T2 科学边界**：LIME 权重基于局部扰动线性代理拟合，仅反映单个样本邻域内的局部近似方向（须结合面板内 `Explanation Fit` $R^2$ 审慎解读），不可等同于全局特征效应或因果关系。

## 使用记录

<!-- user:start -->
<!-- user:end -->
