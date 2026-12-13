---
type: template
id: multiset-ellipse-venn
title: 多集合交集维恩图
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
- venn
keywords: []
favorite: false
---
# 多集合交集维恩图

<!-- facts:start -->
- 来源：[[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]
- 语言：r
- 标签：experimental-statistics
- 图型：[[chart-types/venn]]
- 输入接口：[[interfaces/render-cell-membership|细胞级集合成员表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - [[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：核对上游数据契约；原课题分析到出图未联调。
    - 依据：可显示少量集合的精确互斥交集计数。；前提：实体全集明确并导出完整二值成员关系。；适配：按接口导出 render-cell-membership.csv。
    - 关系证据：interfaces/render-cell-membership.md；templates/multiset-ellipse-venn/spec.json；运行证据：无
<!-- facts:end -->

## 适用

用一个面板显示两个至四个非空集合的精确互斥交集计数：两集合为双圆、三集合为三圆、四集合为经典四椭圆。四集合默认按原图叠放顺序与透明度渲染（右侧外椭圆桃色先铺底，左侧外椭圆珊瑚红居中，两个内椭圆同为青蓝并区分透明度），粗黑轮廓置于填充层之上，区域中心直接打印计数，不使用 Count 连续色条或图例；两/三集合默认按集合分配独立半透明色。

## 不适用

五个及以上集合宜使用 UpSet。几何面积与交集数量无固定比例，图中数字才是集合统计；模板不执行集合富集、交集显著性或任何组间假设检验。

## 知识关联检查

主归属 [[methods/set-intersection-and-group-stats]]。输入采用 [[interfaces/render-cell-membership]]。

## 数据要求

固定文件 render-cell-membership.csv。每行是一条实体与集合配对，必需列 cell、set、member。必须提供完整笛卡尔积，每个实体在每集合只有一行，member 仅为 0 或 1；每个集合至少含一个成员。读取前拒绝重复列名，cell 与 set 均按字符保留。集合顺序取输入首次出现顺序。

样式从 spec.json 读取，可用 --style 提供覆盖参数。集合标签按 label_wrap_width 自动换行并放在各椭圆或圆外侧；默认画布会按实际标签宽度自适应扩大，显式指定过小 width_in 或 height_in 时在打开图形设备前报错。通过 --data 与 --out 传入数据及输出目录。

## 公开示例与许可

Fisher, R. A. (1936), Iris, UCI Machine Learning Repository，[数据与许可](https://archive.ics.uci.edu/dataset/53/iris)，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。下载表 data.csv 的 SHA-256 为 daaeb5e3e889d07fbdd44544f5a39fe2372a07172e25899d577be0ad74df9e65。从 150 株花测量表按固定厘米阈值生成四组成员关系，按来源行号编号。几何示例的阈值仅用于定义集合。

## 使用记录

<!-- user:start -->
<!-- user:end -->
