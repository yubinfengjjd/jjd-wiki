---
type: template
id: irgsea-bidirectional-rra-bubble
title: 双向多亚群通路富集气泡图（含左聚类树与未检叉号标记）
status: ready
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: default
craft_tier: gold
journal_style: npj Precision Oncology 2026
tags:
- single-cell
- transcriptomics
chart_types:
- bubble
keywords:
- irgsea
- rra
- bidirectional-bubble
- dendrogram
- untested-cross
favorite: false
---
# 双向多亚群通路富集气泡图（含左聚类树与未检叉号标记）

![[templates/irgsea-bidirectional-rra-bubble/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/bubble]]
- 输入接口：[[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/gene-set-enrichment|基因集富集分析]]（ready） · [[methods/gene-set-scoring|基因集与通路签名打分]]（ready） · [[methods/immune-infiltration-tme|肿瘤微环境与免疫浸润评估]]（ready） · [[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `irGSEA` 等多算法 RRA 跨细胞亚群双向（`up`/`down`）通路富集结果展示，集成左侧通路层次聚类树、顶部 `Cluster + Direction` 双色条、珊瑚红/青蓝显著性气泡尺寸编码，并将无检验记录的缺失方向格显式渲染为灰色叉号 `×`（配纯黑图例键），杜绝将未检验误解为不显著，对应 Sun et al. (*npj Precision Oncology*, 2026;10:452) Fig. 2N / SFig. 1C–D 铁律 7 标杆画风。

## 不适用

不适用于单一连续均值色阶表达点图（请使用 `seurat-faceted-multibox-dotplot`）。

## 知识关联检查

2026-11-28：归属主方法 [[methods/gene-set-scoring]]，填补空白槽位 `(gene-set-scoring, bubble)` 设为 `style_tier: default` (`craft_tier: gold`)；绑定标准接口 [[interfaces/pathway-score-table]]；真实小样本取自 PMC13788201 `fig02_irgsea_cancersea.rds`（84 个检验格 + 56 个未检格精确区分）。

## 数据要求

### pathway_rra（pathway-score-table.csv）：多亚群×通路双向（up/down）富集显著性长表（缺失组合自动标灰叉号 ×） [[interfaces/pathway-score-table|通路富集与多算法基因集打分表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| entity_id | str | 必需 | 细胞条形码（单细胞）或样本 ID（Bulk） |
| group | str | 必需 | 实验分组或临床表型 |
| cell_type | str | 可选 | 细胞类型或亚群名称（Bulk 场景可填 Bulk） |
| pathway | str | 必需 | 通路、GO/KEGG 条目或主题基因集名称（如 Lactylation） |
| score_aucell | float | 可选 | AUCell 算法计算的活动度得分 |
| score_ucell | float | 可选 | UCell 秩次打分结果 |
| score_ssgsea | float | 可选 | ssGSEA 富集得分 |
| padj | float | 可选 | 富集检验或组间打分差异校正后 P 值 |

### 可覆盖的 style

- `title`：`""`
- `cell_types`：`[]`
- `width_in`：`6.8`
- `height_in`：`5.4`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
