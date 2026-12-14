---
type: template
id: rf-feature-importance-spectrum
title: 高维特征重要性升序全谱条图
status: draft
layouts: []
sources:
- methods/binary-ml-benchmark
panels: []
language: r
primary_method: binary-ml-benchmark
style_tier: default
craft_tier: gold
journal_style: Standard
tags:
- machine-learning
- model-explanation-shap
chart_types:
- bar
keywords:
- feature-importance
- random-forest
- MeanDecreaseAccuracy
- ranking-spectrum
- high-dimensional
favorite: false
---
# 高维特征重要性升序全谱条图

![[templates/rf-feature-importance-spectrum/preview.png]]

<!-- facts:start -->
- 来源：[[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]]
- 语言：r
- 标签：machine-learning、model-explanation-shap
- 图型：[[chart-types/bar]]
- 输入接口：[[interfaces/feature-importance-rank-table|高维模型特征重要性排序表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于数十至上百个候选特征的随机森林或树模型全局特征重要性全谱展示：全体特征按重要性得分从左到右升序排列为钢蓝细竖条（`#1F78B4`），最右侧 Top-1 特征（含全部并列 Top-1）高亮为鲜橙（`#FF7F00`）并配顶部虚线引线箭头与左上黑框图例。纵轴严格读取 `style.metric_label` 或表内唯一 `metric` 列（回退 `"Importance"`），含负置换重要性时自动绘制 `y = 0` 实基线并向下延展纵轴，支持超长特征名自动折行。

## 不适用

本模板仅绘图，不训练随机森林或计算置换重要性；不适用于只需展示 Top-15 特征名横向排布的 SHAP 汇总柱图（请使用 `shap-importance-bar`），亦严禁将多指标混合在同一输入表中。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/binary-ml-benchmark]]，填补 `(binary-ml-benchmark, bar)` 空白默认槽（`style_tier: default`）；绑定标准接口 [[interfaces/feature-importance-rank-table]]。查重说明：填补 `binary-ml-benchmark` 下 `bar` 空白默认槽，呈现高维特征升序细竖条、真实指标纵轴、负值基线与 Top-1 高亮引线。

## 数据要求

### importance（`feature-importance-rank-table.csv`）：高维特征重要性排序表 [[interfaces/feature-importance-rank-table|高维模型特征重要性排序表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| feature | str | 必需 | 特征唯一名称（表内不得重复） |
| importance | float | 必需 | 上游模型导出的特征重要性有限数值（允许置换重要性含负值） |
| rank | int | 可选 | 降序重要性秩次 |
| metric | str | 可选 | 真实重要性指标名（全表须唯一，如 `MeanDecreaseAccuracy (scaled)`） |

### 可覆盖的 style

- `title`：`"Feature Importance Ranking\n(Random Forest)"`
- `metric_label`：`null`（优先覆盖表内 `metric` 列，缺省回退 `"Importance"`）
- `feature_wrap`：`24`（Top-1 标注长特征名折行宽）
- `x_label_wrap`：`12`
- `max_x_labels`：`20`（特征数不超过此值时显示旋转 X 轴特征标签）
- `annotation_x_fraction`：`0.58`
- `headroom`：`0.34`
- `width_in`：`12.0`
- `height_in`：`6.7`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（60 个能量带特征在 144 行训练集上的随机森林置换 `MeanDecreaseAccuracy (scaled)`，含真实负重要性最低 `−1.88`），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/feature-importance-rank-table.csv`（60 行，4,011 字节，SHA-256 `62f21064a5ca5eb32dc7394c51dc3ee73212d4c7a884f648d55166968f03ed57`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）；上游重要性得分由 `randomForest`（4.7.1.2, GPL-2+）导出。
- **T2 科学边界**：纵轴真实标注表内指标 `MeanDecreaseAccuracy (scaled)`，彻底消除历史上把置换重要性错标为 `IncNodePurity` 的口径错误；特征重要性反映当前训练模型内的预测贡献，不直接等价于因果效应。

## 使用记录

<!-- user:start -->
<!-- user:end -->
