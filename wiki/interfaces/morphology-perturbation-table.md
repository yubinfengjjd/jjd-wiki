---
type: interface
slug: morphology-perturbation-table
title: 细胞形态学虚拟扰动表
columns:
  sample_id:
    type: str
    description: 单细胞荧光图像裁剪或微孔板样本唯一标识
    required: true
  perturbation:
    type: str
    description: 化学小分子或遗传扰动标签（如化合物名称+浓度或基因敲除）
    required: true
  control_group:
    type: str
    description: 对应同批次对照基线标签（如 DMSO 或 WT）
    required: true
  feature_name:
    type: str
    description: Cell Painting 或深度学习提取的形态学特征名称（如细胞面积、核质比、肌动蛋白纹理）
    required: true
  baseline_value:
    type: float
    description: 对照态细胞形态特征实测基线值
    required: true
  pred_value:
    type: float
    description: 虚拟扰动生成图像或形态学潜空间模型预测的特征值
    required: true
  obs_value:
    type: float
    description: 真实扰动实验观测的形态特征值（验证评估用；纯外推可为空）
    required: false
  fid_or_distance:
    type: float
    description: 生成图像分布保真度指标（如 FID、KID 或 Wasserstein 距离）
    required: false
  cosine_similarity:
    type: float
    description: 预测与真实形态学偏移向量的余弦相似度
    required: false
  method_id:
    type: str
    description: 产出该表的虚拟细胞方法或实现分支标识
    required: false
---
# 细胞形态学虚拟扰动表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sample_id | str | 必需 | 单细胞荧光图像裁剪或微孔板样本唯一标识 |
| perturbation | str | 必需 | 化学小分子或遗传扰动标签（如化合物名称+浓度或基因敲除） |
| control_group | str | 必需 | 对应同批次对照基线标签（如 DMSO 或 WT） |
| feature_name | str | 必需 | Cell Painting 或深度学习提取的形态学特征名称（如细胞面积、核质比、肌动蛋白纹理） |
| baseline_value | float | 必需 | 对照态细胞形态特征实测基线值 |
| pred_value | float | 必需 | 虚拟扰动生成图像或形态学潜空间模型预测的特征值 |
| obs_value | float | 可选 | 真实扰动实验观测的形态特征值（验证评估用；纯外推可为空） |
| fid_or_distance | float | 可选 | 生成图像分布保真度指标（如 FID、KID 或 Wasserstein 距离） |
| cosine_similarity | float | 可选 | 预测与真实形态学偏移向量的余弦相似度 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

- 产出方法：无
- 读取方法：无
- 使用的模板：无
<!-- facts:end -->

## 含义

一行代表特定荧光显微样本（`sample_id`）在化学或遗传虚拟扰动（`perturbation`）相对于同板对照（`control_group`）下，某一量化形态特征（`feature_name`）的基线、预测与可选观测值，并可附带分布级图像生成保真度（`fid_or_distance`）与表型方向一致性（`cosine_similarity`）。`IMPA` 的图像输出须经统一特征提取并匹配同板对照，才能整理为本表。公开附件的表头尚不足以确认逐项配对。`GENESIS` 原形态候选来源未确认，Conci 等的同名研究预测单细胞转录响应分布，暂不绑定本接口（见 [[concepts/virtual-cell-frontier-radar|选型目录]] 第 22 项）。使用时必须声明板间批次标准化方式（如按板内 DMSO 均值/标准差做 MAD-robust Z-score），严禁将跨实验批次的原始像素强度直接拼接比较。

<!-- user:start -->
<!-- user:end -->
