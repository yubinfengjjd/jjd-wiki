---
type: interface
slug: scrna-raw-integer-counts
title: 单细胞参考整数基因计数
columns:
  gene_id:
    type: str
    description: 与 Bulk 计数匹配的基因 ID
    required: true
  cell_id:
    type: str
    description: 对应已注释单细胞表的唯一细胞 ID
    required: true
  count:
    type: int
    description: 非负整数原始 UMI 或读取计数
    required: true
---
# 单细胞参考整数基因计数

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| gene_id | str | 必需 | 与 Bulk 计数匹配的基因 ID |
| cell_id | str | 必需 | 对应已注释单细胞表的唯一细胞 ID |
| count | int | 必需 | 非负整数原始 UMI 或读取计数 |

- 产出方法：无
- 读取方法：无
- 使用的模板：无
<!-- facts:end -->

## 含义

绑定 BayesPrism 的 sc_counts_mat。长表每个 (gene_id, cell_id) 唯一，转为基因×细胞矩阵；可用稀疏表示保留完整轴和零值定义。按 cell_id 将 [[interfaces/scrna-annotated-cells]] 的 cell_type（或预指定 subcluster）一一映射到矩阵列，按列序生成 cell_types。

<!-- user:start -->
<!-- user:end -->
