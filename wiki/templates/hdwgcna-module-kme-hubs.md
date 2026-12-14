---
type: template
id: hdwgcna-module-kme-hubs
title: hdWGCNA分模块kME与Hub基因网格图
status: draft
layouts: []
sources:
- methods/coexpression-ppi-network
panels: []
language: r
primary_method: coexpression-ppi-network
style_tier: variant
craft_tier: gold
journal_style: hdWGCNA
tags:
- single-cell
- transcriptomics
chart_types:
- bar
keywords:
- hdWGCNA
- WGCNA
- PlotKMEs
- kME
- hub-genes
- coexpression-module
favorite: false
---
# hdWGCNA分模块kME与Hub基因网格图

![[templates/hdwgcna-module-kme-hubs/preview.png]]

<!-- facts:start -->
- 来源：[[methods/coexpression-ppi-network|共表达网络（WGCNA）与分子互作网络分析]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/bar]]
- 输入接口：[[interfaces/wgcna-module-kme-table|WGCNA模块基因kME连通性与Hub排序表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于 WGCNA / hdWGCNA 共表达模块识别完成后的模块内基因连通性（`kME`）与核心 Hub 基因展示，以 `hdWGCNA::PlotKMEs` 标志性 `3:2` 双列单元网格排版：左侧为各模块基因按 `kME` 升序排列的实心阶梯轮廓，右侧竖排居中斜体列出按 `min_rank <= n_hubs` 选出的全部 Top Hub 基因（严格保留第 `n_hubs` 秩并列基因）。默认排除 `grey` 未分配模块（可通过 `exclude_grey = false` 显式展示），对 `white`/`lightyellow` 等相对亮度 `> 0.90` 的极浅色模块自动加细深灰描边防白底隐身。

## 不适用

本模板仅消费上游计算好的基因-模块-`kME` 长表，不直接读取 `Seurat`/`.rds` 对象，不重新计算模块特征基因（ME/hME）或相关系数；如需展示共表达模块功能富集条目横条图，请使用同槽默认模板 `coexpr-module-enrich-bars`。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/coexpression-ppi-network]]，作为 `(coexpression-ppi-network, bar)` 槽位 `style_tier: variant`；绑定标准接口 [[interfaces/wgcna-module-kme-table]]。查重说明：同槽默认 `coexpr-module-enrich-bars` 为功能富集横条，本模板为 `hdWGCNA::PlotKMEs` 风格分模块 `kME` 升序轮廓配右侧斜体 Hub 基因列表网格。

## 数据要求

### kme（`wgcna-module-kme-table.csv`）：WGCNA/hdWGCNA 模块成员 `kME` 长表 [[interfaces/wgcna-module-kme-table|WGCNA模块基因kME连通性与Hub排序表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| gene_name | str | 必需 | 基因名称（同一 `module` 内唯一） |
| module | str | 必需 | 所属共表达模块名称或 WGCNA 颜色名 |
| kME | float | 必需 | 基因与模块特征基因的相关系数（`[-1, 1]` 有限数值） |
| assigned | str | 可选 | 是否为已分配有效模块（`TRUE`/`FALSE`，`FALSE` 对应未分配基因） |
| within_module_rank | int | 可选 | 模块内按 `kME` 降序的最小并列秩次 |
| top_hub_rank | int | 可选 | Top Hub 秩次 |
| module_color | str | 可选 | 模块显示色十六进制码或合法 R 颜色名 |

### 可覆盖的 style

- `modules`：`null`（显式指定展示的模块列表；为 `null` 时按模块基因数降序取 `top_modules`）
- `top_modules`：`10`（高模块数全集时的默认展示上限）
- `exclude_grey`：`true`（默认排除 `assigned == FALSE` 或 `tolower(module) == "grey"`）
- `n_hubs`：`10`（按 `min_rank <= n_hubs` 保留含并列的全部 Hub 基因）
- `ncol`：`5`
- `gene_wrap`：`16`
- `module_wrap`：`16`
- `width_in`：`12.0`
- `height_in`：`null`（按网格行数与并列 Hub 数自适应）
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：10x Genomics *3k PBMCs from a Healthy Donor*（Cell Ranger 1.1.0，6,201 基因覆盖 58 个已分配模块 3,902 行 + `grey` 未分配 2,299 行），来源：<https://www.10xgenomics.com/datasets/3-k-pbm-cs-from-a-healthy-donor-1-standard-1-1-0>，许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/wgcna-module-kme-table.csv`（6,201 行，367,701 字节，SHA-256 `646b1394e4460c66291bb69d35f063b5669b5addf23d627592a1e23df931d187`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）、`patchwork`（1.3.2, MIT）；上游计算由 `hdWGCNA`（0.4.13, MIT）与 `WGCNA`（1.74, GPL-2+）完成。
- **T2 科学边界**：`pbmc3k` 为单健康供体公开数据，metacells 并非独立生物学供体重复；模块 `maroon` 在 rank 10 存在 `AC147651.3` 与 `NDST1` 并列，模板严格按 `min_rank <= n_hubs` 同时保留两基因不截断。

## 使用记录

<!-- user:start -->
<!-- user:end -->
