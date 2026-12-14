---
type: template
id: wgcna-soft-threshold-diagnostic
title: WGCNA软阈值双联诊断图
status: draft
layouts: []
sources:
- methods/coexpression-ppi-network
panels: []
language: r
primary_method: coexpression-ppi-network
style_tier: default
craft_tier: gold
journal_style: hdWGCNA
tags:
- single-cell
- transcriptomics
chart_types:
- scatter
keywords:
- WGCNA
- hdWGCNA
- soft-threshold
- scale-free-topology
- mean-connectivity
- power-scan
favorite: false
---
# WGCNA软阈值双联诊断图

![[templates/wgcna-soft-threshold-diagnostic/preview.png]]

<!-- facts:start -->
- 来源：[[methods/coexpression-ppi-network|共表达网络（WGCNA）与分子互作网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/scatter]]
- 输入接口：[[interfaces/wgcna-softpower-table|WGCNA软阈值功率扫描诊断表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 WGCNA 与 hdWGCNA 共表达网络构建前的软阈值功率（Soft Threshold `power`）筛选诊断，将 `Scale independence`（无标度拟合优度 vs `power`）与 `Mean connectivity`（平均连通度 vs `power`）并排整合为 1×2 全封闭黑框点状网格诊断图。保留 `#7AC5CD` 湖蓝青扫描点、红色无标度阈值线（默认 `0.8`）与选定软阈值双面板红环同步高亮；当表含 `slope` 且 `signed_r2 = true` 时按 `-sign(slope) * SFT.R.sq` 绘制有符号拟合优度，缺失 `slope` 或关闭 `signed_r2` 时诚实回退 `SFT.R.sq` 并自动切换纵轴标题。

## 不适用

本模板只消费上游 `TestSoftPowers` / `pickSoftThreshold` 已导出的功率扫描表，不执行共表达相关性计算或软阈值搜索，不适合替代下游基因聚类树状图或模块特征基因热图。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/coexpression-ppi-network]]，填补 `(coexpression-ppi-network, scatter)` 空白默认槽（`style_tier: default`）；绑定标准接口 [[interfaces/wgcna-softpower-table]]，通过 `code/rwiki_table.R` 校验正整数唯一 `power`、`[0, 1]` 范围 `SFT.R.sq` 与非负 `mean.k`。

## 数据要求

### softpower（`wgcna-softpower-table.csv`）：WGCNA/hdWGCNA 软阈值扫描诊断表 [[interfaces/wgcna-softpower-table|WGCNA软阈值功率扫描诊断表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| power | int | 必需 | 候选软阈值幂次（正整数且表内唯一） |
| SFT.R.sq | float | 必需 | 无标度拓扑拟合决定系数 $R^2$（`[0, 1]`） |
| mean.k | float | 必需 | 对应软阈值下的网络平均连通度（非负有限数值） |
| slope | float | 可选 | 对数度分布回归斜率；存在且 `signed_r2=true` 时计算 `-sign(slope) * SFT.R.sq` |
| selected_soft_power | str | 可选 | 是否为上游选定软阈值（`TRUE`/`FALSE`，最多标记一行；可由 `style.selected_power` 覆盖） |

### 可覆盖的 style

- `signed_r2`：`true`（有 `slope` 列时启用有符号 `R²`，缺失 `slope` 时自动回退无符号 `R²`）
- `r2_cutoff`：`0.8`（红色水平参考线阈值）
- `selected_power`：`null`（优先覆盖表内 `selected_soft_power` 列的选定功率高亮；若显式传入表内不存在的功率值则绘图前直接报错拒绝）
- `width_in`：`10.0`
- `height_in`：`4.9`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：10x Genomics *3k PBMCs from a Healthy Donor*（Cell Ranger 1.1.0，网络构建子群 651 细胞构建 metacells 后经 `hdWGCNA::TestSoftPowers` 扫描 15 个候选功率，选定 `power = 8`），来源：<https://www.10xgenomics.com/datasets/3-k-pbm-cs-from-a-healthy-donor-1-standard-1-1-0>，许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/wgcna-softpower-table.csv`（15 行，1,811 字节，SHA-256 `f52b8580c9d3497b81d25d29fff4afbf48b87d935b219069abe23ae3746f002b`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）、`patchwork`（1.3.2, MIT）；上游软阈值扫描由 `hdWGCNA`（0.4.13, MIT）与 `WGCNA`（1.74, GPL-2+）完成。
- **T2 科学边界**：`pbmc3k` 为单一健康供体数据集，hdWGCNA metacells 属于技术聚合单元而非独立生物学供体重复；示例仅用于验证软阈值扫描双面板可视化与有/无 `slope` 自动切换逻辑。

## 使用记录

<!-- user:start -->
<!-- user:end -->
