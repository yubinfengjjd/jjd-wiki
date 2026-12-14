---
type: interface
slug: wgcna-module-kme-table
title: WGCNA模块基因kME连通性与Hub排序表
columns:
  gene_name:
    type: str
    description: 基因名称（模块内唯一）
    required: true
  module:
    type: str
    description: 所属共表达模块名称或 WGCNA 颜色名（如 turquoise、maroon、grey）
    required: true
  kME:
    type: float
    description: 该基因与所属模块特征基因（ME/hME）的模块成员相关系数（[-1, 1] 有限数值）
    required: true
  assigned:
    type: str
    description: 是否属于已分配有效模块（FALSE 对应 grey 未分配基因）
    required: false
  within_module_rank:
    type: int
    description: 模块内按 kME 降序的最小并列秩次（min rank）
    required: false
  top_hub_rank:
    type: int
    description: 可选 Top Hub 秩次（与 min rank 口径一致，并列秩次同时保留）
    required: false
  module_color:
    type: str
    description: 可选模块显示颜色十六进制码或合法 R 颜色名
    required: false
---
# WGCNA模块基因kME连通性与Hub排序表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| gene_name | str | 必需 | 基因名称（模块内唯一） |
| module | str | 必需 | 所属共表达模块名称或 WGCNA 颜色名（如 turquoise、maroon、grey） |
| kME | float | 必需 | 该基因与所属模块特征基因（ME/hME）的模块成员相关系数（[-1, 1] 有限数值） |
| assigned | str | 可选 | 是否属于已分配有效模块（FALSE 对应 grey 未分配基因） |
| within_module_rank | int | 可选 | 模块内按 kME 降序的最小并列秩次（min rank） |
| top_hub_rank | int | 可选 | 可选 Top Hub 秩次（与 min rank 口径一致，并列秩次同时保留） |
| module_color | str | 可选 | 可选模块显示颜色十六进制码或合法 R 颜色名 |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/hdwgcna-module-kme-hubs|hdWGCNA分模块kME与Hub基因网格图]]
<!-- facts:end -->

## 含义

一行代表一个基因在其所属 WGCNA/hdWGCNA 共表达模块中的特征基因连通性 `kME` 记录。`grey` 未分配模块可通过 `assigned = FALSE` 或模块名显式识别，绘图层默认排除未分配 `grey` 模块并按 `min rank <= n_hubs` 规则完整保留并列 Top Hub 基因，不静默截断并列基因。文件名固定为 `wgcna-module-kme-table.csv`。

<!-- user:start -->
<!-- user:end -->
