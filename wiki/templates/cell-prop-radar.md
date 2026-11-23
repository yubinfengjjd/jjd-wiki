---
type: template
id: cell-prop-radar
title: 细胞亚群跨条件雷达图（Radar）
status: ready
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: r
primary_method: cell-proportion-composition
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- radial
keywords:
- radar
- ggradar
- cell-proportion
- pan-disease
- arthritis
favorite: false
---
# 细胞亚群跨条件雷达图（Radar）

![[templates/cell-prop-radar/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/radial]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-23 核对契约并通过 Paper #4 真实 PB 比例表 verify-template 验证。
    - 依据：多疾病条件下的细胞大类/亚群构成比例可绘制为默认（default）跨条件雷达图；模板不计算比例或卡方检验。；前提：每个疾病条件在各细胞谱系上的比例归一化一致（0-1）。；适配：导出 cell_prop_radar.csv（condition, major_lineage, prop）。
    - 关系证据：methods/cell-proportion-composition.md#输出；templates/cell-prop-radar/spec.json；运行证据：templates/cell-prop-radar/verify/figure.png
<!-- facts:end -->

## 适用

基于原生 `ggradar::ggradar()` 绘制多疾病条件（如 Healthy/AS/JIA/RA/TNF）在各细胞大类上的构成比例雷达图，直观对比不同疾病状态的谱系偏移。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 1I 风格。

## 不适用

细胞亚群超过 12 个或需做样本级箱线统计检验时，建议改用 [[templates/stage-boxplot-jitter-sig]] 或 [[templates/cell-prop-flow-bar]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-proportion-composition]]，占用新建槽位 `(cell-proportion-composition, radial)` 设为 `style_tier: default`，示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### proportions（cell_prop_radar.csv）：跨疾病条件与主要细胞谱系的比例长表（condition, major_lineage, prop） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
