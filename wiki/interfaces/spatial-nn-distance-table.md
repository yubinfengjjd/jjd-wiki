---
type: interface
slug: spatial-nn-distance-table
title: 空间转录组/蛋白组最近邻距离明细表
columns:
  slice_id:
    type: str
    description: 空间切片或视野（FOV）唯一标识（如 GSM7980867_PTC_4）
    required: true
  group:
    type: str
    description: 临床或组织分组（如 PTC(LN-) vs PTC(LN+)）
    required: true
  query_spot:
    type: str
    description: 查询端 Spot 或细胞唯一标识
    required: true
  target_spot:
    type: str
    description: 命中的最近邻目标端 Spot 或细胞唯一标识
    required: true
  query_type:
    type: str
    description: 查询端细胞类型或富集态标签（如 SPP1+TAM、TM4SF1+Malig）
    required: true
  target_type:
    type: str
    description: 目标端细胞类型或富集态标签（如 SPP1+TAM）
    required: true
  same_spot_flag:
    type: bool
    description: 查询端与目标端是否位于同一 Spot（TRUE 同点共富集 d=0 | FALSE 跨点邻近）
    required: true
  distance_mode:
    type: str
    description: 最近邻计算口径（cross_spot_exclude_self 跨点排除自身 | include_self 允许同点 d=0）
    required: true
  dist_um:
    type: float
    description: 物理欧氏最近邻距离（单位：微米 µm，非负）
    required: true
---
# 空间转录组/蛋白组最近邻距离明细表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| slice_id | str | 必需 | 空间切片或视野（FOV）唯一标识（如 GSM7980867_PTC_4） |
| group | str | 必需 | 临床或组织分组（如 PTC(LN-) vs PTC(LN+)） |
| query_spot | str | 必需 | 查询端 Spot 或细胞唯一标识 |
| target_spot | str | 必需 | 命中的最近邻目标端 Spot 或细胞唯一标识 |
| query_type | str | 必需 | 查询端细胞类型或富集态标签（如 SPP1+TAM、TM4SF1+Malig） |
| target_type | str | 必需 | 目标端细胞类型或富集态标签（如 SPP1+TAM） |
| same_spot_flag | bool | 必需 | 查询端与目标端是否位于同一 Spot（TRUE 同点共富集 d=0 | FALSE 跨点邻近） |
| distance_mode | str | 必需 | 最近邻计算口径（cross_spot_exclude_self 跨点排除自身 | include_self 允许同点 d=0） |
| dist_um | float | 必需 | 物理欧氏最近邻距离（单位：微米 µm，非负） |

- 产出方法：无
- 读取方法：无
- 使用的模板：[[templates/spatial-nn-kde-overlap|Visium 空间跨点最近邻共同带宽 KDE 重叠密度曲线图]]
<!-- facts:end -->

## 含义

一行代表一个查询端 `query_spot` 在指定 `distance_mode` 下到目标细胞类型 `target_type` 的最近邻物理距离（单位 `µm`）。在 55 µm Visium Spot 分辨率下，同一 Spot 可能同时富集两类细胞，因此必须通过 `same_spot_flag` 与 `distance_mode` 将“同点共富集比例 (`d=0`)”与“跨点排除自身最近邻距离分布 (`cross_spot_exclude_self`)”严格分离报告，严禁混为一谈。

<!-- user:start -->
<!-- user:end -->
