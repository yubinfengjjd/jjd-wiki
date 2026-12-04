---
type: template
id: multivar-lm-adjusted-forest
title: 多变量线性回归Beta与FDR森林图
status: ready
layouts: []
sources:
- methods/regression-resampling-evaluation
panels: []
language: r
primary_method: regression-resampling-evaluation
style_tier: default
craft_tier: gold
journal_style: Journal of Translational Medicine 2026
tags:
- transcriptomics
- 实验统计
chart_types:
- forest
keywords:
- forest-plot
- linear-regression
- beta
- fdr
- multivariable
- null-zero
favorite: false
---
# 多变量线性回归Beta与FDR森林图

![[templates/multivar-lm-adjusted-forest/preview.png]]

<!-- facts:start -->
- 来源：[[methods/regression-resampling-evaluation|回归模型的重采样评估与折外预测]]
- 语言：r
- 标签：transcriptomics、实验统计
- 图型：[[chart-types/forest]]
- 输入接口：[[interfaces/linear-regression-forest-table|多变量线性回归 Beta 效应量森林表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/regression-resampling-evaluation|回归模型的重采样评估与折外预测]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-12-04 已在 verify_multivar-lm-hc3-clinical-forest.R 中以合成 60 例临床夹具端到端验通 forest_table -> templates/multivar-lm-adjusted-forest/code/render.R；尚未在独立真实课题跑完整跨库流程。
    - 依据：multivar-lm-hc3-clinical-forest 通过显式同口径参数 forest_inference（"HC3" 或 "OLS"，默认 "HC3"）输出严格对齐 linear-regression-forest-table 契约的标准 forest_table（同时保留完整双口径 results 表），可无缝驱动森林图模板；计算与绘图严格解耦。；前提：患者/样本级已去重，且结局为连续变量（严禁对连续 lm 套用二分类 EPV 规则），声明的协变量列缺失即报错拦截。；forest_table 必须成套映射同一推断口径（HC3 或 OLS 的 CI/P/BH-FDR），严禁混用不同推断口径；双口径全表保留于 results。；适配：导出 res$forest_table 为 linear-regression-forest-table.csv 直接喂给 templates/multivar-lm-adjusted-forest/code/render.R。
    - 关系证据：methods/regression-resampling-evaluation.md#输出；templates/multivar-lm-adjusted-forest/spec.json；templates/multivar-lm-adjusted-forest/verify/verify.json；运行证据：无
<!-- facts:end -->

## 适用

适用于连续型临床指标或生物标志物的多变量协变量校正线性回归（`lm`）森林图，以专用接口强制声明加性系数 `beta`、`null_value = 0.0`（彻底隔离 `OR/HR` 的 `null = 1`）、`lower <= beta <= upper` 与多重校正 `fdr`，右侧锁行零重叠对齐 `P` 与 `FDR` 读数，显著行（`FDR < fdr_cutoff`）自动高亮。对应 Wang et al. (*Journal of Translational Medicine*, 2026;24:673) SFig. 9A 标杆工艺。

## 不适用

不适用于比值尺度（`OR`、`HR`、`RR`，无效线 `null = 1`）的生存或 Logistic 回归森林图（请使用 `aligned-table-arrow-forest`）。

## 知识关联检查

2026-12-04：归属主方法 [[methods/regression-resampling-evaluation]]，作为 `(regression-resampling-evaluation, forest)` 新槽位 `default (gold)` 模板；经 `rwiki check-dup` 确认与 `aligned-table-arrow-forest`（生存 `OR/HR`）和 `scdist-perturbation-ci-forest`（单细胞扰动）无冲突；绑定专用接口 [[interfaces/linear-regression-forest-table]]；已通过 1 行/14 行、全负/跨零/全正 Beta、区间合法性校验与长标签压测。

## 数据要求

### forest_table（linear-regression-forest-table.csv）：多变量协变量校正线性回归 Beta、95% CI、P 与 FDR 效应量森林表（null_value 默认 0.0） [[interfaces/linear-regression-forest-table|多变量线性回归 Beta 效应量森林表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| label | str | 必需 | 临床指标或协变量暴露行标签（按显示顺序排列） |
| beta | float | 必需 | 协变量校正线性回归回归系数 Beta 点估计（连续加性尺度，无效值 null_value 默认为 0） |
| lower | float | 必需 | Beta 95% 置信区间下限（满足 lower <= beta <= upper） |
| upper | float | 必需 | Beta 95% 置信区间上限（满足 lower <= beta <= upper） |
| p_value | float | 必需 | 上游线性模型原始双侧 P 值（模板不重算） |
| fdr | float | 必需 | 多重检验校正 FDR（BH）值（模板不重算） |
| n | int | 可选 | 可选模型有效样本量 |
| null_value | float | 可选 | 可选零假设参考线数值（连续 Beta 固定默认 0.0，严禁与 OR/HR 的 1.0 混淆） |

### 可覆盖的 style

- `title`：`"Multivariable adjusted linear regression"`
- `xlab`：`"Adjusted effect size (Beta, 95% CI)"`
- `null_value`：`0.0`
- `sig_color`：`"#B83227"`
- `ns_color`：`"#111111"`
- `fdr_cutoff`：`0.05`
- `point_size`：`3.0`
- `font_family`：`"sans"`
- `width_in`：`7.0`
- `height_in`：`3.8`
- `dpi`：`300`

## 使用记录

<!-- user:start -->
<!-- user:end -->
