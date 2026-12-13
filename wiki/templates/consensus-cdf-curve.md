---
type: template
id: consensus-cdf-curve
title: 共识聚类经验CDF曲线图
status: draft
layouts: []
sources:
- methods/molecular-subtyping-clustering
panels: []
language: r
primary_method: molecular-subtyping-clustering
style_tier: variant
craft_tier: gold
journal_style: Bioinformatics / Nature Communications
tags:
- single-cell
- transcriptomics
- multi-omics
chart_types:
- trend
keywords:
- consensus-clustering
- consensus-CDF
- delta-area
- molecular-subtyping
- base-R-graphics
favorite: false
---
# 共识聚类经验CDF曲线图

<!-- facts:start -->
- 来源：[[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]
- 语言：r
- 标签：single-cell、transcriptomics、multi-omics
- 图型：[[chart-types/trend]]
- 输入接口：[[interfaces/consensus-cdf-table|共识聚类CDF曲线表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：核对模板输入语义；原课题分析到出图的联调未执行。
    - 依据：可将本方法对应的上游结果整理为模板所需预计算表。；前提：各 K 使用同一共识度量与取点网格。；适配：导出各候选 K 的上游经验 CDF 网格。
    - 关系证据：interfaces/consensus-cdf-table.md；templates/consensus-cdf-curve/spec.json；运行证据：无
<!-- facts:end -->

## 适用

适用于上游已经完成 ConsensusClusterPlus 或等价共识聚类，需要比较多个候选聚类数 `K` 下共识指数经验累积分布（CDF）形态的单 panel 图。模板使用原生 Base R 图形系统，直接读取预计算曲线，按 `(k, consensus_index)` 排序后绘制带 4% 坐标呼吸空间的 `[0, 1] × [0, 1]` 四边黑框、衬线字体、Set1 高对比多色曲线和默认右下角无边框图例，可辅助判断曲线平坦度、增益和候选 `K`。

## 不适用

不适用于只有原始共识矩阵但尚未汇总成 CDF 长表的数据，也不用于重新计算 CDF、delta area、显著性或最优聚类数。`k` 必须为严格正整数；`consensus_index` 与 `cdf` 必须有限且位于 `[0, 1]`，每个 `k` 至少 2 个不重复取点且 CDF 单调非减；`delta_area` 若给出，同一 `k` 内只能有唯一有效值。不符合这些条件的数据会在开图形设备前明确拒绝。只有一个 `K` 时可以画单曲线，但不能支持多 `K` 比较结论。

## 知识关联检查

2026-12-13：新建模板主归属方法 [[methods/molecular-subtyping-clustering]]。查重说明：独立于 nmf-metaprogram-sensitivity（NMF 奇异值/秩敏感度曲线），专用于 ConsensusClusterPlus 多 K 经验 CDF 分布比较；绑定标准接口 `consensus-cdf-table`，作为 `(molecular-subtyping-clustering, trend)` 槽位的 `variant (gold)` 候选。

## 数据要求

### consensus_cdf（consensus-cdf-table.csv）：共识 CDF 长表

| 列 | 类型 | 含义 |
|---|---|---|
| k | integer | 候选聚类数；必须为严格正整数，至少一个不同的 `k` |
| consensus_index | float | 共识指数取点，必须在 `[0, 1]`；同一 `k` 内严格唯一且至少 2 个点 |
| cdf | float | 上游预计算经验 CDF，必须在 `[0, 1]` 且按取点排序后单调非减 |
| delta_area | float（可选） | 相邻 `K` 的 CDF 曲线下面积增益；同一 `k` 内只能有唯一有效值，模板绝不重算 |
| metric_note | str（可选） | 上游算法/距离/重抽样说明；模板不绘制该字段 |

### 可覆盖的 style

- `palette`：默认 Set1 顺序红 `#E41A1C`、绿 `#4DAF4A`、蓝 `#377EB8`、紫 `#984EA3`、橙 `#FF7F00` 等；`line_type_redundant`：`false`
- `linewidth`：`2.0`；`highlight_k`：`null`；`highlight_linewidth`：`3.0`
- `show_delta_area`：`false`；改为 `true` 时在图例追加 `(Δ=…)`
- `legend_position`：`inside`（右下角无边框；`K` 数超过 8 或显式设为 `right` 时外置右侧，也可设为 `none`）
- `title`：`consensus CDF`；`x_lab`：`consensus index`；`y_lab`：`CDF`
- `width_in`：`6.0`；`height_in`：`5.0`；`dpi`：`300`

## 公开示例与许可

示例沿用库内公开 TCGA-PAAD 表达切片的衍生表。输入锚点为 `methods/bulk-expression-preprocessing/example/tcga_paad_expr_slice.csv`，SHA-256 为 `89dc39ddf7f35507e72385ae7c425d32239491bb09574d0f2230b847c093d8d0`。原交接用 ConsensusClusterPlus（基因中位数中心化，PAM、Pearson 距离、200 次重抽样、样本比例 0.8、全部特征、seed 42）导出共识结果。用各候选 K 的共识矩阵严格下三角计算经验 CDF，按 0.01 网格导出。delta_area 为该网格左端点积分的相邻 K 相对变化，K=2 记初始面积。 致谢 The Cancer Genome Atlas Research Network。数据使用按公开数据规范；库内切片的原始 GDC 下载清单未随档保存。 [NCI GDC 数据使用政策](https://gdc.cancer.gov/analyze-data/data-analysis-policies)

## 使用记录

<!-- user:start -->
<!-- user:end -->
