---
type: template
id: ora-richfactor-dotplot
title: 单队列通路富集因子气泡点图
status: draft
layouts: []
sources:
- methods/gene-set-enrichment
panels: []
language: r
primary_method: gene-set-enrichment
style_tier: default
craft_tier: gold
journal_style: Standard
tags:
- transcriptomics
- metabolomics
chart_types:
- dotplot
keywords:
- ora
- enrichment-factor
- rich-factor
- go-bp
- spectral
favorite: false
---
# 单队列通路富集因子气泡点图

![[templates/ora-richfactor-dotplot/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-enrichment|基因集富集分析]]
- 语言：r
- 标签：transcriptomics、metabolomics
- 图型：[[chart-types/dotplot]]
- 输入接口：[[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/gene-set-enrichment|基因集富集分析]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于一个 cluster/队列的 ORA 通路富集结果，横轴为连续富集强度指标、纵轴为按该指标升序排列的通路名，点大小表示命中基因数，颜色表示 `-log10(p_adjust)`。默认 `x_metric = "enrichment_factor"`，由 `gene_ratio` 与 `bg_ratio` 精确计算 `(Count/G_den)/(B_num/B_den)` 并绘制红色虚线 `x = 1` 基线；切换 `rich_factor` 或 `gene_ratio` 时轴名随指标诚实改变，且不绘制对 Rich factor/Gene ratio 无意义的 `x = 1` 基线。

## 不适用

不适用于多亚群并列 ORA 矩阵（可比较 [[templates/kegg-ora-multicluster-dotmatrix|多亚群 KEGG-ORA 通路气泡矩阵图]]），也不适用于没有明确前景/背景比例或背景基因集定义的自由文本富集表。模板不执行 `enrichGO()`、`enrichKEGG()` 或任何超几何检验；`gene_ratio` 为 `n/d` 形式时还会校验分子等于 `count`。

## 知识关联检查

2026-12-14：归属主方法 [[methods/gene-set-enrichment]]，绑定 [[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]] 并填补 `(gene-set-enrichment, dotplot)` 默认槽位；与多亚群离散矩阵模板在面板粒度和连续 X 指标上严格区分。实现保留 11 色反向 `Spectral` 显著性色标、实心不透明圆点（`alpha = 1.0`）、纯黑全框、淡灰主网格、右侧竖直 `−log10(FDR)` 色条和 Count 尺寸图例，支持空格/下划线/斜杠安全断行与 Cairo 实测宽保底绘图区，并严格区分 `Enrichment factor` 与 `Rich factor` 的数学定义。

## 数据要求

### ora_enrichment（ora-enrichment-table.csv）：单 cluster ORA 富集结果表 [[interfaces/ora-enrichment-table|多亚群ORA功能通路富集结果表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cluster | str | 必需 | 基因集合、亚群或模块名；本模板要求恰好一个取值 |
| pathway_id | str | 必需 | 通路数据库唯一编号；本表内唯一 |
| description | str | 必需 | 富集通路完整可读名称 |
| count | int | 必需 | 命中该通路的前景基因数（正整数） |
| p_value | float | 必需 | 上游 ORA 原始 P 值 |
| p_adjust | float | 必需 | 多重校正后 P 值（BH/FDR） |
| gene_ratio | str | 必需* | 前景命中比例（如 `61/799`）或数值比例 |
| bg_ratio | str | 必需* | 背景命中比例（如 `353/12003`）或数值比例 |
| universe_definition | str | 可选 | 背景基因全集定义声明 |
| adjust_scope | str | 可选 | 多重校正作用域声明 |

*接口层面两比例列为可选，但本模板计算连续富集指标时二者必须存在；`rich_factor` 额外要求 `bg_ratio` 为可解析的 `B_num/B_den` 形式，以便计算 `count / B_num`。

### 可覆盖的 style

- `title`：`""`
- `x_metric`：`"enrichment_factor"`，可选 `"rich_factor"` / `"gene_ratio"`
- `wrap_width`：`40`
- `count_label`：`"Gene Count"`
- `width_in`：`null`
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

`example/ora-enrichment-table.csv` 含 20 行 Gene Ontology Biological Process（GO:BP）富集结果，基于 Pack A `airway` `trt vs untrt` 差异表达与 Entrez 映射（923 个显著 DEG 唯一 Entrez ID / 14,504 个非缺失 padj 背景唯一 Entrez ID，见冻结映射表 `GP-28_airway_kegg_gene_universe_mapping`），使用 `clusterProfiler 4.16.0`、`org.Hs.eg.db 3.21.0` 与 `GO.db 3.21.0` 离线执行 `enrichGO(ont = "BP", pvalueCutoff = 1, qvalueCutoff = 1)` 产出：GO:BP 注释有效分母为 `799 / 12,003`，共对 `4,491` 个非零命中项执行全局 BH 校正，按 `(p.adjust, pvalue)` 升序截取前 20 条。**本模板明确排除 `GP-28_airway_kegg_ora_full.csv` 及任何 KEGG REST API 派生表进入 Git 示例**，因为 KEGG API 输出仅限相应学术使用口径、不能作为无条件公开发行示例。换表验证使用 `msigdbr 26.1.1` Human MSigDB Hallmark H 集合（有效分母 `317 / 3,561`，对 `49` 个非零命中项执行全局 BH 校正，按 `(p.adjust, pvalue)` 升序截取前 15 条）。

- **数据署名与许可**：Gene Ontology（The Gene Ontology Consortium; Ashburner et al. 2000; The Gene Ontology Consortium 2023；引用说明 `https://geneontology.org/docs/go-citation-policy/`）与 MSigDB Hallmark H（Broad Institute / Liberzon et al. 2015；集合页 `https://www.gsea-msigdb.org/gsea/msigdb/human/collections.jsp#H`）均采用 CC BY 4.0（`https://creativecommons.org/licenses/by/4.0/`）；`airway` 实验数据包为 Bioconductor LGPL / 原文 CC BY 4.0。
- **校验指纹**：Pack A `source_manifest.json` SHA-256 `6cf8f4fb096d3abae510985fd8adedc857f32345bcbe8b647484c62fbdddc70e`；本示例 CSV SHA-256 `09f43b76164a9b8f2d39b813c051e91352af52a1cb872235fbbee70d0ca1cb07`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
