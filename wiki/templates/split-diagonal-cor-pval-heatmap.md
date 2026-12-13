---
type: template
id: split-diagonal-cor-pval-heatmap
title: 相关系数与检验概率分格热图
status: draft
layouts: []
sources:
- methods/set-intersection-and-group-stats
panels: []
language: r
primary_method: set-intersection-and-group-stats
style_tier: default
craft_tier: gold
tags:
- experimental-statistics
chart_types:
- heatmap
keywords: []
favorite: false
---
# 相关系数与检验概率分格热图

<!-- facts:start -->
- 来源：[[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]
- 语言：r
- 标签：experimental-statistics
- 图型：[[chart-types/heatmap]]
- 输入接口：[[interfaces/correlation-pvalue-matrix|相关系数与检验概率长表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：核对上游数据契约；原课题分析到出图未联调。
    - 依据：可在同格查看配对相关系数与同一检验的上游概率。；前提：有完整配对表并明确相关方法、配对单位与 P 值校正范围。；适配：按接口导出 correlation-pvalue-matrix.csv。
    - 关系证据：interfaces/correlation-pvalue-matrix.md；templates/split-diagonal-cor-pval-heatmap/spec.json；运行证据：无
<!-- facts:end -->

## 适用

同时展示同一特征配对的关联方向和上游检验概率。每格沿对角线切开：左上三角编码 correlation 并打印两位小数，右下三角编码所选概率列并打印科学计数法。默认 p_transform: raw，直接按 [0, p_max]（默认 0.5）映射原始或调整后概率，超出上限用 squish 钳制；显式设置 p_transform: neglog10 时改用 min(−log10(P), p_cap)，P = 0 也按 p_cap 饱和。

## 不适用

缺配对、混合不同观测单位或检验族的表不适用。相关性、检验、校正及独立性全部由上游负责；本模板只可视化已计算结果，不在图内重新检验。

## 知识关联检查

主归属 [[methods/set-intersection-and-group-stats]]。输入采用 [[interfaces/correlation-pvalue-matrix]]。

## 数据要求

固定文件 correlation-pvalue-matrix.csv。每行是一对行与列特征；row、column 唯一配对并构成完整笛卡尔积。correlation 必须有限且位于 [−1,1]；p_value 为必需列且全部位于 [0,1]。若存在 p_adj，所有非空值也必须位于 [0,1]；当 p_col: p_adj 时该列不得有空值。row 与 column 按字符读取，"01" 与 "02" 不会被数值化合并；读取前拒绝重复列名。可选 row_order、column_order 必须是各轴内一对一的有限正整数。

当 row 与 column 是同一变量集时，模板按变量名对齐为对称方阵，并校验每个无序配对 (a,b) 与 (b,a) 的 correlation、p_value 及已提供 p_adj 在 1e-6 内容差一致；冲突直接拒绝。行、列名称不同的跨轴矩形表完整支持。默认相关色标标题为中性 Correlation；具体方法名只能通过 cor_label 显式提供。p_col: p_value 时概率标题为 P-value，p_col: p_adj 时为 Adjusted P；neglog10 模式自动切换为相应 −log10 标题。

样式从 spec.json 读取，可用 --style 提供覆盖参数。单格默认采用 `cell_aspect: 2.22` 的宽矩形比例并同步缩放格内上下三角相关系数与科学计数法标注；`p_max` 变化时 P 值色标 6 档刻度自动保留精确小数位不折叠。画布按矩阵规模、行列标签、双图例标题和格内文本宽度自适应，显式指定过小 width_in 或 height_in 时在打开图形设备前报错。通过 --data 与 --out 传入数据及输出目录。

## 公开示例与许可

Fisher, R. A. (1936), Iris, UCI Machine Learning Repository，[数据与许可](https://archive.ics.uci.edu/dataset/53/iris)，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。下载表 data.csv 的 SHA-256 为 daaeb5e3e889d07fbdd44544f5a39fe2372a07172e25899d577be0ad74df9e65。在 Iris versicolor 50 条记录内计算两项萼片指标与两项花瓣指标的双侧 Spearman 渐近检验，对四项 P 值按 BH 校正。换数据改用 Iris virginica 50 条记录并重新计算同一指标。计算于渲染前单独完成。

## 使用记录

<!-- user:start -->
<!-- user:end -->
