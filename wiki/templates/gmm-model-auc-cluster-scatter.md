---
type: template
id: gmm-model-auc-cluster-scatter
title: GMM模型组合AUC聚类椭圆散点图
status: draft
layouts: []
sources:
- methods/binary-ml-benchmark
panels: []
language: r
primary_method: binary-ml-benchmark
style_tier: default
craft_tier: gold
journal_style: mclust / Classic
tags:
- machine-learning
- diagnostic-roc
chart_types:
- scatter
keywords:
- GMM
- mclust
- AUC
- model-clustering
- covariance-ellipse
- candidate-models
favorite: false
---
# GMM模型组合AUC聚类椭圆散点图

![[templates/gmm-model-auc-cluster-scatter/preview.png]]

<!-- facts:start -->
- 来源：[[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]]
- 语言：r
- 标签：machine-learning、diagnostic-roc
- 图型：[[chart-types/scatter]]
- 输入接口：[[interfaces/gmm-model-auc-cluster-table|GMM候选模型组合AUC聚类坐标表]] · [[interfaces/gmm-cluster-ellipses-table|GMM拟合簇均值与协方差椭圆参数表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于上游 `mclust::Mclust` 对候选机器学习模型组合的 `(model_index, auc)` 二维坐标完成高斯混合聚类后的分组结果可视化。当同时提供上游冻结拟合导出的轻量参数表 `gmm-cluster-ellipses-table.csv` 时，严格按逆变换后的拟合均值与协方差（例如 EEE 共享协方差）精确复原 `mclust::plot.Mclust(what = "classification")` 的 1-SD 拟合椭圆、正交虚线主轴与质心星标；当仅提供硬分组标签表（无椭圆参数表）时，安全退化为簇内样本经验 1-SD 轮廓（成员数 `< 3` 或共线时仅绘质心），并在图例标题中诚实区分 `GMM Clusters (Fitted)` 与 `Clusters (Empirical)`。同步保证图例点形与主图 100% 一致，内置按实际图例包围盒与点半径避让的四角碰撞检测（`legend_position = "auto"`）。

## 不适用

本模板严禁在绘图脚本内调用 `Mclust()` 重新拟合聚类，仅消费上游已冻结的 `classification` 标签；对模型索引与 AUC 二维坐标的 GMM 聚类属于探索性候选分区演示，不可直接当作独立外部测试集泛化定论或临床最优超参选择依据。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/binary-ml-benchmark]]，填补 `(binary-ml-benchmark, scatter)` 空白默认槽（`style_tier: default`）；绑定标准接口 [[interfaces/gmm-model-auc-cluster-table]]，通过 `code/rwiki_table.R` 校验正整数唯一 `model_index`、`[0, 1]` 范围 `auc` 与非空 `classification`。

## 数据要求

### clusters（`gmm-model-auc-cluster-table.csv`）：上游 GMM 聚类结果表 [[interfaces/gmm-model-auc-cluster-table|GMM候选模型组合AUC聚类坐标表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| model_index | int | 必需 | 候选模型组合唯一正整数序号 |
| auc | float | 必需 | 候选模型 AUC 指标（`[0, 1]`） |
| classification | str | 必需 | 上游 `mclust` 分配的聚类簇标签 |
| uncertainty | float | 可选 | GMM 分类不确定度（`[0, 1]`） |

### ellipses（可选，`gmm-cluster-ellipses-table.csv`）：上游冻结 GMM 拟合椭圆参数表 [[interfaces/gmm-cluster-ellipses-table|GMM拟合簇均值与协方差椭圆参数表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| classification | str | 必需 | 对应上游 GMM 簇标签 |
| mean_x | float | 必需 | 逆变换回原始 `model_index` 坐标空间的簇均值 |
| mean_y | float | 必需 | 逆变换回原始 `auc` 坐标空间的簇均值 |
| cov_xx | float | 必需 | 原始空间 `model_index` 方差 |
| cov_xy | float | 必需 | 原始空间 `(model_index, auc)` 协方差 |
| cov_yy | float | 必需 | 原始空间 `auc` 方差 |
| model_name | str | 可选 | `mclust` 协方差结构代号（如 `EEE`） |

### 可覆盖的 style

- `title`：`"GMM Clustering of Candidate Models"`
- `x_label`：`"Candidate model index (1:N)"`
- `y_label`：`"Pooled OOF AUC"`
- `legend_position`：`"auto"`（四角碰撞避让；超过 6 簇或长簇名时自动外置右侧）
- `legend_label_wrap`：`18`
- `width_in`：`7.0`
- `height_in`：`6.0`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（基于 144 行训练集内交叉验证构建的 48 个随机森林候选组合 Pooled OOF AUC 及 `mclust::Mclust` EEE 预计算聚类坐标与椭圆参数），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/gmm-model-auc-cluster-table.csv`（48 行，4,069 字节，SHA-256 `c57a8c0cf8fe1d966112db57b9ca4dacd6ac782af9bdd26fa4f6f71ca9119b3a`）与可选拟合参数表 `example/gmm-cluster-ellipses-table.csv`（2 行，259 字节，SHA-256 `336f0cdabb7a448232ddd5b72bb6b440173f3aa9e77435f130b9d55b6912a0a2`，从冻结 `GP-13_sonar_rf_gmm_small.rds` 与 `GP-13_sonar_rf_gmm_transform.csv` 逆变换导出，零重拟合）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）；上游聚类由 `mclust`（6.1.4, GPL-2+）与 `pROC`（1.19.0.1, GPL-3+）生成。
- **T2 科学边界**：本示例仅作训练集内候选模型坐标的探索性 GMM 分区演示，严禁将簇归属解读为临床调参或外部泛化结论；独立测试集性能须另行锁库评估。

## 使用记录

<!-- user:start -->
<!-- user:end -->
