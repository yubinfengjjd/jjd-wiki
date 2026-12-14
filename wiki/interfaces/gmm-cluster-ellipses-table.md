---
type: interface
slug: gmm-cluster-ellipses-table
title: GMM拟合簇均值与协方差椭圆参数表
columns:
  classification:
    type: str
    description: 上游 mclust 分配的聚类簇标签（表内唯一）
    required: true
  mean_x:
    type: float
    description: 逆变换回原始横轴（model_index）坐标空间的拟合簇均值
    required: true
  mean_y:
    type: float
    description: 逆变换回原始纵轴（auc）坐标空间的拟合簇均值
    required: true
  cov_xx:
    type: float
    description: 原始坐标空间拟合协方差矩阵的 (x, x) 分量（非负有限实数）
    required: true
  cov_xy:
    type: float
    description: 原始坐标空间拟合协方差矩阵的 (x, y) 协方差分量
    required: true
  cov_yy:
    type: float
    description: 原始坐标空间拟合协方差矩阵的 (y, y) 分量（非负有限实数）
    required: true
  model_name:
    type: str
    description: 可选上游 mclust 协方差结构代号（如 EEE、VVV）
    required: false
---
# GMM拟合簇均值与协方差椭圆参数表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| classification | str | 必需 | 上游 mclust 分配的聚类簇标签（表内唯一） |
| mean_x | float | 必需 | 逆变换回原始横轴（model_index）坐标空间的拟合簇均值 |
| mean_y | float | 必需 | 逆变换回原始纵轴（auc）坐标空间的拟合簇均值 |
| cov_xx | float | 必需 | 原始坐标空间拟合协方差矩阵的 (x, x) 分量（非负有限实数） |
| cov_xy | float | 必需 | 原始坐标空间拟合协方差矩阵的 (x, y) 协方差分量 |
| cov_yy | float | 必需 | 原始坐标空间拟合协方差矩阵的 (y, y) 分量（非负有限实数） |
| model_name | str | 可选 | 可选上游 mclust 协方差结构代号（如 EEE、VVV） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/gmm-model-auc-cluster-scatter|GMM模型组合AUC聚类椭圆散点图]]
<!-- facts:end -->

## 含义

每行代表上游冻结 `mclust::Mclust` 模型拟合完成后，经标准化逆变换回原始 `(model_index, auc)` 坐标空间的一个高斯分量的均值与 `2×2` 协方差矩阵参数，用于在不入库 `.rds` 模型且严禁绘图层重新拟合 `Mclust()` 的前提下，1:1 精确复原 `mclust::plot.Mclust(what = "classification")` 的 1-SD 拟合协方差椭圆、正交虚线主轴与质心星标。文件名固定为 `gmm-cluster-ellipses-table.csv`。

<!-- user:start -->
<!-- user:end -->
