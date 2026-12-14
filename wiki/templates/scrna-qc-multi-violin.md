---
type: template
id: scrna-qc-multi-violin
title: 单细胞多指标QC小提琴联图
status: draft
layouts: []
sources:
- methods/cell-quality-control
panels: []
language: r
primary_method: cell-quality-control
style_tier: default
craft_tier: gold
journal_style: Seurat / Classic
tags:
- single-cell
- transcriptomics
chart_types:
- violin
keywords:
- scRNA-seq
- QC
- VlnPlot
- nFeature_RNA
- nCount_RNA
- percent.mt
- violin
favorite: false
---
# 单细胞多指标QC小提琴联图

![[templates/scrna-qc-multi-violin/preview.png]]

<!-- facts:start -->
- 来源：[[methods/cell-quality-control|单细胞质量控制]]
- 语言：r
- 标签：single-cell、transcriptomics
- 图型：[[chart-types/violin]]
- 输入接口：[[interfaces/scrna-qc-metrics-table|单细胞多指标质量控制元数据表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于单细胞转录组质量控制（QC）阶段，以 `Seurat::VlnPlot + cowplot::plot_grid` 风格横排展示 1–6 个独立纵轴量纲的 QC 指标（默认 `nFeature_RNA`、`nCount_RNA`、`percent.mt`）在各样本、批次或细胞类型分组中的分布轮廓。支持可选抖动散点（`show_points`）、各指标独立 QC 水平红虚线阈值（`cutoffs`）、长下划线分组名自动折行与低样本/零方差分组安全守卫。

## 不适用

本模板仅负责读取已计算导出的全转录组单细胞 QC 元数据表并绘图，不直接读取原始 `Seurat`/`.rds` 对象，不执行细胞过滤、双细胞识别或统计显著性检验；严禁以截断基因子集伪造全转录组 QC 分布，亦不适用于单指标堆叠通路打分图。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/cell-quality-control]]，填补 `(cell-quality-control, violin)` 空白默认槽（`style_tier: default`）；绑定标准接口 [[interfaces/scrna-qc-metrics-table]]，通过 `code/rwiki_table.R` 执行表头去重与非负有限值校验。

## 数据要求

### qc（`scrna-qc-metrics-table.csv`）：单细胞多指标 QC 元数据长表 [[interfaces/scrna-qc-metrics-table|单细胞多指标质量控制元数据表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 可选 | 去敏细胞唯一标识（提供时表内不得重复） |
| group | str | 必需 | 细胞分组标签（样本、批次或注释细胞类型） |
| nFeature_RNA | float | 必需 | 单细胞检出基因数（非负有限数值） |
| nCount_RNA | float | 必需 | 单细胞总 UMI 计数（非负有限数值） |
| percent.mt | float | 必需 | 线粒体基因表达占比（非负有限数值；允许附带 `percent.rb` 等额外数值 QC 列） |

### 可覆盖的 style

- `metrics`：`["nFeature_RNA", "nCount_RNA", "percent.mt"]`（1–6 个表内数值 QC 列）
- `group_levels`：`null`（显式指定 X 轴分组顺序）
- `label_wrap`：`16`（长组名自动折行宽度）
- `show_points`：`false`（是否叠加低透明度防过绘抖动点）
- `point_size`：`0.45`
- `cutoffs`：`{}`（按指标名映射的水平红虚线阈值列表，如 `{"nFeature_RNA":[300,2200],"percent.mt":[5]}`）
- `x_label`：`"Identity"`
- `width_in`：`12.0`
- `height_in`：`5.8`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：10x Genomics *3k PBMCs from a Healthy Donor*（Cell Ranger 1.1.0，2,638 细胞 × 13,709 基因，已做 `cell0001` 风格确定性去敏重编号），来源：<https://www.10xgenomics.com/datasets/3-k-pbm-cs-from-a-healthy-donor-1-standard-1-1-0>，许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/scrna-qc-metrics-table.csv`（2,638 行，124,640 字节，SHA-256 `8d965b9168436b30676b35559c22d035af2d97b174363ff4850da062256d771c`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）、`patchwork`（1.3.2, MIT）；上游导出参考 `Seurat`（5.6.0, MIT）。
- **T2 科学边界**：`pbmc3k` 仅为单一健康供体公开数据集，各细胞亚群不代表独立生物学重复供体，示例仅用于验证多指标小提琴排版与阈值叠加机制。

## 使用记录

<!-- user:start -->
<!-- user:end -->
