---
type: interface
slug: slice-group-stats
title: 切片与分面预计算统计注记表
columns:
  slice_id:
    type: str
    description: 切片或分面唯一标识（与空间表 slice_id 或分组表 celltype 一一对应）
    required: true
  feature:
    type: str
    description: 所检验的基因、通路或指标名称
    required: true
  group_a:
    type: str
    description: 比较组 A 名称
    required: true
  group_b:
    type: str
    description: 比较组 B 名称（单组全局检验可填 All）
    required: true
  p_value:
    type: float
    description: 上游预计算原始或校正检验 P 值（绘图模板严禁重算）
    required: true
  stat_label:
    type: str
    description: 可选预格式化展示文本（如 "P < 2.2e-16" 或 "Global KW P = 1.2e-05"）
    required: false
  n_a:
    type: int
    description: 可选比较组 A 样本/Spot 数
    required: false
  n_b:
    type: int
    description: 可选比较组 B 样本/Spot 数
    required: false
---
# 切片与分面预计算统计注记表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| slice_id | str | 必需 | 切片或分面唯一标识（与空间表 slice_id 或分组表 celltype 一一对应） |
| feature | str | 必需 | 所检验的基因、通路或指标名称 |
| group_a | str | 必需 | 比较组 A 名称 |
| group_b | str | 必需 | 比较组 B 名称（单组全局检验可填 All） |
| p_value | float | 必需 | 上游预计算原始或校正检验 P 值（绘图模板严禁重算） |
| stat_label | str | 可选 | 可选预格式化展示文本（如 "P < 2.2e-16" 或 "Global KW P = 1.2e-05"） |
| n_a | int | 可选 | 可选比较组 A 样本/Spot 数 |
| n_b | int | 可选 | 可选比较组 B 样本/Spot 数 |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/notched-box-violin-jitter|凹口箱线小提琴与黑框抖动散点对比图]] · [[templates/split-half-violin-raincloud-box|半小提琴嵌白箱线雨云对比图]] · [[templates/visium-compact-card-paired-box|Visium空间卡片配对窄竖箱线图]]
- 经模板关联的方法（经读取该接口的模板；不是 direct，按方法页准备数据）：[[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]]（adaptable） · [[methods/gene-set-scoring|基因集与通路签名打分]]（adaptable） · [[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]（adaptable）
<!-- facts:end -->

## 含义

承载上游统计脚本已冻结的逐切片或逐分面组间比较显著性注记（`p_value`, `stat_label`, 可选 `n_a/n_b`），使下游绘图模板彻底遵守「零内联统计检验」铁律——模板仅按 `(slice_id, feature, group_a, group_b)` 键关联并渲染文本注记，绝不在绘图脚本内调用 `wilcox.test` / `t.test` / `kruskal.test`。文件名固定为 `slice-group-stats.csv`。

<!-- user:start -->
<!-- user:end -->
