---
type: template
id: radial-arc-cor-track
title: 四分之一圆弧相关性与比例同心轨道图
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
- radial-bar
keywords:
- radial-bar
- quarter-circle
- concentric-arc
- proportion-correlation
favorite: false
---
# 四分之一圆弧相关性与比例同心轨道图

![[templates/radial-arc-cor-track/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/radial-bar]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-23 核对契约并通过 Paper #4 真实样本比例表 verify-template 验证。
    - 依据：供体/样本级双亚群比例与相关性排序可绘制为默认（default）四分之一圆弧同心轨道图；模板不重算相关性检验。；前提：样本级比例表含 orig.ident、condition 及排序目标比例列。；适配：导出 sample_proportion_corr.csv（orig.ident, condition, cnbp_prop, cd56pos_prop）。
    - 关系证据：methods/cell-proportion-composition.md#输出；templates/radial-arc-cor-track/spec.json；运行证据：templates/radial-arc-cor-track/verify/figure.png
<!-- facts:end -->

## 适用

在 90° 四分之一圆象限内绘制多层实心同心弧形条带，清晰排序展示各样本或配对特征的丰度比例及相关性数值。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 7K 风格。

## 不适用

超过 20 个条带或含负值双向数据时，建议改用水平棒棒糖图或条形图。

## 知识关联检查

2026-11-23：归属主方法 [[methods/cell-proportion-composition]]，占用新建槽位 `(cell-proportion-composition, radial-bar)` 设为 `style_tier: default`，示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### sample_props（sample_proportion_corr.csv）：样本级双细胞亚群比例对照表（orig.ident, condition, cnbp_prop, cd56pos_prop） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
