---
type: interface
slug: pathway-da-score-table
title: 代谢通路与类别差异丰度得分汇总表
columns:
  pathway:
    type: str
    description: 代谢通路或代谢物化学大类唯一名称
    required: true
  total_count:
    type: int
    description: 该通路或类别中测得并注释的总特征个数（正整数）
    required: true
  diff_count:
    type: int
    description: 该通路或类别中显著差异特征个数（非负整数，且 <= total_count）
    required: true
  up_count:
    type: int
    description: 显著上调特征个数（非负整数）
    required: true
  down_count:
    type: int
    description: 显著下调特征个数（非负整数，且 up_count + down_count <= diff_count）
    required: true
  da_score:
    type: float
    description: 差异丰度得分 (up_count - down_count) / total_count，严格位于 [-1, 1]
    required: true
  p_value:
    type: float
    description: 通路或类别富集检验原始 P 值（[0, 1]）
    required: true
  p_adjust:
    type: float
    description: 可选多重检验校正后 P 值（[0, 1]）
    required: false
---
# 代谢通路与类别差异丰度得分汇总表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| pathway | str | 必需 | 代谢通路或代谢物化学大类唯一名称 |
| total_count | int | 必需 | 该通路或类别中测得并注释的总特征个数（正整数） |
| diff_count | int | 必需 | 该通路或类别中显著差异特征个数（非负整数，且 <= total_count） |
| up_count | int | 必需 | 显著上调特征个数（非负整数） |
| down_count | int | 必需 | 显著下调特征个数（非负整数，且 up_count + down_count <= diff_count） |
| da_score | float | 必需 | 差异丰度得分 (up_count - down_count) / total_count，严格位于 [-1, 1] |
| p_value | float | 必需 | 通路或类别富集检验原始 P 值（[0, 1]） |
| p_adjust | float | 可选 | 可选多重检验校正后 P 值（[0, 1]） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/pathway-da-score-lollipop|代谢类别差异丰度得分棒棒糖图]]
<!-- facts:end -->

## 含义

一行代表一条代谢通路或一个代谢物化学大类的 Differential Abundance (DA) Score 汇总结果，衡量该集合内上下调差异代谢物的净方向偏移：`da_score = (up_count - down_count) / total_count ∈ [-1, 1]`。须由上游明确分母定义（该类别内全部测得并注释代谢物数）并完成富集检验与多重校正，绘图层严格校验数学范围与计数一致性。`pathway` 必须唯一。文件名固定为 `pathway-da-score-table.csv`。

<!-- user:start -->
<!-- user:end -->
