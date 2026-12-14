---
type: template
id: metabolite-class-annotated-heatmap
title: 差异代谢物大类分块与引线聚类热图
status: draft
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: default
craft_tier: gold
journal_style: Standard
tags:
- metabolomics
- multi-omics
chart_types:
- heatmap
keywords:
- complexheatmap
- metabolite-class
- row-split
- anno-mark
- zscore
favorite: false
---
# 差异代谢物大类分块与引线聚类热图

![[templates/metabolite-class-annotated-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：metabolomics、multi-omics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于样本 × 差异代谢物的完整预计算矩阵，并要求同时提供样本分组（`lineage`）与代谢物大类（`feature_group`）。热图列做样本层次聚类并以顶部 `Group` 色条注释，行按代谢物大类拆块并在块内聚类，左侧显示 `Metabolite Class` 色带，右侧用确定性 `anno_mark()` 引线稀疏标注代表代谢物。适合展示差异代谢物在样本层面的共聚类结构及化学大类组成。

## 不适用

不适用于逐细胞长表、含有缺失 `(group, feature)` 组合的不完整矩阵，或没有样本分组/特征大类注释的普通表达热图。默认 `value_mode = "precomputed"` 只消费上游已标准化数值；只有显式设置 `row_zscore` 时才进行行内 Z-score 标准化。模板不做差异检验、不筛选显著代谢物，也不会随机抽样标注点。

## 知识关联检查

2026-12-14：归属主方法 [[methods/differential-expression]]，绑定 [[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]] 并填补 `(differential-expression, heatmap)` 默认槽位；与物理锁格、无聚类或带阳性比例语义的热图模板严格区分。实现忠实保留原脚本 `ComplexHeatmap` `left_bar + ht_main` 架构（最左大类色带、内侧行聚类树）、未裁值矩阵聚类（仅颜色在 `[-2, 2]` 饱和）、`#0073C2 → #FFFFFF → #EFC000` Z-score 渐变、顶部 Group 条、Set3 大类色带和右侧合并三联图例（Z-score 顶横标题配 `−2` 至 `2` 五刻度），并将原脚本 `sample()` 随机标注修复为按行方差确定性选取，支持含逗号代谢物名的 `highlight_features` 列表显式覆盖。

## 数据要求

### feature_matrix（group-feature-matrix.csv）：完整样本 × 特征矩阵长表 [[interfaces/group-feature-matrix|聚合分组×特征数值矩阵长表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| group | str | 必需 | 样本、分组或列叶节点标识 |
| feature | str | 必需 | 代谢物或特征名称 |
| value | float | 必需 | 预计算强度/Z-score；有限且无缺失 |
| lineage | str | 必需* | 样本所属分组，用于顶部 `Group` 注释 |
| feature_group | str | 必需* | 特征所属化学/功能大类，用于行拆分与左侧色带 |
| group_order | int | 可选 | 分组显示顺序（本模板聚类列时仅作输入元信息） |
| feature_order | int | 可选 | 特征显示顺序（本模板按大类拆块聚类） |

*接口层面 `lineage` 与 `feature_group` 为可选，但本模板的核心注释结构要求二者存在；每个 `feature` 只能属于一个 `feature_group`，每个 `group` 只能属于一个 `lineage`。矩阵必须完整：每个 feature 都要在所有 group 中有值。

### 可覆盖的 style

- `value_mode`：`"precomputed"`（直接以未裁值矩阵执行层次聚类，仅在色阶 `[-2, 2]` 端点视觉饱和），可选 `"row_zscore"`
- `highlight_features`：`[]`（JSON 字符串数组，或以 `|` / `;` 分隔的显式标注特征名；不按逗号拆分，完整兼容含逗号的化学名称如 `3,4-Dihydroxybenzeneacetic acid`）
- `labels_per_class`：`2`
- `label_width`：`38`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

`example/group-feature-matrix.csv` 含 6405 行（183 个样本 × 35 个显著差异代谢物），来源于 Bioconductor `ropls::sacurine`（CeCILL 包分发许可，Thevenot et al. 2015 归因保留）Pack A 冻结差异代谢物 Z-score 矩阵、样本分组与变量大类注释的合并长表。冻结矩阵 `GP-26_sacurine_diff_metabolite_zscore_matrix.csv` SHA-256 `aa5aee730de7443640591beb3fd607192e1cd8961beb8eeff40eb91a393b721f`，样本注释 SHA-256 `6aa42927046c93705e75049468dde0066524f4a6727d59d718f916893ee597bc`，变量注释 SHA-256 `8d169c36f6e21136ba4db4a66b7d50b694d54a1b3d4374a9b8863915cd65ecc2`。本示例 CSV SHA-256 `6f176a1869811ba3f9510cc31ee11b0829a035c87310b7a7aa9c8c2f40951208`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
