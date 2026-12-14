---
type: template
id: irgsea-rra-tile-heatmap
title: 多方法 RRA 双向显著性矩形热图
status: draft
layouts: []
sources:
- methods/gene-set-scoring
panels: []
language: r
primary_method: gene-set-scoring
style_tier: variant
craft_tier: gold
journal_style: Standard
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- irgsea
- robust-rank-aggregation
- rra
- hallmark
- untested-cross
favorite: false
---
# 多方法 RRA 双向显著性矩形热图

![[templates/irgsea-rra-tile-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/gene-set-scoring|基因集与通路签名打分]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/irgsea-rra-summary-table|多方法 RRA 双向通路显著性汇总表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 `irGSEA` 等多算法单细胞基因集打分整合后的 RRA 双向（`up`/`down`）通路显著性总览：每个细胞亚群紧邻排列 `down` 与 `up` 两列，通路行按方向显著性得分层次聚类，单元格用白缝矩形四态色块区分上调显著、下调显著、不显著与未检验，显著格标注 `*` 至 `****`，未检验格显式标注灰色 `×`。适合同时比较多亚群、多通路与双向检验状态，尤其适合存在“该方向未进入检验”而非“检验后不显著”的结果表。

## 不适用

不适用于逐细胞或逐样本连续打分矩阵；不适用于只有单一方向、没有 `untested` 语义或不能提供 `(pathway, cluster, direction)` 唯一联合键的表；也不应把缺失方向组合擅自补成 `nonsignificant`。需要气泡尺寸编码 RRA 显著性时使用 [[templates/irgsea-bidirectional-rra-bubble|双向多亚群通路富集气泡图（含左聚类树与未检叉号标记）]]。

## 知识关联检查

2026-12-14：归属主方法 [[methods/gene-set-scoring]]，绑定标准接口 [[interfaces/irgsea-rra-summary-table|多方法 RRA 双向通路显著性汇总表]]；填补 `(gene-set-scoring, heatmap)` 中 `irGSEA::irGSEA.heatmap` 风格四态矩形热图空缺，并与既有 `irgsea-bidirectional-rra-bubble` 的 `bubble` 槽位严格区分。实现保留原生 `ComplexHeatmap` 白缝、顶部 `Cluster`/`Direction` 双注释条、IGV 色序与星号阈值，同时修复原生热图将 `untested` 折叠为不显著的统计歧义。

## 数据要求

### rra_summary（irgsea-rra-summary-table.csv）：多方法 RRA 双向通路显著性长表 [[interfaces/irgsea-rra-summary-table|多方法 RRA 双向通路显著性汇总表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| pathway | str | 必需 | 通路、Hallmark 或基因集名称 |
| cluster | str | 必需 | 细胞亚群、轨迹状态或分组名称 |
| direction | str | 必需 | 双向富集检验方向（`up` 或 `down`） |
| status | str | 必需 | 检验状态：`significant`、`nonsignificant` 或 `untested` |
| rra_pvalue | float | 可选 | RRA 聚合原始 P 值；`untested` 行允许为 NA |
| rra_padj | float | 可选 | 多重校正后 RRA P 值；显著性星号优先使用此列 |
| n_methods_direction | int | 可选 | 该方向上支持检验的打分算法个数 |
| cluster_order | int | 可选 | 亚群列显示顺序 |
| pathway_order | int | 可选 | 通路行显示顺序 |

`(pathway, cluster, direction)` 必须唯一。星号严格仅绘制在 `status == "significant"` 单元格内（`nonsignificant` 格永不标星），且单一面板只选用一个一致的 P 值列（存在非全缺失 `rra_padj` 时全表采用 `rra_padj` 并标图例 `Adjusted P`，否则采用 `rra_pvalue` 并标图例 `P Value`，严禁逐行混用原始 P 与校正 P；所有 `significant` 行在所选列不得缺失）。默认扩展 24 色 IGV 衍生色板并在 >24 亚群时衔接 `hcl.colors`，按 Cairo 实测通路名宽自动预留右侧空间。模板默认 `top_n = 25`，优先保留含显著格的通路，再按输入顺序补足非显著/未检行，以完整呈现四态。

### 可覆盖的 style

- `top_n`：`25`
- `width_in`：`null`（未设置时按列数与通路名长度自适应）
- `height_in`：`null`
- `dpi`：`300`

## 公开示例与许可

`example/irgsea-rra-summary-table.csv` 含 900 行（50 个 MSigDB Hallmark 通路 × 9 个 pbmc3k 细胞亚群 × up/down 双方向），完整覆盖显著、非显著与未检验状态。上游公开数据为 10x Genomics “3k PBMCs from a Healthy Donor”（CC BY 4.0；仅使用重索引后的聚合分析表）与 MSigDB Hallmark H（CC BY 4.0 范围）；Cell Ranger 输入包 SHA-256 `847d6ebd9a1ec9a768f2be7e40ca42cbfe75ebeb6d76a4c24167041699dc28b5`，冻结完整汇总表 `GP-21_irgsea_rra_complete_summary.csv` SHA-256 `cf8015f356fdc05c0f2db0e2c1645384c7c03ba4aa6d722f107d6b2b8a7722c8`。本示例 CSV SHA-256 `cce0c0f94c4cd2297043173a363710b996fbe7e19b740eedb6ffa6fa120309c7`。

## 使用记录

<!-- user:start -->
<!-- user:end -->
