---
type: template
id: multicluster-deg-manhattan
title: 多亚群差异基因曼哈顿散点图（jjVolcano风格）
status: ready
layouts: []
sources:
- methods/differential-expression
panels: []
language: r
primary_method: differential-expression
style_tier: default
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- scatter
keywords:
- jjVolcano
- manhattan
- DEG
- FindAllMarkers
- multi-cluster
favorite: false
---
# 多亚群差异基因曼哈顿散点图（jjVolcano风格）

![[templates/multicluster-deg-manhattan/preview.png]]

<!-- facts:start -->
- 来源：[[methods/differential-expression|差异表达分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/scatter]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/differential-expression|差异表达分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-23 核对契约并通过 Paper #4 真实滑膜 DEG 表 verify-template 验证。
    - 依据：多细胞亚群 FindAllMarkers 差异表达结果可绘制为默认（default）多亚群曼哈顿散点图并高亮各亚群 Top N 标志基因；模板不执行差异检验。；前提：所有亚群使用统一的 log2FC 阈值与校正口径。；适配：导出 multicluster_deg.csv（cluster, gene, avg_log2FC, p_val_adj）。
    - 关系证据：methods/differential-expression.md#输出；templates/multicluster-deg-manhattan/spec.json；运行证据：templates/multicluster-deg-manhattan/verify/figure.png
<!-- facts:end -->

## 适用

按细胞亚群横向排列差异表达基因 `avg_log2FC` 散点，高亮各亚群 Top N 代表基因并以 `ggrepel` 防重叠标注，底部以彩色区块带标识亚群。对应 Wang et al. (*J. Transl. Med.*, 2026) Fig. 1J / Fig. S2C 风格。

## 不适用

仅比较两个分组的经典单火山图请改用 [[templates/bulk-de-volcano]]。

## 知识关联检查

2026-11-23：归属主方法 [[methods/differential-expression]]，占用新建槽位 `(differential-expression, scatter)` 设为 `style_tier: default`，示例数据取自 Paper #4 (`PMC13169754`) 真实实跑输出表。

## 数据要求

### deg_table（multicluster_deg.csv）：多细胞亚群差异表达基因表（cluster, gene, avg_log2FC, p_val_adj） （模板内联表结构）

- 按模板示例表格式提供 CSV 输入。

## 使用记录

<!-- user:start -->
<!-- user:end -->
