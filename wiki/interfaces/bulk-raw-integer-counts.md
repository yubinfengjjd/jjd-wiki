---
type: interface
slug: bulk-raw-integer-counts
title: Bulk 原始整数基因计数
columns:
  gene_id:
    type: str
    description: 与单细胞参考使用同一命名体系的基因 ID
    required: true
  sample_id:
    type: str
    description: 同队列唯一 Bulk 样本 ID
    required: true
  count:
    type: int
    description: 非负整数原始或已重建计数
    required: true
---
# Bulk 原始整数基因计数

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| gene_id | str | 必需 | 与单细胞参考使用同一命名体系的基因 ID |
| sample_id | str | 必需 | 同队列唯一 Bulk 样本 ID |
| count | int | 必需 | 非负整数原始或已重建计数 |

- 产出方法：无
- 读取方法：无
- 使用的模板：无
<!-- facts:end -->

## 含义

绑定 BayesPrism 的 bulk_log2_mat，并显式设置 input_scale=raw_counts。长表每个 (gene_id, sample_id) 唯一，转为基因×样本矩阵，行名为 gene_id，列名为 sample_id。稀疏表示仅省略有明确定义的零值，样本和基因轴须完整。保留计数来源与重建规则。

<!-- user:start -->
<!-- user:end -->
