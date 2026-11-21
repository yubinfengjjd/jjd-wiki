---
type: template
id: marginal-hist-scatter
title: 分组线性回归置信带与双边缘直方图散点图
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: python
primary_method: gene-set-scoring
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- transcriptomics
- single-cell
chart_types:
- scatter
keywords:
- marginal-histogram
- correlation
- Pearson
- regression-CI
- TCGA-PAAD
favorite: false
---
# 分组线性回归置信带与双边缘直方图散点图

![[templates/marginal-hist-scatter/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：python
- 标签：transcriptomics、single-cell
- 图型：[[chart-types/scatter]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

展示两个连续基因表达、转录因子活性或通路 GSVA 评分之间的 Pearson 相关性，拟合线性回归与 95% 置信区间，并在顶部与右侧同步展示各分组边缘直方图。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 4H / Fig. 4I / Fig. 6H 风格。

## 不适用

二维坐标为降维投影（UMAP/PCA）或空间物理坐标时请改用对应空间/降维模板。

## 知识关联检查

2026-11-22：归属主方法 [[methods/gene-set-scoring]]，占用新建槽位 `(gene-set-scoring, scatter)` 设为 `style_tier: default`。

## 数据要求

### points（marginal_corr_points.csv）：双基因/通路得分相关性与分组表 （模板内联表结构）

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sample_id | str | 可选 | 样本或细胞 ID |
| x_val | float | 必需 | X 轴基因或通路得分 |
| y_val | float | 必需 | Y 轴基因或通路得分 |
| group | str | 可选 | 样本分组标签 |

### 可覆盖的 style

- `title`：`"TCGA-PAAD · TSPAN1_MC2 vs expr_NRP1 Correlation"`
- `xlabel`：`"TSPAN1_MC2"`
- `ylabel`：`"expr_NRP1"`
- `dpi`：`300`
- `width_in`：`5.8`
- `height_in`：`5.4`

## 使用记录

<!-- user:start -->
<!-- user:end -->
