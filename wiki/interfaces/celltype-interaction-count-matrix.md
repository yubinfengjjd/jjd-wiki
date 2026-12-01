---
type: interface
slug: celltype-interaction-count-matrix
title: 细胞类型成对互作计数矩阵长表
columns:
  sender:
    type: str
    description: 信号发出或行方向细胞亚群名称
    required: true
  receiver:
    type: str
    description: 信号接收或列方向细胞亚群名称
    required: true
  interaction_count:
    type: int
    description: 该细胞对之间显著配受体互作对总数（非负整数，口径由 count_definition 明示）
    required: true
  sender_lineage:
    type: str
    description: 发送细胞所属大类/谱系分组（用于行分组或括号注释），可选
    required: false
  receiver_lineage:
    type: str
    description: 接收细胞所属大类/谱系分组（用于列分组或底部括号注释），可选
    required: false
  count_definition:
    type: str
    description: 显著互作计数统计口径声明（如 CellPhoneDB_v5_p0.05 或 CellChat_fullDB_p0.05），可选
    required: false
---
# 细胞类型成对互作计数矩阵长表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| sender | str | 必需 | 信号发出或行方向细胞亚群名称 |
| receiver | str | 必需 | 信号接收或列方向细胞亚群名称 |
| interaction_count | int | 必需 | 该细胞对之间显著配受体互作对总数（非负整数，口径由 count_definition 明示） |
| sender_lineage | str | 可选 | 发送细胞所属大类/谱系分组（用于行分组或括号注释），可选 |
| receiver_lineage | str | 可选 | 接收细胞所属大类/谱系分组（用于列分组或底部括号注释），可选 |
| count_definition | str | 可选 | 显著互作计数统计口径声明（如 CellPhoneDB_v5_p0.05 或 CellChat_fullDB_p0.05），可选 |

- 产出方法：[[methods/cell-cell-communication|细胞通讯与配受体网络分析]]
- 读取方法：无
- 使用的模板：[[templates/cellphonedb-marginal-bar-heatmap|细胞通讯成对互作计数热图与边缘总计柱图]]
<!-- facts:end -->

## 含义

一行代表一对细胞类型 `(sender, receiver)` 之间的汇总配受体互作计数 `interaction_count`（非负整数），行列可为对称方阵或非对称矩形子集（如 EC × 全基质、TME × 全基质）。必须显式声明 `count_definition`（例如 CellPhoneDB v5 显著配受体对 `p < 0.05` 计数，或 CellChat 全库置换显著对计数），严禁混淆“互作对数”与“加权概率和”。模板按行/列汇总直接绘制顶部与右侧边缘总计柱图，不重跑通讯推断。文件名固定为 `celltype-interaction-count-matrix.csv`。

<!-- user:start -->
<!-- user:end -->
