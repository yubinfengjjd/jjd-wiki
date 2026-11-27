---
type: interface
slug: cnv-chromosome-matrix
title: 单细胞全染色体拷贝数变异（CNV）窗口矩阵长表
columns:
  cell_id:
    type: str
    description: 单细胞条形码或代表性元细胞/聚类分箱标识
    required: true
  group:
    type: str
    description: 细胞亚群、聚类或组织分组标签（用于热图行分裂）
    required: true
  is_reference:
    type: str
    description: 是否为非恶性参考细胞（TRUE 参照组如 T/B 细胞 | FALSE 待测上皮/肿瘤细胞）
    required: true
  window_id:
    type: str
    description: 按染色体顺序排列的基因组滑动窗口或基因位点标识
    required: true
  gene:
    type: str
    description: 窗口对应代表基因符号（可选）
    required: false
  chr:
    type: str
    description: 常染色体编号（chr1..chr22，用于热图列分裂）
    required: true
  pos:
    type: int
    description: 基因组起始坐标（bp，用于确定染色体内窗口严格物理顺序）
    required: true
  cnv_value:
    type: float
    description: 相对参考细胞的推断拷贝数偏离值（正值扩增、负值缺失、0 为基线）
    required: true
---
# 单细胞全染色体拷贝数变异（CNV）窗口矩阵长表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 必需 | 单细胞条形码或代表性元细胞/聚类分箱标识 |
| group | str | 必需 | 细胞亚群、聚类或组织分组标签（用于热图行分裂） |
| is_reference | str | 必需 | 是否为非恶性参考细胞（TRUE 参照组如 T/B 细胞 | FALSE 待测上皮/肿瘤细胞） |
| window_id | str | 必需 | 按染色体顺序排列的基因组滑动窗口或基因位点标识 |
| gene | str | 可选 | 窗口对应代表基因符号（可选） |
| chr | str | 必需 | 常染色体编号（chr1..chr22，用于热图列分裂） |
| pos | int | 必需 | 基因组起始坐标（bp，用于确定染色体内窗口严格物理顺序） |
| cnv_value | float | 必需 | 相对参考细胞的推断拷贝数偏离值（正值扩增、负值缺失、0 为基线） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/infercnv-chromosome-heatmap|单细胞全染色体拷贝数变异（inferCNV）分裂热图]]
<!-- facts:end -->

## 含义

用于承载 `inferCNV` / `infercnvpy` 等单细胞拷贝数推断输出的常染色体窗口矩阵，显式记录 `is_reference` 非恶性参照组、`chr` 与 `pos` 物理顺序及 `window_id`，供下游全染色体分裂热图（如 `infercnv-chromosome-heatmap`）精确渲染参考行块、染色体分割线与对称色标。色标截断（如 `q98.5`）与原始全范围须在伴随说明文档中完整披露。

<!-- user:start -->
<!-- user:end -->
