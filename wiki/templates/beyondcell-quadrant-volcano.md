---
type: template
id: beyondcell-quadrant-volcano
title: 单细胞药敏双阈值象限散点/火山图（Beyondcell）
status: ready
layouts: []
sources:
- methods/drug-sensitivity-repositioning
panels: []
language: python
primary_method: drug-sensitivity-repositioning
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- computational-drug-design
- single-cell
chart_types:
- volcano
keywords:
- beyondcell
- drug-response
- quadrant-scatter
- pct-diff
- Log2FC
- PDAC
favorite: false
---
# 单细胞药敏双阈值象限散点/火山图（Beyondcell）

![[templates/beyondcell-quadrant-volcano/preview.png]]

<!-- facts:start -->
- 来源：[[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]]
- 语言：python
- 标签：computational-drug-design、single-cell
- 图型：[[chart-types/volcano]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：Beyondcell 双阈值（Log2FC × pct.1-pct.2）象限药敏筛选散点图，作为 (drug-sensitivity-repositioning, volcano) 默认模板。；前提：完成目标亚群药敏差异统计。；适配：导出 beyondcell_quadrant_drugs.csv。
    - 关系证据：methods/drug-sensitivity-repositioning.md#输出；templates/beyondcell-quadrant-volcano/spec.json；运行证据：templates/beyondcell-quadrant-volcano/verify/figure.png
<!-- facts:end -->

## 适用

展示单细胞药敏差异分析（`beyondcell`）的 `Average Log2 Fold Change` vs `pct.1 - pct.2` 双虚线象限筛选散点图，高亮右上象限显著敏感化合物并引线标注 Top 药物名。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 7D 风格。

## 不适用

按单轴 ΔBCS 排序对比敏感/耐药药物请使用 [[templates/drug-sensitivity-rank-lollipop]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/drug-sensitivity-repositioning]]，占用新建槽位 `(drug-sensitivity-repositioning, volcano)` 设为 `style_tier: default`。

## 数据要求

### drugs（beyondcell_quadrant_drugs.csv）：候选药物 avg_log2FC 与阳性细胞比例差值 (pct.1 - pct.2) 散点表 （模板内联表结构）

- 矩阵/自由列结构，按模板示例表格式提供输入。

### 可覆盖的 style

- `title`：`"PDAC LMIC · Beyondcell Drug Response"`
- `fc_threshold`：`1.2`
- `diff_threshold`：`0.2`
- `dpi`：`300`
- `width_in`：`5.8`
- `height_in`：`4.8`

## 使用记录

<!-- user:start -->
<!-- user:end -->
