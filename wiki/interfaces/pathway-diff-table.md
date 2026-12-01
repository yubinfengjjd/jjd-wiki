---
type: interface
slug: pathway-diff-table
title: 多亚群通路活性差异统计表
columns:
  cluster:
    type: str
    description: 比较的目标细胞亚群或分组名称
    required: true
  pathway:
    type: str
    description: 代谢或信号通路名称（如 KEGG 代谢通路）
    required: true
  contrast:
    type: str
    description: 显式统计对照关系（如 one_vs_rest 或 Tumor_vs_Normal）
    required: true
  score_diff:
    type: float
    description: 上游线性模型（如 limma）估计的通路打分差值（非通用基因表达 logFC）
    required: true
  p_value:
    type: float
    description: 通路活性差异原始双侧检验 P 值（用于计算 -ln(P.Value) 或排序）
    required: true
  p_adjust:
    type: float
    description: 多重检验校正后 P 值（BH/FDR，用于显著通路与气泡筛选）
    required: true
  effect_unit:
    type: str
    description: 效应量物理单位声明（如 AUCell_score_diff、VISION_score_diff 或 ssGSEA_score_diff），可选
    required: false
---
# 多亚群通路活性差异统计表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cluster | str | 必需 | 比较的目标细胞亚群或分组名称 |
| pathway | str | 必需 | 代谢或信号通路名称（如 KEGG 代谢通路） |
| contrast | str | 必需 | 显式统计对照关系（如 one_vs_rest 或 Tumor_vs_Normal） |
| score_diff | float | 必需 | 上游线性模型（如 limma）估计的通路打分差值（非通用基因表达 logFC） |
| p_value | float | 必需 | 通路活性差异原始双侧检验 P 值（用于计算 -ln(P.Value) 或排序） |
| p_adjust | float | 必需 | 多重检验校正后 P 值（BH/FDR，用于显著通路与气泡筛选） |
| effect_unit | str | 可选 | 效应量物理单位声明（如 AUCell_score_diff、VISION_score_diff 或 ssGSEA_score_diff），可选 |

- 产出方法：[[methods/differential-expression|差异表达分析]]
- 读取方法：无
- 使用的模板：[[templates/scmetabolism-multidot-ribbon-lollipop|多亚群代谢通路活性横向灰带多点棒棒糖图]]
<!-- facts:end -->

## 含义

一行代表某细胞亚群 `cluster` 在指定对照 `contrast`（如 `one_vs_rest`）下对某条通路 `pathway` 的差异活性检验结果。`score_diff` 为 `limma` 对 AUCell/ssGSEA/VISION 通路得分矩阵拟合的组间均差（单位由 `effect_unit` 声明），**严禁混称为普通单基因差异表达的 `logFC`**。在代谢棒棒糖图等场景中，`p_adjust` 用于筛选显著通路与亚群气泡，横轴可按统计规范绘制自然对数 `−ln(P.Value)`（并显式标注对数底）。与 `pathway-score-table` 的区别：前者是逐细胞/逐样本原始得分，本表是聚合后的亚群级差异统计结果。文件名固定为 `pathway-diff-table.csv`。

<!-- user:start -->
<!-- user:end -->
