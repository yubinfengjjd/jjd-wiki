---
type: template
id: shap-feature-dependence-scatter
title: SHAP特征依赖与交互着色散点图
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
- scatter
keywords:
- SHAP
- shapviz
- sv_dependence
- feature-dependence
- interaction-coloring
favorite: false
---
# SHAP特征依赖与交互着色散点图

![[templates/shap-feature-dependence-scatter/preview.png]]

<!-- facts:start -->
- 来源：[[methods/shap-explanation|基于 SHAP 的模型解释]]
- 语言：r
- 标签：machine-learning、model-explanation-shap
- 图型：[[chart-types/scatter]]
- 输入接口：[[interfaces/shap-dependence-long-table|SHAP逐样本实测特征值与贡献长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于展示单一目标特征的原始实测取值与其逐样本 SHAP 贡献值之间的非线性依赖关系，并按最强交互特征（或用户指定特征）的连续原始取值着色。直接将长表重构为配对 `(S, X)` 矩阵并调用原生 `shapviz::sv_dependence()`（L1/L2），保留原生 `inferno`（`0.25–0.85`）连续色板与 `theme_grey` 浅灰白格画风，严格保证右侧色条标题如实显示实际用于着色的 `color_var` 特征名（绝不覆写为主特征名）；单特征表或 `color_var = null` 时安全退化为 `#3B528B` 单色散点，支持超长特征名自动折行。

## 不适用

本模板仅消费上游 `kernelshap` / `fastshap` / `TreeSHAP` 导出的逐样本原始量纲实测特征值与 SHAP 长表，严禁在绘图脚本内调用 `kernelshap()` 重新估计 SHAP；不适用于仅含 `0–1` 缩放值且缺样本键 `row_id` 的全局蜂群表（后者请使用 `shap-beeswarm`）。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/shap-explanation]]，填补 `(shap-explanation, scatter)` 空白默认槽（`style_tier: default`）；绑定标准接口 [[interfaces/shap-dependence-long-table]]，通过 `code/rwiki_table.R` 校验唯一 `(row_id, feature)` 配对与完整 `(S, X)` 矩阵。

## 数据要求

### dependence（`shap-dependence-long-table.csv`）：SHAP 逐样本实测特征值与贡献长表 [[interfaces/shap-dependence-long-table|SHAP逐样本实测特征值与贡献长表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| row_id | str | 必需 | 被解释样本唯一标识（同一 `(row_id, feature)` 表内唯一） |
| feature | str | 必需 | 特征名称 |
| feature_value | float | 必需 | 样本在该特征上的原始实测取值（非 `0–1` 缩放值） |
| shap_value | float | 必需 | 样本在该特征上的带符号 SHAP 贡献值 |

### 可覆盖的 style

- `feature`：`null`（目标主特征名；为 `null` 时自动选择 `mean(|SHAP|)` 最大特征）
- `color_var`：`"auto"`（缺省由原生 `shapviz::sv_dependence` 自动选取最强交互特征；显式传 `null`、`"none"`、单特征表或无正交互评分时均退化为 `#3B528B` 单色无色条）
- `jitter_width`：`null`（默认由 `shapviz` 仅对离散特征自动施加轻抖动）
- `point_size`：`1.5`（对齐原图 `ggplot2`/`shapviz` 默认点径，400 DPI 孤立点径约 26 px）
- `point_alpha`：`1.0`（不透明实心点）
- `show_zero_line`：`false`
- `title_wrap`：`32`
- `x_wrap`：`34`
- `color_wrap`：`20`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（基于 144 行训练集随机森林模型与 `kernelshap` 对 20 个测试样本 × 60 特征计算的 1,200 行真实非合成长表），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/shap-dependence-long-table.csv`（1,200 行，63,456 字节，SHA-256 `32986b53b7d9f1749ea37f5936b5642ab55d6a1cdff00a6e5040ce037f3a6063`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）与原生 `shapviz`（0.10.4, GPL-2+，隔离安装于 E 盘扩展库 `i385-overlay`）；上游 SHAP 值由 `kernelshap`（0.9.1, GPL-2+）计算。
- **T2 科学边界**：本 20 行测试子集示例的真实标签均为 `R`，解释目标为模型输出概率 `P(M)`；该子集仅用于验证真实非合成 SHAP 依赖与交互着色渲染逻辑，不代表两类全量样本的总体分布。

## 使用记录

<!-- user:start -->
<!-- user:end -->
