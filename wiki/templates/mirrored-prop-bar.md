---
type: template
id: mirrored-prop-bar
title: 双向镜像正/负分组细胞比例条形图
status: ready
layouts: []
sources:
- methods/cell-proportion-composition
panels: []
language: python
primary_method: cell-proportion-composition
style_tier: variant
journal_style: J. Transl. Med. (2026)
tags:
- single-cell
- transcriptomics
chart_types:
- bar
keywords:
- mirrored-bar
- BayesPrism
- cell-proportion
- diverging
- TCGA-PAAD
favorite: false
---
# 双向镜像正/负分组细胞比例条形图

![[templates/mirrored-prop-bar/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]
- 语言：python
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/bar]]
- 输入接口：未声明
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/cell-proportion-composition|细胞亚群组成比例与流向分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-11-22 核对方法输出语义与模板 spec.json 契约并通过真实 PDAC 切片 verify-template 验证。
    - 依据：以 0% 为中轴双向镜像对比高/低分组各谱系反卷积比例，可切换为 variant 比例对比条形图。；前提：须完成两组样本各细胞谱系比例汇总。；适配：导出 mirrored_cell_proportions.csv（cell_type, positive_pct, negative_pct）。
    - 关系证据：methods/cell-proportion-composition.md#输出；templates/mirrored-prop-bar/spec.json；运行证据：templates/mirrored-prop-bar/verify/figure.png
<!-- facts:end -->

## 适用

以中轴 0% 对称展开两组队列（如 `LMIC-High` vs `LMIC-Low` 或转移 vs 原发）经 `BayesPrism` 反卷积或单细胞统计得到的各谱系细胞比例，按组间差值排序直观凸显免疫/基质重塑方向。对应 Li et al. (*J. Transl. Med.*, 2026) Fig. 5G / Fig. 5I 风格。

## 不适用

单组计数条形图请使用同槽位默认模板 [[templates/scp-count-bar]]。

## 知识关联检查

2026-11-22：归属主方法 [[methods/cell-proportion-composition]]；因 `(cell-proportion-composition, bar)` 槽位已由 [[templates/scp-count-bar]] 设为 `default`，本模板严格设为 `style_tier: variant` 且首标签对齐 `single-cell`。

## 数据要求

### proportions（mirrored_cell_proportions.csv）：高/低风险或阳/阴性分组的各类细胞平均比例表 （模板内联表结构）

| 列 | 类型 | 含义 |
|---|---|---|
| cell_type | str | 细胞谱系名称 |
| positive_pct | float | 阳性/高分组平均比例 (%) |
| negative_pct | float | 阴性/低分组平均比例 (%) |

### 可覆盖的 style

- `title`：`"TCGA-PAAD BayesPrism · LMIC-High vs LMIC-Low Lineage Proportions"`
- `pos_label`：`"LMIC-High (%)"`
- `neg_label`：`"LMIC-Low (%)"`
- `pos_color`：`"#d64550"`
- `neg_color`：`"#3b7ddd"`
- `dpi`：`300`
- `width_in`：`6.8`
- `height_in`：`4.8`

## 使用记录

<!-- user:start -->
<!-- user:end -->
