---
type: interface
slug: group-continuous-values
title: 单因素分组连续观测数值表
columns:
  group:
    type: str
    required: true
    description: 离散分组标签（2组或多组比较的 x 轴类别；不允许缺失或空字符串）
  value:
    type: float
    required: true
    description: 单个观测的连续数值（原尺度有限浮点数；采样单位与量纲由课题在 ylab/unit 显式说明，模板不做换算或统计检验）
  sample_id:
    type: str
    required: false
    description: 可选独立样本或观测唯一标识（便于去重与溯源审计，不参与核密度计算）
---
# 单因素分组连续观测数值表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| group | str | 必需 | 离散分组标签（2组或多组比较的 x 轴类别；不允许缺失或空字符串） |
| value | float | 必需 | 单个观测的连续数值（原尺度有限浮点数；采样单位与量纲由课题在 ylab/unit 显式说明，模板不做换算或统计检验） |
| sample_id | str | 可选 | 可选独立样本或观测唯一标识（便于去重与溯源审计，不参与核密度计算） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/notched-box-violin-jitter|凹口箱线小提琴与黑框抖动散点对比图]]
- 经模板关联的方法（经读取该接口的模板；不是 direct，按方法页准备数据）：[[methods/drug-sensitivity-repositioning|药物敏感性预测、CMap 重定位与靶点关联分析]]（adaptable） · [[methods/gene-set-scoring|基因集与通路签名打分]]（adaptable） · [[methods/set-intersection-and-group-stats|集合交集与通用组间统计分析]]（adaptable）
<!-- facts:end -->

## 含义

一行代表单因素离散分组 `group` 下的一个观测连续数值 `value`（可选附 `sample_id` 便于去重与溯源审计），适用于 2 组或多组连续变量分布对比（如预测药敏 `est.ic50`、通路富集得分 `Enrichscore`、临床或实验连续指标）。`value` 保持原始量纲有限浮点数，模板不做对数变换、归一化、单位换算或内联假设检验；采样单位与量纲由课题通过 `style.ylab` 与 `style.unit` 显式声明。

- **缺失与异常边界**：`group` 不允许空字符串或 `NA`；`value` 不允许非数值字符、`NaN` 或 `±Inf`。数值缺失默认报错（`na_action="error"`），仅在显式 `na_action="drop_with_disclosure"` 且不导致任一组清空时剔除并披露；组内 `n < 2`（默认 `min_group_n = 3`）或常量零方差组一律报错拦截，绝不静默丢组或伪造抖动。
- **与统计注记表的分离协作**：统计显著性 P 值文本或多组比较括号由可选接口 [[interfaces/slice-group-stats]] 单独传入，绘图脚本严禁内联计算 `wilcox.test` / `kruskal.test`；换数据时按组名与可选 `n_a/n_b` 强校验，杜绝沿用旧示例统计值。
- **与既有接口的区分与映射**：
  - 相比 [[interfaces/render-grouped-values]]（必需 `celltype + group + value` 三列两级单细胞结构），本接口仅要求 `group + value` 两列，可直接通过 `rwiki render --bindings` 绑定真实两列 CSV（如 `est.ic50,DNAmAge` 或 `Enrichscore,TGFBcluster`），无需构造占位 `celltype` 列；已有 `render-grouped-values`、`pathway-score-table` 或 `clinical-continuous-outcome-table` 也可通过显式 `bindings` 映射至 `(group, value)`。
  - 相比 [[interfaces/render-category-points]]（必需上游预计算 `jitter` 列），本接口不含外置抖动列，模板使用固定随机种子（`jitter_seed = 42`）实现可重复回放。

<!-- user:start -->
<!-- user:end -->
