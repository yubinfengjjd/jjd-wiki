---
type: template
id: virtual-ko-gene-rank-lollipop
title: 野生型虚拟敲除受扰动基因排序棒棒糖与FDR双联图
status: ready
layouts: []
sources:
- methods/sctenifoldknk-virtual-knockout
- methods/genki-vgae-knockout
panels: []
language: r
primary_method: sctenifoldknk-virtual-knockout
style_tier: default
craft_tier: gold
journal_style: Patterns / NAR 2023
data_domains:
- virtual-cell
purpose: 虚拟基因敲除与扰动预测
tags:
- single-cell
- machine-learning
chart_types:
- lollipop
keywords:
- virtual-knockout
- scTenifoldKnk
- GenKI
- gene-rank
- lollipop
- waterfall
- FDR
- in-silico-knockout
favorite: false
---
# 野生型虚拟敲除受扰动基因排序棒棒糖与FDR双联图

![[templates/virtual-ko-gene-rank-lollipop/preview.png]]

<!-- facts:start -->
- 来源：[[methods/sctenifoldknk-virtual-knockout|野生型单细胞调控网络虚拟敲除（scTenifoldKnk）]] · [[methods/genki-vgae-knockout|野生型变分图自编码器虚拟敲除（GenKI）]]
- 语言：r
- 标签：single-cell、machine-learning
- 图型：[[chart-types/lollipop]]
- 输入接口：[[interfaces/virtual-ko-gene-rank-table|虚拟敲除扰动基因排序表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：[[methods/genki-vgae-knockout|野生型变分图自编码器虚拟敲除（GenKI）]]（ready） · [[methods/sctenifoldknk-virtual-knockout|野生型单细胞调控网络虚拟敲除（scTenifoldKnk）]]（ready）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于基于野生型单细胞调控网络或变分图自编码器执行虚拟基因敲除（`scTenifoldKnk`、`GenKI` 等）后的下游受扰动基因全景呈现，对应 *Patterns* / *Nucleic Acids Research* 标志性双联版式：
- **Panel A（左）**：按扰动名次排列的基因扰动效应（`z_score` 或 `distance`，可经 `--style` 切换）渐变棒棒糖/瀑布图，靶基因以暗红菱形高亮标记，下游显著基因以高对比色阶呈现，虚线标注上游 BH FDR 阈值边界，Top 受扰动基因使用白底黑框 `ggrepel` 标签无碰撞清晰标注。
- **Panel B（右）**：Top 受扰动基因的 `−log₁₀(BH FDR)` 水平条形图与 `Z-score` 渐变填色（顶部主体居中色条 + 数值内标 + 靶基因暗红加粗斜体突出）。
- 严格遵循铁律 3–8（骨架与皮肤完全解耦、零内联统计假设检验、真减号 `−` 与规范下标、零图面灰色免责脚注）。

## 不适用

- 不在绘图脚本内重算 Z 分数、卡方 P 值或 BH FDR；所有统计量必须由上游 `scTenifoldKnk` / `GenKI` 落盘后输入。
- 虚拟敲除距离/Z 分数反映野生型网络拓扑耦合度变化，不能直接解读为真实 CRISPR 敲除后的 log2FC 表达上下调方向。
- 不适用于含二维流场向量的细胞命运偏移可视化（请使用 `perturbation-fate-vector-triptych`）或单/双基因扰动表达谱对比（请使用 `perturbation-response-gi-panel`）。

## 知识关联检查

2026-12-08：归属主方法 [[methods/sctenifoldknk-virtual-knockout]]（并兼容 [[methods/genki-vgae-knockout]]），绑定标准接口 [[interfaces/virtual-ko-gene-rank-table]]，作为 `(sctenifoldknk-virtual-knockout, lollipop)` 槽位首任 `default (gold)` 模板；当前保持 `status: draft`，待 Reviewer-QA T4 联合代码与视觉终审通过后按门禁推进。

## 数据要求

### ko_gene_rank（virtual-ko-gene-rank-table.csv）：野生型网络虚拟敲除下游受扰动基因排序表（perturbation_gene, gene, distance, z_score, [fc], p_value, p_adj, rank, [cell_type, method_id]） [[interfaces/virtual-ko-gene-rank-table|虚拟敲除扰动基因排序表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| perturbation_gene | str | 必需 | 被虚拟敲除或扰动的靶基因符号（如 KO 目标基因） |
| gene | str | 必需 | 受影响的下游响应基因符号 |
| distance | float | 必需 | 扰动前后网络流形对齐或潜在表征空间距离（如 scTenifoldKnk 欧氏距离、GenKI 潜空间偏移距离） |
| z_score | float | 必需 | 标准化虚拟敲除扰动效应 Z 分数 |
| fc | float | 可选 | 平方距离相对背景均值的倍比（如 scTenifoldKnk FC = distance^2 / mean(distance^2)） |
| p_value | float | 必需 | 原生统计检验名义 P 值（如卡方检验或置换检验） |
| p_adj | float | 必需 | 多重假设检验校正后的 BH FDR 显著性值 |
| rank | int | 必需 | 按扰动效应显著性/距离降序排列的基因名次（1 为最显著受扰动基因） |
| cell_type | str | 可选 | 开展野生型网络构建与虚拟敲除的细胞类型或谱系背景 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

### 可覆盖的 style

- `width_in`：`10.6`
- `height_in`：`4.9`
- `dpi`：`300`
- `rank_metric`：`"z_score"`
- `fdr_threshold`：`0.05`
- `top_k_label`：`10`
- `top_k_bar`：`15`
- `target_color`：`"#B2182B"`
- `sig_low_color`：`"#3B82C4"`
- `sig_high_color`：`"#D95F02"`
- `ns_color`：`"#B8C2CC"`
- `bar_low_color`：`"#6BAED6"`
- `bar_mid_color`：`"#2171B5"`
- `bar_high_color`：`"#08306B"`
- `font_family`：`"sans"`
- `base_size`：`10.5`
- `frame_style`：`"box"`
- `legend_position`：`"top"`
- `show_fc_badge`：`true`
- `title`：`""`
- `panel_a_title`：`"Virtual KO Perturbation Rank"`
- `panel_b_title`：`"Top Perturbed Genes"`

## 使用记录

<!-- user:start -->
<!-- user:end -->
