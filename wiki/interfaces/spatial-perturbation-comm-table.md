---
type: interface
slug: spatial-perturbation-comm-table
title: 空间微环境扰动与细胞通讯重塑表
columns:
  spot_or_cell_id:
    type: str
    description: 空间转录组 Spot 或亚细胞分割细胞唯一标识
    required: true
  perturbation:
    type: str
    description: 空间微环境或基因扰动标签（如配体敲除、邻域细胞耗竭）
    required: true
  source_cell_type:
    type: str
    description: 施扰或发送旁分泌信号的细胞类型
    required: true
  target_cell_type:
    type: str
    description: 受微环境重塑影响的响应细胞类型
    required: true
  spatial_x:
    type: float
    description: 组织切片空间横坐标 X
    required: true
  spatial_y:
    type: float
    description: 组织切片空间纵坐标 Y
    required: true
  feature_or_lr:
    type: str
    description: 受空间扰动重塑的响应基因、信号通路或配受体对（如 CXCL12_CXCR4）
    required: true
  baseline_score:
    type: float
    description: 扰动前野生型空间表达或局部通讯强度基线值
    required: true
  perturbed_score:
    type: float
    description: 虚拟空间扰动后预测表达或局部通讯强度值
    required: true
  delta_score:
    type: float
    description: 空间扰动净重塑量（perturbed_score - baseline_score）
    required: true
  p_adj:
    type: float
    description: 空间邻域置换检验或多重校正显著性 FDR
    required: false
  method_id:
    type: str
    description: 产出该表的虚拟细胞方法或实现分支标识
    required: false
---
# 空间微环境扰动与细胞通讯重塑表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| spot_or_cell_id | str | 必需 | 空间转录组 Spot 或亚细胞分割细胞唯一标识 |
| perturbation | str | 必需 | 空间微环境或基因扰动标签（如配体敲除、邻域细胞耗竭） |
| source_cell_type | str | 必需 | 施扰或发送旁分泌信号的细胞类型 |
| target_cell_type | str | 必需 | 受微环境重塑影响的响应细胞类型 |
| spatial_x | float | 必需 | 组织切片空间横坐标 X |
| spatial_y | float | 必需 | 组织切片空间纵坐标 Y |
| feature_or_lr | str | 必需 | 受空间扰动重塑的响应基因、信号通路或配受体对（如 CXCL12_CXCR4） |
| baseline_score | float | 必需 | 扰动前野生型空间表达或局部通讯强度基线值 |
| perturbed_score | float | 必需 | 虚拟空间扰动后预测表达或局部通讯强度值 |
| delta_score | float | 必需 | 空间扰动净重塑量（perturbed_score - baseline_score） |
| p_adj | float | 可选 | 空间邻域置换检验或多重校正显著性 FDR |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

- 产出方法：[[methods/celcomen-spatial-counterfactual|空间微环境因果图神经网络反事实扰动（Celcomen）]]
- 读取方法：无
- 使用的模板：[[templates/spatial-perturbation-comm-dualslice|空间反事实扰动双切片热点与细胞间通讯重塑三联图]]
<!-- facts:end -->

## 含义

一行代表组织切片上某一空间位置（`spot_or_cell_id`，坐标 `spatial_x`, `spatial_y`）在特定空间遗传或微环境扰动（`perturbation`）下，由 `source_cell_type` 指向 `target_cell_type` 的基因表达或配受体通讯项（`feature_or_lr`）的基线与扰动后预测变化（`delta_score`）。该接口承接 `Celcomen`（因果空间图神经网络反事实扰动）、`Nicheformer` 与 `PULSAR` 等空间虚拟细胞模型。与 `cellchat-lr-table`（静态野生型全局配受体汇总）不同，本接口保留显式二维组织坐标与反事实前后差值，便于在切片上直接绘制空间扰动效应热点与微环境重塑图；绘图前需遵循组织朝向校验律核对坐标轴方向。

<!-- user:start -->
<!-- user:end -->
