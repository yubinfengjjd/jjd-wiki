---
type: interface
slug: pseudotime-trajectory-table
title: 拟时序细胞坐标与分支动态基因表
columns:
  cell_id:
    type: str
    description: 细胞标识或代表节点 ID
    required: true
  pseudotime:
    type: float
    description: 标准化拟时序值（起点为 0）
    required: true
  branch_state:
    type: str
    description: 细胞所处轨迹状态或分支编号
    required: true
  gene:
    type: str
    description: 沿拟时序动态变化的基因名（细胞元数据模式下可留空）
    required: false
  cluster:
    type: str
    description: 动态表达模式聚类编号
    required: false
  qval:
    type: float
    description: 拟时序动态表达或 BEAM 分支检验 q 值
    required: false
  peak_time:
    type: float
    description: 基因表达峰值对应的拟时序位置
    required: false
  fit:
    type: float
    description: 预测曲线表模式（如 mgcv::gam）沿拟时序的拟合表达值，非逐细胞原始表达
    required: false
  se:
    type: float
    description: 预测曲线表模式沿拟时序拟合值的标准误（用于绘制 95% CI 丝带）
    required: false
  n_cells:
    type: int
    description: 预测曲线表模式中参与拟合该基因/分支的细胞总数
    required: false
  dim1:
    type: float
    description: 2D 嵌入坐标第 1 轴（如 DC_1 / UMAP_1），用于轨迹散点或拟时序映射
    required: false
  dim2:
    type: float
    description: 2D 嵌入坐标第 2 轴（如 DC_2 / UMAP_2），用于轨迹散点或拟时序映射
    required: false
---
# 拟时序细胞坐标与分支动态基因表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 必需 | 细胞标识或代表节点 ID |
| pseudotime | float | 必需 | 标准化拟时序值（起点为 0） |
| branch_state | str | 必需 | 细胞所处轨迹状态或分支编号 |
| gene | str | 可选 | 沿拟时序动态变化的基因名（细胞元数据模式下可留空） |
| cluster | str | 可选 | 动态表达模式聚类编号 |
| qval | float | 可选 | 拟时序动态表达或 BEAM 分支检验 q 值 |
| peak_time | float | 可选 | 基因表达峰值对应的拟时序位置 |
| fit | float | 可选 | 预测曲线表模式（如 mgcv::gam）沿拟时序的拟合表达值，非逐细胞原始表达 |
| se | float | 可选 | 预测曲线表模式沿拟时序拟合值的标准误（用于绘制 95% CI 丝带） |
| n_cells | int | 可选 | 预测曲线表模式中参与拟合该基因/分支的细胞总数 |
| dim1 | float | 可选 | 2D 嵌入坐标第 1 轴（如 DC_1 / UMAP_1），用于轨迹散点或拟时序映射 |
| dim2 | float | 可选 | 2D 嵌入坐标第 2 轴（如 DC_2 / UMAP_2），用于轨迹散点或拟时序映射 |

- 产出方法：[[methods/dynamic-feature-analysis|拟时序动态特征分析]] · [[methods/rna-velocity|RNA 速度与细胞速率向量场分析]] · [[methods/trajectory-inference|拟时序与轨迹推断]]
- 读取方法：[[methods/dynamic-feature-analysis|拟时序动态特征分析]]
- 使用的模板：[[templates/diffusionmap-loess-bifurcation-trajectory|DiffusionMap 单双联拟时序与分岔平滑轨迹图]] · [[templates/gam-pseudotime-gene-curves|GAM 拟时序多基因平滑预测曲线分面图]] · [[templates/monocle2-ddrtree-pseudotime-ridges|DDRTree 拟时序分支轨迹与亚群密度山脊组合图]] · [[templates/monocle3-umap-pseudotime|Monocle3 UMAP 连续 PiYG 拟时序映射图]]
<!-- facts:end -->

## 含义

用于衔接单细胞轨迹推断（Monocle2/3、Slingshot、DiffusionMap）与动态特征热图/曲线绘图。支持三种模式：① **细胞坐标模式**：一行对应一个细胞的 `cell_id`、`pseudotime`、`branch_state`（及可选二维嵌入坐标 `dim1, dim2` 与亚群 `cluster`）；② **动态基因摘要模式**：记录显著随拟时序变化的 `gene`、动态模式 `cluster`、`qval` 及 `peak_time`；③ **预测曲线表模式**（如 `mgcv::gam` 拟合输出）：一行对应一个基因在某分支沿拟时序网格点的预测值（`gene, pseudotime, fit, se, n_cells, branch_state`，`cell_id` 填网格节点标识，**严禁伪作逐细胞原始表达**）。使用前提是起点（root state / root cell）必须结合先验生物学知识或 RNA 速率（RNA velocity）显式指定，拟时序值只代表转录状态相对排序，不等同于真实物理时间。常见错误是在跨供体批次未去除时直接拟合轨迹，导致“伪分支”实际反映供体差异。下游可接动态分裂热图、平滑曲线图及驱动基因筛选。

<!-- user:start -->
<!-- user:end -->
