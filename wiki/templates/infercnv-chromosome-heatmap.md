---
type: template
id: infercnv-chromosome-heatmap
title: 单细胞全染色体拷贝数变异（inferCNV）分裂热图
status: ready
layouts: []
sources:
- methods/genomic-epigenomic-landscape
panels: []
language: r
primary_method: genomic-epigenomic-landscape
style_tier: variant
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- multi-omics
chart_types:
- heatmap
keywords:
- infercnv
- cnv-heatmap
- chromosome-split
- malignancy
- complexheatmap
favorite: false
---
# 单细胞全染色体拷贝数变异（inferCNV）分裂热图

![[templates/infercnv-chromosome-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/genomic-epigenomic-landscape|基因组突变、CNV 与表观遗传图谱]]
- 语言：r
- 标签：single-cell、multi-omics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/cnv-chromosome-matrix|单细胞全染色体拷贝数变异（CNV）窗口矩阵长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于展示 `inferCNV` 或 `infercnvpy` 推断的单细胞全常染色体拷贝数变异图谱，自动将非恶性参考细胞（`is_reference=TRUE`）置顶、按物理坐标 `chr1–22` 分裂列块，并采用对称 `q98.5` 截断蓝白红发散色标与纯净画布标题，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 2G 铁律 7 标杆画风。

## 不适用

不适用于 Bulk 体细胞突变瀑布图或 OncoPrint（请使用 `cancersea-multitrack-oncoplot`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/genomic-epigenomic-landscape]]，作为 `(genomic-epigenomic-landscape, heatmap)` 槽位铁律 7 `variant (gold)`；绑定新建标准接口 [[interfaces/cnv-chromosome-matrix]]；真实小样本取自 PMC13788201 `fig02_infercnv_matrix.tsv` + `fig02_infercnv_col_chr.tsv`。

## 数据要求

### cnv_matrix（cnv-chromosome-matrix.csv）：单细胞全染色体滑动窗口 CNV 偏离值长表（显式区分 is_reference 参考细胞与 chr1-22 物理顺序） [[interfaces/cnv-chromosome-matrix|单细胞全染色体拷贝数变异（CNV）窗口矩阵长表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 必需 | 单细胞条形码或代表性元细胞/聚类分箱标识 |
| group | str | 必需 | 细胞亚群、聚类或组织分组标签（用于热图行分裂） |
| is_reference | str | 必需 | 是否为非恶性参考细胞（TRUE 参照组如 T/B 细胞 | FALSE 待测上皮/肿瘤细胞） |
| window_id | str | 必需 | 按染色体顺序排列的基因组滑动窗口或基因位点标识 |
| gene | str | 可选 | 窗口对应代表基因符号（可选） |
| chr | str | 必需 | 常染色体编号（chr1..chr22，用于热图列分裂） |
| pos | int | 必需 | 基因组起始坐标（bp，用于确定染色体内窗口严格物理顺序） |
| cnv_value | float | 必需 | 相对参考细胞的推断拷贝数偏离值（正值扩增、负值缺失、0 为基线） |

### 可覆盖的 style

- `title`：`""`
- `width_in`：`7.2`
- `height_in`：`4.8`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
