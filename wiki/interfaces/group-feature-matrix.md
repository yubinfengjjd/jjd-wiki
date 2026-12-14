---
type: interface
slug: group-feature-matrix
title: 聚合分组×特征数值矩阵长表
columns:
  group:
    type: str
    description: 细胞亚群、样本或分组名称（列/叶节点标识）
    required: true
  feature:
    type: str
    description: 基因、通路或特征名称（行标识）；(group, feature) 联合键必须唯一
    required: true
  value:
    type: float
    description: 聚合数值（平均表达、伪批量表达或已标准化 Z-score；由模板 value_mode 区分原值展示与行标准化）
    required: true
  lineage:
    type: str
    description: 可选分组所属谱系/大类（用于无根树透明包络或列注释条）
    required: false
  feature_group:
    type: str
    description: 可选特征所属功能模块/通路大类（用于热图左侧行拆色带）
    required: false
  group_order:
    type: int
    description: 可选分组显示顺序（从 1 起）
    required: false
  feature_order:
    type: int
    description: 可选特征显示顺序（从 1 起）
    required: false
---
# 聚合分组×特征数值矩阵长表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| group | str | 必需 | 细胞亚群、样本或分组名称（列/叶节点标识） |
| feature | str | 必需 | 基因、通路或特征名称（行标识）；(group, feature) 联合键必须唯一 |
| value | float | 必需 | 聚合数值（平均表达、伪批量表达或已标准化 Z-score；由模板 value_mode 区分原值展示与行标准化） |
| lineage | str | 可选 | 可选分组所属谱系/大类（用于无根树透明包络或列注释条） |
| feature_group | str | 可选 | 可选特征所属功能模块/通路大类（用于热图左侧行拆色带） |
| group_order | int | 可选 | 可选分组显示顺序（从 1 起） |
| feature_order | int | 可选 | 可选特征显示顺序（从 1 起） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/functional-grouped-physical-cell-heatmap|物理锁格功能分组基因表达热图]] · [[templates/metabolite-class-annotated-heatmap|差异代谢物大类分块与引线聚类热图]] · [[templates/unrooted-transcriptomic-tree-hull|无根转录组相似树与谱系包络图]]
<!-- facts:end -->

## 含义

一行代表一个已聚合的 `(group, feature)` 矩阵单元（不含逐细胞列，也不强加气泡图专用的 `percent` 阳性比例语义）。联合键 `(group, feature)` 必须唯一且 `value` 必须有限无 NA。下游模板须显式声明 `value_mode`（`precomputed` 仅按原值展示 vs `row_zscore` 显式执行逐行 Z-score 标准化），杜绝静默二次缩放。与 `render-feature-heatmap`（逐细胞长表）和 `render-group-heatmap`（带 `percent` 表达比例的 SCP 热图契约）严格区分。文件名固定为 `group-feature-matrix.csv`。

<!-- user:start -->
<!-- user:end -->
