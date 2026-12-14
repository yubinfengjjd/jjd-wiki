---
type: template
id: gmm-cluster-auc-rank-ribbon
title: 单簇模型AUC逆序排名丝带与密度图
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
- diagnostic-roc
chart_types:
- area
keywords:
- GMM-cluster
- AUC-ranking
- ridgeline-density
- ribbon-plot
- peak-model
favorite: false
---
# 单簇模型AUC逆序排名丝带与密度图

![[templates/gmm-cluster-auc-rank-ribbon/preview.png]]

<!-- facts:start -->
- 来源：[[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]]
- 语言：r
- 标签：machine-learning、diagnostic-roc
- 图型：[[chart-types/area]]
- 输入接口：[[interfaces/cluster-model-auc-rank-table|单簇候选模型AUC逆序排名表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于从多候选模型聚类结果中聚焦单一选定 GMM 簇的 AUC 分布与排序剖析：采用 `2:4` 左右复合并排结构，左侧为无框灰底 `ggridges::geom_ridgeline` 核密度轮廓与 `<N> models` 标识，右侧为反向纵轴（Rank 1 置顶）暖杏色填充丝带（`#FFE7C5`）、琥珀排序曲线（`#EBA85B`）、顶部黑基线与深棕峰值点标（`#A3570B`，4 位小数精确标注且内偏防裁切）。默认绘制精确单调实测排序折线防小样本 LOESS 过冲，亦支持 `smooth = true` 启用受限平滑。

## 不适用

本模板仅展示单个已选簇内的探索性候选模型 AUC 排序，若输入含多个簇的 `classification` 列将报错拒绝；不重新计算 ROC/AUC 或聚类，亦不构成独立测试集临床结论。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/binary-ml-benchmark]]，填补 `(binary-ml-benchmark, area)` 空白默认槽（`style_tier: default`）；绑定标准接口 [[interfaces/cluster-model-auc-rank-table]]，通过 `code/rwiki_table.R` 校验唯一 `model_index`、`[0, 1]` 范围 `auc`、单簇一致性及唯一 `is_peak` 标记。

## 数据要求

### ranking（`cluster-model-auc-rank-table.csv`）：单簇候选模型 AUC 逆序排名表 [[interfaces/cluster-model-auc-rank-table|单簇候选模型AUC逆序排名表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| model_index | str | 必需 | 候选模型组合唯一标识或编号 |
| auc | float | 必需 | 候选模型 AUC 得分（`[0, 1]`） |
| classification | str | 可选 | 所属 GMM 簇标签（存在时全表须仅含单个选定簇） |
| rank_within_selected_cluster | int | 可选 | 簇内按 AUC 降序排列的 `1..N` 秩次（渲染时实时校验与 `auc` 降序一致，冲突或缺失时按 `auc` 同源重算） |
| is_peak | str | 可选 | 峰值模型标识（`TRUE`/`FALSE`；渲染时实时核对确为当前 `max(auc)`，支持并列峰值） |

### 可覆盖的 style

- `cluster_label`：`null`（覆写标题中的簇名称；缺省由 `classification` 列自动派生）
- `cluster_label_wrap`：`28`（长簇名自动折行宽）
- `smooth`：`false`（默认精确单调折线防小样本过冲；设 `true` 启用严格单调且限定在 `[1, N]` 内的保序平滑，若仍越界或非单调则自动回退实测单调路径）
- `smooth_span`：`0.75`
- `width_in`：`6.8`
- `height_in`：`7.8`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（来自 48 个训练内 CV 候选随机森林模型中选定的 24 模型高 AUC 簇，峰值 Pooled OOF AUC 标示于顶端），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/cluster-model-auc-rank-table.csv`（24 行，6,100 字节，SHA-256 `82556c6db2ef06b143a476726541bcbc5c0cfc5058123005ae817e3f7af19057`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）、`ggridges`（0.5.7, GPL-2 | file LICENSE）、`patchwork`（1.3.2, MIT）；上游聚类由 `mclust`（6.1.4, GPL-2+）导出。
- **T2 科学边界**：本示例仅呈现训练/交叉验证内的探索性模型坐标聚类排名分布，不代表独立留出测试集或临床调参定论。

## 使用记录

<!-- user:start -->
<!-- user:end -->
