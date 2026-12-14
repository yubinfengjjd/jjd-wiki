---
type: template
id: rf-oob-error-convergence
title: 随机森林OOB与类别误差收敛曲线图
status: draft
layouts: []
sources:
- methods/binary-ml-benchmark
panels: []
language: r
primary_method: binary-ml-benchmark
style_tier: variant
craft_tier: gold
journal_style: Standard
tags:
- 机器学习
- machine-learning
- diagnostic-roc
chart_types:
- trend
keywords:
- random-forest
- OOB-error
- convergence
- classification-error
- ntree
favorite: false
---
# 随机森林OOB与类别误差收敛曲线图

![[templates/rf-oob-error-convergence/preview.png]]

<!-- facts:start -->
- 来源：[[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]]
- 语言：r
- 标签：机器学习、machine-learning、diagnostic-roc
- 图型：[[chart-types/trend]]
- 输入接口：[[interfaces/rf-oob-error-curve-table|随机森林OOB与类别误差随树数收敛表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于随机森林分类模型（二分类或多分类）随决策树累计棵数 `1..N` 增加的总体袋外误差（`OOB`）与各类别误差收敛诊断，1:1 复原 `randomForest::plot()` 的黑实线/红虚线/绿点线色型双编码与全封闭黑框视觉语法，并补齐自动四角碰撞避让图例（`legend_position = "auto"`）及可选最小 OOB 竖虚线标注（`show_min_oob = true`）。

## 不适用

本模板仅可视化上游已导出的 `err.rate` 收敛表，严禁在绘图脚本内调用 `randomForest()` 重新拟合模型；不适用于回归任务 MSE 收敛或按预测概率阈值扫描的四指标权衡分面（后者请使用同槽默认 `ml-threshold-tradeoff-facets`）。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/binary-ml-benchmark]]，作为 `(binary-ml-benchmark, trend)` 槽位 `style_tier: variant`；绑定标准接口 [[interfaces/rf-oob-error-curve-table]]。查重说明：同槽默认 `ml-threshold-tradeoff-facets` 为概率阈值四指标分面，本模板为随机森林树数 OOB 与类别误差收敛三线/多线图。

## 数据要求

### errors（`rf-oob-error-curve-table.csv`）：随机森林 `err.rate` 宽表 [[interfaces/rf-oob-error-curve-table|随机森林OOB与类别误差随树数收敛表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| tree | int | 必需 | 决策树累计棵数（正整数且表内唯一） |
| OOB | float | 必需 | 总体袋外分类误差率（`[0, 1]`） |
| `<class_1..k>` | float | 可选 | 除 `tree` 与 `OOB` 外的全部类别误差列（动态识别，每列严格位于 `[0, 1]`） |

### 可覆盖的 style

- `title`：`"Random Forest Error Convergence"`
- `legend_position`：`"auto"`（四角碰撞避让；过密或超过 6 序列时自动外置右侧）
- `legend_label_wrap`：`18`
- `show_min_oob`：`false`（设为 `true` 时标出最小 OOB 对应树数竖虚线）
- `width_in`：`null`（按图例位置自动决定 `6.2` 或 `7.4`+）
- `height_in`：`5.5`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（208 样本 × 60 能量带特征；70/30 分层划分，训练集 144 / 测试集 64，`seed = 385`，`ntree = 500`），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/rf-oob-error-curve-table.csv`（500 行，29,445 字节，SHA-256 `e8130c137df6b302bd195ea4c3661837410a472f8cb7658c6fccaf5b842766be`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）；上游误差曲线由 `randomForest`（4.7.1.2, GPL-2+）在训练集上导出。
- **T2 科学边界**：OOB 误差仅反映训练集内部袋外泛化收敛趋势，独立留出测试集性能须另行评估，不得将 OOB 误差当作外部验证结论。

## 使用记录

<!-- user:start -->
<!-- user:end -->
