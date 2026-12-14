---
type: interface
slug: wgcna-softpower-table
title: WGCNA软阈值功率扫描诊断表
columns:
  power:
    type: int
    description: 候选软阈值幂次（正整数且表内唯一）
    required: true
  SFT.R.sq:
    type: float
    description: 无标度拓扑拟合决定系数 R^2（[0, 1]）
    required: true
  mean.k:
    type: float
    description: 对应软阈值下的基因网络平均连通度（非负有限数值）
    required: true
  slope:
    type: float
    description: 对数度分布回归斜率；存在且启用 signed_r2 时用于计算 -sign(slope) * SFT.R.sq
    required: false
  selected_soft_power:
    type: str
    description: 是否为上游选定的软阈值功率（最多一行或明确标注选定幂次）
    required: false
---
# WGCNA软阈值功率扫描诊断表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| power | int | 必需 | 候选软阈值幂次（正整数且表内唯一） |
| SFT.R.sq | float | 必需 | 无标度拓扑拟合决定系数 R^2（[0, 1]） |
| mean.k | float | 必需 | 对应软阈值下的基因网络平均连通度（非负有限数值） |
| slope | float | 可选 | 对数度分布回归斜率；存在且启用 signed_r2 时用于计算 -sign(slope) * SFT.R.sq |
| selected_soft_power | str | 可选 | 是否为上游选定的软阈值功率（最多一行或明确标注选定幂次） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/wgcna-soft-threshold-diagnostic|WGCNA软阈值双联诊断图]]
<!-- facts:end -->

## 含义

一行代表 WGCNA 或 hdWGCNA `TestSoftPowers` / `pickSoftThreshold` 扫描的一个候选软阈值幂次 `power` 及其无标度拓扑拟合优度与平均连通度。若提供 `slope`，模板默认按原 WGCNA/hdWGCNA 诊断约定计算有符号无标度拟合优度 `-sign(slope) * SFT.R.sq`；缺失 `slope` 时诚实绘制未加符号的 `SFT.R.sq` 并同步更新纵轴名称。文件名固定为 `wgcna-softpower-table.csv`。

<!-- user:start -->
<!-- user:end -->
