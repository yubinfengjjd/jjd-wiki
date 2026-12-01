---
type: interface
slug: bulk-cell-abundance-table
title: Bulk 逐样本细胞亚群丰度
columns:
  sample_id:
    type: str
    description: Bulk 样本唯一标识，与同队列随访 sample_id 对应
    required: true
  cell_type:
    type: str
    description: 参考细胞亚群标签
    required: true
  theta:
    type: float
    description: 反卷积所得 0–1 连续亚群丰度
    required: true
---
# Bulk 逐样本细胞亚群丰度

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sample_id | str | 必需 | Bulk 样本唯一标识，与同队列随访 sample_id 对应 |
| cell_type | str | 必需 | 参考细胞亚群标签 |
| theta | float | 必需 | 反卷积所得 0–1 连续亚群丰度 |

- 产出方法：无
- 读取方法：无
- 使用的模板：无
<!-- facts:end -->

## 含义

将 BayesPrism 结果的 sample 映射为 sample_id，亚群宽列转成 cell_type 和 theta。长表以 (sample_id, cell_type) 为唯一键，完整亚群在每个样本内的 theta 和为 1。Cox 先筛选一个预指定亚群，或将多个亚群转为不同列，保证进入连接的丰度表每个 sample_id 恰有一行。与 [[interfaces/survival-time-event-group]] 按唯一 sample_id 一一连接；group 专用于临床分组。

<!-- user:start -->
<!-- user:end -->
