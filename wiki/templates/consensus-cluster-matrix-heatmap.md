---
type: template
id: consensus-cluster-matrix-heatmap
title: 共识聚类矩阵分块热图
status: draft
layouts: []
sources:
- methods/molecular-subtyping-clustering
panels: []
language: r
primary_method: molecular-subtyping-clustering
style_tier: default
craft_tier: gold
journal_style: Bioinformatics / Nature Communications
tags:
- transcriptomics
- multi-omics
chart_types:
- heatmap
keywords:
- consensus-clustering
- consensus-matrix
- pheatmap
- molecular-subtyping
- heatmap
favorite: false
---
# 共识聚类矩阵分块热图

<!-- facts:start -->
- 来源：[[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]
- 语言：r
- 标签：transcriptomics、multi-omics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/render-correlation-heatmap|相似度矩阵长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：核对模板输入语义；原课题分析到出图的联调未执行。
    - 依据：可将本方法对应的上游结果整理为模板所需预计算表。；前提：完整对称共识矩阵，共识指数位于 [0,1]。；适配：将共识矩阵按已定实体顺序展开，保留双轴分组。
    - 关系证据：interfaces/render-correlation-heatmap.md；templates/consensus-cluster-matrix-heatmap/spec.json；运行证据：无
<!-- facts:end -->

## 适用

适用于上游已经完成 ConsensusClusterPlus 或等价共识聚类、需要直接展示样本间共识概率矩阵与亚型分块结构的单 panel 图。模板使用原生 `pheatmap`，严格按输入的 `row_order` / `column_order` 保留上游顺序，不重新聚类、不按组静默重排；以固定 `[0, 1]` 白—蓝渐变方阵、仅顶部单条 Subtype 注释、连续分组间干净白缝、右上角共识指数色标与 Subtype 色块图例呈现，适合转录组或多组学分子分型结果。默认自适应画布会计入矩阵、注释、图例、标题和样本名所需物理空间。

## 不适用

不适用于原始表达矩阵、非方阵或行/列语义不同的矩形热图，也不适用于允许负值的 Pearson/Spearman 相关矩阵。模板不执行共识聚类、不计算统计检验、不补缺失矩阵单元；输入相似度必须已经限定在共识概率 `[0, 1]` 范围。`row_order` / `column_order` 缺失、非法、非有限、重复或行列顺序不一致时不适用；开启分组白缝时，同一组被输入顺序拆成多个非连续段也会明确拒绝，而不会静默重排。

## 知识关联检查

2026-12-13：新建模板主归属方法 [[methods/molecular-subtyping-clustering]]；绑定标准接口 [[interfaces/render-correlation-heatmap|相似度矩阵长表]]，作为 `(molecular-subtyping-clustering, heatmap)` 槽位的 `default (gold)` 候选。与 [[templates/corrplot-hclust-box-leader-matrix|全对称 corrplot 层次聚类黑框与右侧引线相关矩阵图]] 的区别是：本模板面向非负共识概率并显示上游亚型分块，不重排样本。

## 数据要求

### consensus_matrix（render-correlation-heatmap.csv）：共识矩阵长表 [[interfaces/render-correlation-heatmap|相似度矩阵长表]]

| 列 | 类型 | 含义 |
|---|---|---|
| row | str | 行样本/实体标签；与 column 构成同一方阵实体集 |
| column | str | 列样本/实体标签；与 row 构成完整对称矩阵 |
| similarity | float | 上游预计算共识指数，必须在 `[0, 1]`；模板只做浮点容差钳制 |
| row_group | str | 行实体亚型标签；同一 row 必须一致 |
| column_group | str | 列实体亚型标签；同一 column 必须一致，且与 row_group 不冲突 |
| row_order | numeric | 上游给定的行顺序；每个实体必须非空、有限且严格唯一 |
| column_order | numeric | 上游给定的列顺序；每个实体必须非空、有限、严格唯一，并与 `row_order` 表示同一对称排列 |

### 可覆盖的 style

- `heatmap_palette`：默认 `['#FFFFFF', '#0072B2']` 白—蓝渐变，固定 `0–1` 色阶断点
- `group_palette`：默认前两色为珊瑚红 `#FF6F61` 与矢车菊浅蓝 `#92A8D1`
- `annotation_title`：`Subtype`；`border_color`：`null`（大矩阵默认无单元格描边）
- `show_gaps`：`true`（在连续分组边界绘制白缝；输入顺序拆散同组时明确报错）
- `show_sample_names`：`null`（自动，`n <= 24` 时显示样本名）
- `title`：`null`（自动生成 `Consensus Matrix (K=...)`；传空字符串可隐藏）
- `width_in` / `height_in`：`null`（自适应；显式传入过小画布时开设备前报错并给出最小尺寸）；`dpi`：`300`

## 公开示例与许可

示例沿用库内公开 TCGA-PAAD 表达切片的衍生表。输入锚点为 `methods/bulk-expression-preprocessing/example/tcga_paad_expr_slice.csv`，SHA-256 为 `89dc39ddf7f35507e72385ae7c425d32239491bb09574d0f2230b847c093d8d0`。原交接用 ConsensusClusterPlus（基因中位数中心化，PAM、Pearson 距离、200 次重抽样、样本比例 0.8、全部特征、seed 42）导出共识结果。矩阵取 K=3，保留上游分群与组内树顺序，示例对角线设为 1。以局部顺序号 `Entity 1..48` 取代来源标识；这些编号仅限本表作用域，不能跨表关联。致谢 The Cancer Genome Atlas Research Network。数据使用按公开数据规范；库内切片的原始 GDC 下载清单未随档保存。 [NCI GDC 数据使用政策](https://gdc.cancer.gov/analyze-data/data-analysis-policies)

## 使用记录

<!-- user:start -->
<!-- user:end -->
