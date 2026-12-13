---
type: template
id: pcoa-ellipse-marginal-box
title: 降维排序分布椭圆与边际箱线图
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
- pca
keywords:
- ordination
- PCoA
- distribution-ellipse
- marginal-boxplot
- patchwork
favorite: false
---
# 降维排序分布椭圆与边际箱线图

<!-- facts:start -->
- 来源：[[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]
- 语言：r
- 标签：transcriptomics、multi-omics
- 图型：[[chart-types/pca]]
- 输入接口：[[interfaces/ordination-scatter-table|样本降维排序坐标与全局检验表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：核对模板输入语义；原课题分析到出图的联调未执行。
    - 依据：可将本方法对应的上游结果整理为模板所需预计算表。；前提：按实际分析单位供表；聚类自分组仅描述分布，独立、有效的上游检验才可附摘要。；适配：导出二维坐标、分组和适用的排序轴说明。
    - 关系证据：interfaces/ordination-scatter-table.md；templates/pcoa-ellipse-marginal-box/spec.json；运行证据：无
<!-- facts:end -->

## 适用

适用于上游已经完成 PCoA、PCA、NMDS 或其他二维降维排序，并需要在同一逻辑 panel 中展示分组散点、空心分布椭圆、两轴边际分布与预计算组间统计摘要的分子分型结果。模板严格共享主散点与边际箱线图的坐标范围，按分组绘制颜色+形状双编码的实心无描边散点、空心彩色分布椭圆线框，以及带须端帽的分组填色边际箱线图；样本数少于 4 或二维坐标共线的分组会自动省略椭圆而不中断出图。右上角统计卡片只呈现上游传入文本，缺省时洁净留白。

## 不适用

不适用于只有距离矩阵或表达矩阵、尚未计算二维坐标的数据，也不用于在图内重新执行降维、PERMANOVA 或其他检验。单一分组、空分组、非有限坐标，以及同一表内混入多个不同面板级 `var_exp` / `stat_label` 取值的数据不适用；这些上游歧义应先修正。分布椭圆描述组内坐标分布。如需附加推断摘要，须由上游确认分组来源、推断单位及置换设计；对同一特征矩阵导出的聚类标签，仅作描述性展示。

## 知识关联检查

2026-12-13：新建模板主归属方法 [[methods/molecular-subtyping-clustering]]；绑定标准接口 [[interfaces/ordination-scatter-table|降维散点长表]]，作为 `(molecular-subtyping-clustering, pca)` 槽位的 `default (gold)` 候选。与只画散点或只画 marginal density 的模板不同，本模板强调亚型分布椭圆与两个边际箱线分布的严格坐标对齐。

## 数据要求

### ordination_scatter（ordination-scatter-table.csv）：降维散点长表 [[interfaces/ordination-scatter-table|降维散点长表]]

| 列 | 类型 | 含义 |
|---|---|---|
| entity_id | str | 样本/实体唯一标识 |
| dim1 | float | 第一维预计算坐标，必须有限 |
| dim2 | float | 第二维预计算坐标，必须有限 |
| group | str | 非空分组；至少 2 组 |
| var_exp_1 | float（可选） | 第一维方差解释率百分数；同一 panel 只能有一个值 |
| var_exp_2 | float（可选） | 第二维方差解释率百分数；同一 panel 只能有一个值 |
| ordination_method | str（可选） | 坐标方法标签，如 `PCoA (Bray-Curtis)` |
| stat_label | str（可选） | 上游预计算统计摘要，优先原样重排进右上卡片 |
| stat_r2 | float（可选） | `stat_label` 缺失时用于构造 `R² = …` |
| stat_p | float（可选） | `stat_label` 缺失时用于构造 `P-value = …` / `P-value < 0.001` |

### 可覆盖的 style

- `palette`：默认前两组为深红 `#B2182B` 与琥珀橙 `#E69F00`，随后按原图顺序扩展；`shapes`：默认实心圆、实心三角等 10 个形状循环
- `ellipse_level`：`0.95`；`ellipse_linetype`：`solid`
- `legend_position`：`inside`（默认主图右下角内嵌；亦支持 `right` 外置与 `auto` 长组名自动外置，同时保持主图与边际箱线对齐且右上统计卡片完整无裁切）；`legend_wrap_width`：`18`
- `x_lab` / `y_lab`：`null`（自动使用方差解释率，如 `PCoA axis1 (25.76%)`）
- `width_in`：`6.2`；`height_in`：`6.0`；`dpi`：`300`（多组或长组名时自动温和加宽/加高）

## 公开示例与许可

示例沿用库内公开 TCGA-PAAD 表达与临床切片的衍生表。表达输入锚点为 `methods/bulk-expression-preprocessing/example/tcga_paad_expr_slice.csv`，SHA-256 为 `89dc39ddf7f35507e72385ae7c425d32239491bb09574d0f2230b847c093d8d0`；临床输入锚点为 `methods/bulk-expression-preprocessing/example/tcga_paad_meta_slice.csv`，SHA-256 为 `ba7c3d433e7afe1de3de4f521aadd0ae41e891fc6ffea6e3446640084d010e1c`。二维坐标为上游预计算的 Bray–Curtis PCoA 结果；分组使用独立临床病理分级 `Grade G1-G2` vs `Grade G3-G4`，不是由同一表达矩阵聚类得到的自分组。右上卡片中的 PERMANOVA `R2` 与 `P-value` 亦为上游预计算摘要，渲染器不重算检验。示例以局部顺序号 `Entity 1..48` 取代来源标识；这些编号仅限本表作用域，不能跨表关联。致谢 The Cancer Genome Atlas Research Network。数据使用按公开数据规范；库内切片的原始 GDC 下载清单未随档保存。 [NCI GDC 数据使用政策](https://gdc.cancer.gov/analyze-data/data-analysis-policies)

## 使用记录

<!-- user:start -->
<!-- user:end -->
