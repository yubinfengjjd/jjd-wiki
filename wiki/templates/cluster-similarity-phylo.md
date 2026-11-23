---
type: template
id: cluster-similarity-phylo
title: 无根层级细胞亚群相似度系统发育树
status: ready
layouts: []
sources:
- methods/cell-type-annotation
panels: []
language: r
primary_method: cell-type-annotation
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- dendrogram
keywords:
- ape
- phylo
- unrooted-tree
- cluster-similarity
- dendrogram
favorite: false
---
# 无根层级细胞亚群相似度系统发育树

![[templates/cluster-similarity-phylo/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-type-annotation|细胞类型注释]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/dendrogram]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/cell-type-annotation|细胞类型注释]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-23 核对契约并通过 Paper #4 真实滑膜髓系相似度矩阵 verify-template 验证。
    - 依据：注释后各细胞亚群的平均表达距离矩阵可绘制为默认（default）无根层级相似度树以验证谱系亲缘关系；模板不执行注释或距离计算。；前提：距离矩阵行列名严格对齐注释后的细胞亚群且对称非负。；适配：导出 similarity_dist_matrix.csv（对称距离方阵）。
    - 关系证据：methods/cell-type-annotation.md#输出；templates/cluster-similarity-phylo/spec.json；运行证据：templates/cluster-similarity-phylo/verify/figure.png
<!-- facts:end -->

## 适用

基于原生 `ape::as.phylo(hclust(as.dist(...)))` 绘制无根层级相似度树，并以谱系分支配色点与 `ggrepel` 防重叠标签呈现巨噬细胞、单核细胞与树突状细胞的转录组亲缘关系。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 3B / Fig. S2G 风格。

## 不适用

有根时间演化树或样本聚类热图请改用经典聚类热图模板。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-type-annotation]]，占用新建槽位 `(cell-type-annotation, dendrogram)` 设为 `style_tier: default`，示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### dist_matrix（similarity_dist_matrix.csv）：细胞亚群间转录组距离对称矩阵（首列为亚群名） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
