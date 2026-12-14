---
type: interface
slug: metabolite-vip-de-table
title: 代谢组 VIP 与单变量差异汇总表
columns:
  metabolite:
    type: str
    description: 代谢物或小分子特征唯一名称
    required: true
  log2FC:
    type: float
    description: 比较组相对参照组的 log2 倍数变化（有限数值）
    required: true
  p_val:
    type: float
    description: 上游单变量差异检验原始 P 值（[0, 1]）
    required: true
  vip:
    type: float
    description: 上游 OPLS-DA / PLS-DA 预测变量重要性投影得分（非负有限数值）
    required: true
  padj:
    type: float
    description: 可选多重检验校正后 P 值（BH/FDR，[0, 1]）
    required: false
  direction:
    type: str
    description: 可选上游预判定方向状态（如 Up、Down、Not）
    required: false
  group_case:
    type: str
    description: 可选比较组名称（分子侧）
    required: false
  group_ctrl:
    type: str
    description: 可选参照组名称（分母侧）
    required: false
  chemical_class:
    type: str
    description: 可选代谢物化学大类注释
    required: false
---
# 代谢组 VIP 与单变量差异汇总表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| metabolite | str | 必需 | 代谢物或小分子特征唯一名称 |
| log2FC | float | 必需 | 比较组相对参照组的 log2 倍数变化（有限数值） |
| p_val | float | 必需 | 上游单变量差异检验原始 P 值（[0, 1]） |
| vip | float | 必需 | 上游 OPLS-DA / PLS-DA 预测变量重要性投影得分（非负有限数值） |
| padj | float | 可选 | 可选多重检验校正后 P 值（BH/FDR，[0, 1]） |
| direction | str | 可选 | 可选上游预判定方向状态（如 Up、Down、Not） |
| group_case | str | 可选 | 可选比较组名称（分子侧） |
| group_ctrl | str | 可选 | 可选参照组名称（分母侧） |
| chemical_class | str | 可选 | 可选代谢物化学大类注释 |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/metabolomics-vip-volcano|代谢组 VIP 与显著性双阈值火山图]]
<!-- facts:end -->

## 含义

一行代表一个代谢物在多元判别分析（OPLS-DA/PLS-DA `VIP`）联合单变量差异检验（`log2FC` 与 `p_val`/`padj`）中的汇总统计。与通用转录组 `deg-result-table` 的核心区别在于本表强制要求非负有限的 `vip` 列以支持代谢组标准的 `VIP > 1 & p < 0.05` 双阈值门控，所有模型拟合与差异检验均由上游完成。`metabolite` 必须唯一。文件名固定为 `metabolite-vip-de-table.csv`。

<!-- user:start -->
<!-- user:end -->
