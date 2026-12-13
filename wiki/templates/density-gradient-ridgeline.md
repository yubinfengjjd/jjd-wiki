---
type: template
id: density-gradient-ridgeline
title: 多组连续梯度山脊图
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
- ridge
keywords: []
favorite: false
---
# 多组连续梯度山脊图

<!-- facts:start -->
- 来源：[[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]
- 语言：r
- 标签：experimental-statistics
- 图型：[[chart-types/ridge]]
- 输入接口：[[interfaces/render-grouped-values|分组细胞级数值表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：核对上游数据契约；原课题分析到出图未联调。
    - 依据：可对照分组连续值的核密度形态和中位数。；前提：每组至少三个观测且非恒定，所有组使用同一单位与指标。；适配：按接口导出 render-grouped-values.csv。
    - 关系证据：interfaces/render-grouped-values.md；templates/density-gradient-ridgeline/spec.json；运行证据：无
<!-- facts:end -->

## 适用

比较两个及以上类别同一连续指标的描述性分布。填色严格映射各位置的核概率密度 density，峰顶偏红、两翼向黄绿蓝过渡；默认不画中位竖线，只有显式设置 show_median: true 时才显示。组顺序默认保持上游输入首次出现顺序。

## 不适用

组内少于 3 个观测、常量组、混合量纲或需要组间检验的任务不适用。曲线为共同带宽的核密度估计，峰高用于阅读分布形态；模板不执行任何检验或效应量计算。

## 知识关联检查

主归属 [[methods/set-intersection-and-group-stats]]。输入采用 [[interfaces/render-grouped-values]]。

## 数据要求

固定文件 render-grouped-values.csv。每行一个观测，value 必须是非空有限数值。显式用 group_col 指定分组列 group 或 celltype；这些分组列始终按字符读取，因此 "01" 与 "1" 不会被合并。读取前拒绝重复列名。order_by 默认 input；median 或 alpha 仅在显式传入时使用。

样式从 spec.json 读取，可用 --style 提供覆盖参数。默认调色为反转 Spectral 32 阶渐变，右侧色条标题为 density。画布按组数、最长组名与色条宽度自适应；面对 12 组以上长标签或极窄数值范围时自动增加画布并控制 X 轴刻度数量与精度，显式指定过小画布时在打开图形设备前报错。通过 --data 与 --out 传入数据及输出目录。

## 公开示例与许可

Fisher, R. A. (1936), Iris, UCI Machine Learning Repository，[数据与许可](https://archive.ics.uci.edu/dataset/53/iris)，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。下载表 data.csv 的 SHA-256 为 daaeb5e3e889d07fbdd44544f5a39fe2372a07172e25899d577be0ad74df9e65。示例按物种展示公开表的萼片长度（厘米）；换数据回放采用另外两种物种的花瓣宽度（厘米）。

## 使用记录

<!-- user:start -->
<!-- user:end -->
