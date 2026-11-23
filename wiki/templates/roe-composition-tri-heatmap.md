---
type: template
id: roe-composition-tri-heatmap
title: 顶部构成+左侧比例+Log2(Ro/e) 三联对齐热图
status: ready
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- heatmap
keywords:
- roe
- composition
- tri-panel
- heatmap
- myeloid
- arthritis
favorite: false
---
# 顶部构成+左侧比例+Log2(Ro/e) 三联对齐热图

![[templates/roe-composition-tri-heatmap/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/heatmap]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

将顶部按亚群归一化的疾病来源堆叠条、左侧按疾病归一化的亚群构成堆叠条与中心白边柔色 log2(Ro/e) 富集偏好热图严格 1:1 网格对齐。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 2B 风格。

## 不适用

需要同步展示单因素 Cox 森林图或生存风险比时，改用 [[templates/roe-cox-heatmap]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-proportion-composition]]，槽位 `(cell-proportion-composition, heatmap)` 设为 `style_tier: variant`（`journal_style: J. Transl. Med. (2026)`），示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### roe（roe_matrix.csv）：条件 x 细胞亚群 Ro/e 组织偏好长表（condition, subtype, observed, log2_Ro_e） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
