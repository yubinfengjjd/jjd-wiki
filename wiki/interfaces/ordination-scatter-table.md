---
type: interface
slug: ordination-scatter-table
title: 样本降维排序坐标与全局检验表
columns:
  entity_id:
    type: str
    description: 样本或细胞唯一标识
    required: true
  dim1:
    type: float
    description: 第一排序轴坐标（如 PCoA1 / PC1 / NMDS1，须由上游预先计算）
    required: true
  dim2:
    type: float
    description: 第二排序轴坐标（如 PCoA2 / PC2 / NMDS2，须由上游预先计算）
    required: true
  group:
    type: str
    description: 样本或细胞所属分子亚型、临床表型或分组标签
    required: true
  var_exp_1:
    type: float
    description: 第一排序轴方差解释比例（百分比 0–100；无方差解释率的排序方法可留空）
    required: false
  var_exp_2:
    type: float
    description: 第二排序轴方差解释比例（百分比 0–100；无方差解释率的排序方法可留空）
    required: false
  ordination_method:
    type: str
    description: 排序方法与距离度量说明（如 PCoA (Bray-Curtis) / PCA）
    required: false
  stat_label:
    type: str
    description: 上游已计算的全局多变量检验摘要文本（须由上游审定分组、观测单位与统计设计，模板仅展示）
    required: false
  stat_r2:
    type: float
    description: 上游已计算的全局置换检验效应量（如 PERMANOVA R2）
    required: false
  stat_p:
    type: float
    description: 上游已计算的全局置换检验 P 值
    required: false
---
# 样本降维排序坐标与全局检验表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| entity_id | str | 必需 | 样本或细胞唯一标识 |
| dim1 | float | 必需 | 第一排序轴坐标（如 PCoA1 / PC1 / NMDS1，须由上游预先计算） |
| dim2 | float | 必需 | 第二排序轴坐标（如 PCoA2 / PC2 / NMDS2，须由上游预先计算） |
| group | str | 必需 | 样本或细胞所属分子亚型、临床表型或分组标签 |
| var_exp_1 | float | 可选 | 第一排序轴方差解释比例（百分比 0–100；无方差解释率的排序方法可留空） |
| var_exp_2 | float | 可选 | 第二排序轴方差解释比例（百分比 0–100；无方差解释率的排序方法可留空） |
| ordination_method | str | 可选 | 排序方法与距离度量说明（如 PCoA (Bray-Curtis) / PCA） |
| stat_label | str | 可选 | 上游已计算的全局多变量检验摘要文本（须由上游审定分组、观测单位与统计设计，模板仅展示） |
| stat_r2 | float | 可选 | 上游已计算的全局置换检验效应量（如 PERMANOVA R2） |
| stat_p | float | 可选 | 上游已计算的全局置换检验 P 值 |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/oplsda-score-ellipse-plot|OPLS-DA 判别得分与置信椭圆图]] · [[templates/pcoa-ellipse-marginal-box|降维排序分布椭圆与边际箱线图]]
- 经模板关联的方法（经读取该接口的模板；不是 direct，按方法页准备数据）：[[methods/molecular-subtyping-clustering|表达谱无监督聚类、分子分型与降维排序]]（adaptable）
<!-- facts:end -->

## 含义

行单位是「一个样本或细胞 × 其在二维降维排序空间中的预计算坐标」：专门用于 PCA、PCoA（主坐标分析）与 NMDS 等基于线性方差分解或距离矩阵的排序可视化，与基于局部近邻流形嵌入的 `render-embedding`（UMAP / t-SNE）严格区分。`dim1` 与 `dim2` 须由上游排序方法预先计算；`var_exp_1` / `var_exp_2` 为两轴方差解释率百分比（如 PCoA/PCA；NMDS 可留空）。全局多变量置换检验结果（如 `vegan::adonis2` PERMANOVA 或 ANOSIM 的 `stat_r2`、`stat_p`、`stat_label`）必须由上游在原始距离矩阵上计算并写入表内，绘图模板仅读取展示、严禁在渲染阶段重跑距离矩阵计算或置换检验。对由同一特征矩阵得到的聚类分组，示例仅展示坐标与分布，省略检验摘要。文件名固定为 `ordination-scatter-table.csv`。

<!-- user:start -->
<!-- user:end -->
