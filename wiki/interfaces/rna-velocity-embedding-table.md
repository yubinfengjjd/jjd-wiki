---
type: interface
slug: rna-velocity-embedding-table
title: 细胞潜空间坐标与RNA速率向量表
columns:
  cell_id:
    type: str
    description: 细胞唯一标识
    required: true
  dim1:
    type: float
    description: 2D 嵌入坐标第 1 轴（与速率向量 vx 共享同一潜空间/UMAP 基底）
    required: true
  dim2:
    type: float
    description: 2D 嵌入坐标第 2 轴（与速率向量 vy 共享同一潜空间/UMAP 基底）
    required: true
  vx:
    type: float
    description: 沿 dim1 轴投影的 RNA 速率分量（与 dim1 同一坐标系基底）
    required: true
  vy:
    type: float
    description: 沿 dim2 轴投影的 RNA 速率分量（与 dim2 同一坐标系基底）
    required: true
  pseudotime:
    type: float
    description: 标准化拟时序值（如 scTour / scVelo latent time）
    required: true
  cluster:
    type: str
    description: 细胞亚群或谱系标签，可选
    required: false
  speed_norm:
    type: float
    description: 速率向量模长（sqrt(vx^2 + vy^2)），可选
    required: false
---
# 细胞潜空间坐标与RNA速率向量表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 必需 | 细胞唯一标识 |
| dim1 | float | 必需 | 2D 嵌入坐标第 1 轴（与速率向量 vx 共享同一潜空间/UMAP 基底） |
| dim2 | float | 必需 | 2D 嵌入坐标第 2 轴（与速率向量 vy 共享同一潜空间/UMAP 基底） |
| vx | float | 必需 | 沿 dim1 轴投影的 RNA 速率分量（与 dim1 同一坐标系基底） |
| vy | float | 必需 | 沿 dim2 轴投影的 RNA 速率分量（与 dim2 同一坐标系基底） |
| pseudotime | float | 必需 | 标准化拟时序值（如 scTour / scVelo latent time） |
| cluster | str | 可选 | 细胞亚群或谱系标签，可选 |
| speed_norm | float | 可选 | 速率向量模长（sqrt(vx^2 + vy^2)），可选 |

- 产出方法：[[methods/rna-velocity|RNA 速度与细胞速率向量场分析]]
- 读取方法：无
- 使用的模板：[[templates/sctour-velocity-stream-scatter|RNA速率网格流场与潜空间拟时序散点图]]
<!-- facts:end -->

## 含义

一行对应一个单细胞在二维嵌入基底中的位置与 RNA 速率投影向量。**核心几何前提**：二维坐标 `(dim1, dim2)` 与速率向量 `(vx, vy)` 必须由同一嵌入空间/邻域转移矩阵投影得到（严禁把 UMAP 空间坐标与独立 PCA/VAE 坐标系的未投影速率分量直接混拼）。绘图模板在规则网格上对 `(vx, vy)` 进行局部平滑聚合以绘制流场箭线，不重新估计动力学方程。文件名固定为 `rna-velocity-embedding-table.csv`。

<!-- user:start -->
<!-- user:end -->
