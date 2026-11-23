---
type: template
id: spatial-hotspot-ternary
title: 空间热点重心三元坐标图（SpottedPy Ternary）
status: ready
layouts: []
sources:
- methods/spatial-transcriptomics-microenvironment
panels: []
language: r
primary_method: spatial-transcriptomics-microenvironment
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- ternary
keywords:
- SpottedPy
- ternary
- barycentric
- hotspot
- Visium
favorite: false
---
# 空间热点重心三元坐标图（SpottedPy Ternary）

![[templates/spatial-hotspot-ternary/preview.png]]

<!-- facts:start -->
- 来源：[[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/ternary]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/spatial-transcriptomics-microenvironment|空间转录组空间域识别、微生态定位与微环境解析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-23 核对契约并通过 Paper #4 真实 GSM7146857 SpottedPy 三元表 verify-template 验证。
    - 依据：SpottedPy Getis-Ord Gi* 计算的功能特征热点到三大空间锚点域的重心权重可绘制为默认（default）三元坐标图；模板不执行空间热点检验。；前提：三列重心权重非负且总和归一化为 1。；适配：导出 spottedpy_ternary.csv（signature, pct_cnbp_hot, pct_cnbp_cold, pct_myeloid_hot）。
    - 关系证据：methods/spatial-transcriptomics-microenvironment.md#输出；templates/spatial-hotspot-ternary/spec.json；运行证据：templates/spatial-hotspot-ternary/verify/figure.png
<!-- facts:end -->

## 适用

将 Visium 切片中各功能特征热点到三大空间锚点域（目标亚群热点、冷点与背景髓系热点）的相对距离投影为等边三角形重心坐标，并绘制各通路质心标记。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 4B 风格。

## 不适用

仅比较两组空间热点距离分布时，建议改用半小提琴/箱线对比图。

## 知识关联检查

2026-11-23：归属主方法 [[methods/spatial-transcriptomics-microenvironment]]，占用新建槽位 `(spatial-transcriptomics-microenvironment, ternary)` 设为 `style_tier: default`，示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### ternary_coords（spottedpy_ternary.csv）：SpottedPy 三元质心比例坐标表（signature, pct_cnbp_hot, pct_cnbp_cold, pct_myeloid_hot） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
