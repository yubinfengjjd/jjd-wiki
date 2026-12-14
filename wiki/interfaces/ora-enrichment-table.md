---
type: interface
slug: ora-enrichment-table
title: 多亚群ORA功能通路富集结果表
columns:
  cluster:
    type: str
    description: 细胞亚群、模块或基因集合名称
    required: true
  pathway_id:
    type: str
    description: 通路数据库唯一编号（如 hsa04512、GO:0001525）
    required: true
  description:
    type: str
    description: 富集通路完整可读名称
    required: true
  count:
    type: int
    description: 命中该通路的显著前景基因个数（正整数）
    required: true
  p_value:
    type: float
    description: 超几何/Fisher 过表征检验原始 P 值
    required: true
  p_adjust:
    type: float
    description: 多重检验校正后 P 值（BH/FDR，范围由 adjust_scope 明示）
    required: true
  gene_ratio:
    type: str
    description: 前景命中比例（如 12/85 或浮点比值），可选
    required: false
  bg_ratio:
    type: str
    description: 背景基因集比例（如 110/8000），可选
    required: false
  universe_definition:
    type: str
    description: 背景基因集（Universe）定义声明（如 expressed_genes_n18420 或 org.Hs.eg.db_KEGG_all），可选
    required: false
  adjust_scope:
    type: str
    description: 多重检验校正作用域声明（如 per_cluster_BH 或 global_BH），可选
    required: false
---
# 多亚群ORA功能通路富集结果表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cluster | str | 必需 | 细胞亚群、模块或基因集合名称 |
| pathway_id | str | 必需 | 通路数据库唯一编号（如 hsa04512、GO:0001525） |
| description | str | 必需 | 富集通路完整可读名称 |
| count | int | 必需 | 命中该通路的显著前景基因个数（正整数） |
| p_value | float | 必需 | 超几何/Fisher 过表征检验原始 P 值 |
| p_adjust | float | 必需 | 多重检验校正后 P 值（BH/FDR，范围由 adjust_scope 明示） |
| gene_ratio | str | 可选 | 前景命中比例（如 12/85 或浮点比值），可选 |
| bg_ratio | str | 可选 | 背景基因集比例（如 110/8000），可选 |
| universe_definition | str | 可选 | 背景基因集（Universe）定义声明（如 expressed_genes_n18420 或 org.Hs.eg.db_KEGG_all），可选 |
| adjust_scope | str | 可选 | 多重检验校正作用域声明（如 per_cluster_BH 或 global_BH），可选 |

- 产出方法：[[methods/gene-set-enrichment|基因集富集分析]]
- 读取方法：无
- 使用的模板：[[templates/kegg-ora-faceted-burgundy-bars|多亚群分面酒红水平 KEGG-ORA 富集条图]] · [[templates/kegg-ora-multicluster-dotmatrix|多亚群 KEGG-ORA 通路气泡矩阵图]] · [[templates/ora-richfactor-dotplot|单队列通路富集因子气泡点图]]
<!-- facts:end -->

## 含义

一行代表一个亚群 `cluster` 在过表征富集分析（ORA，如 `clusterProfiler::enrichKEGG` / `enrichGO`）中命中一条功能通路 `pathway_id` 的统计汇总。**必须显式记录 `universe_definition`（背景基因全集）与 `adjust_scope`（按亚群内 BH 还是跨全表全局 BH）**，严禁把未注明背景集的自由文本表当作可比富集结果。与 `pathway-score-table` 的区别：前者是逐细胞/逐样本单样本打分（AUCell/ssGSEA/GSVA），本表是离散差异基因集合的超几何过表征统计。文件名固定为 `ora-enrichment-table.csv`。

<!-- user:start -->
<!-- user:end -->
