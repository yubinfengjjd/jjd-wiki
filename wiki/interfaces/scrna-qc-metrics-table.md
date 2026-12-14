---
type: interface
slug: scrna-qc-metrics-table
title: 单细胞多指标质量控制元数据表
columns:
  cell_id:
    type: str
    description: 细胞唯一去敏标识（如 cell0001；不得使用原始患者标识或未去敏条码）
    required: false
  group:
    type: str
    description: 细胞分组标签（样本、批次或注释细胞类型），映射至小提琴横轴
    required: true
  nFeature_RNA:
    type: float
    description: 单细胞检出基因数（非负有限数值）
    required: true
  nCount_RNA:
    type: float
    description: 单细胞总 UMI 计数（非负有限数值）
    required: true
  percent.mt:
    type: float
    description: 单细胞线粒体基因表达占比（0–100 百分数）
    required: true
---
# 单细胞多指标质量控制元数据表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 可选 | 细胞唯一去敏标识（如 cell0001；不得使用原始患者标识或未去敏条码） |
| group | str | 必需 | 细胞分组标签（样本、批次或注释细胞类型），映射至小提琴横轴 |
| nFeature_RNA | float | 必需 | 单细胞检出基因数（非负有限数值） |
| nCount_RNA | float | 必需 | 单细胞总 UMI 计数（非负有限数值） |
| percent.mt | float | 必需 | 单细胞线粒体基因表达占比（0–100 百分数） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/scrna-qc-multi-violin|单细胞多指标QC小提琴联图]]
<!-- facts:end -->

## 含义

一行代表一个单细胞的全转录组质量控制（QC）基础指标记录，用于绘制 `Seurat::VlnPlot` 风格多指标横排小提琴联图。表内允许附带额外数值 QC 列（如 `percent.rb`、`percent.hb`、`log10GenesPerUMI`），绘图模板可按 `style.metrics` 显式选取任意 1–6 个数值列独立绘制纵轴。`cell_id` 如提供须在表内唯一且经去敏处理；`nFeature_RNA`、`nCount_RNA` 与 `percent.mt` 均由上游全转录组对象直接计算导出，严禁以截断子基因矩阵伪造全转录组 QC 分布。文件名固定为 `scrna-qc-metrics-table.csv`。

<!-- user:start -->
<!-- user:end -->
