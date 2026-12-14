---
type: template
id: dl-epoch-loss-accuracy-curves
title: 深度学习损失与准确率双联学习曲线图
status: draft
layouts: []
sources:
- methods/binary-ml-benchmark
panels: []
language: r
primary_method: binary-ml-benchmark
style_tier: variant
craft_tier: gold
journal_style: Matplotlib / Classic
tags:
- 机器学习
- machine-learning
- diagnostic-roc
chart_types:
- trend
keywords:
- deep-learning
- learning-curve
- epoch-loss
- accuracy-curve
- overfitting-diagnostic
- PyTorch
favorite: false
---
# 深度学习损失与准确率双联学习曲线图

![[templates/dl-epoch-loss-accuracy-curves/preview.png]]

<!-- facts:start -->
- 来源：[[methods/binary-ml-benchmark|二分类机器学习多算法组合基准与嵌套防泄漏泛化评估]]
- 语言：r
- 标签：机器学习、machine-learning、diagnostic-roc
- 图型：[[chart-types/trend]]
- 输入接口：[[interfaces/dl-epoch-metrics-table|深度学习训练与验证轮次指标表]]
- 接口结构匹配的分析方法（仅结构候选，未核实语义）：暂无

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 适用

适用于深度神经网络（MLP、CNN、Transformer 等）训练过程的 1×2 并排 `Loss Curve` 与 `Accuracy Curve` 学习曲线监控与过拟合诊断。忠实复原 `matplotlib` Tab10 蓝（`Train #1F77B4`）/橙（`Validation #FF7F0E`）双色、纯白无网格全封闭细黑框语法，内置四角碰撞避让图例（`legend_position = "auto"`），透明校验并转换 `[0, 1]` 比例与 `[0, 100]` 百分比两类准确率口径并同步更新纵轴标题，支持可选最佳验证轮次参考虚线（`show_best_val = true`）。

## 不适用

本模板仅可视化已导出的训练/验证 Epoch 日志表，不执行神经网络训练或早停调参；严禁将独立外部留出测试集结果填入 `validation_*` 列冒充验证曲线，亦禁止混用比例与百分比两种准确率口径。

## 知识关联检查

2026-12-14：新建模板主归属方法 [[methods/binary-ml-benchmark]]，作为 `(binary-ml-benchmark, trend)` 槽位 `style_tier: variant`；绑定标准接口 [[interfaces/dl-epoch-metrics-table]]。查重说明：同槽默认 `ml-threshold-tradeoff-facets` 为概率阈值分面，本模板为深度学习 Epoch 级 Train/Validation 双联学习曲线。

## 数据要求

### epochs（`dl-epoch-metrics-table.csv`）：深度学习逐 Epoch 训练/验证监控日志 [[interfaces/dl-epoch-metrics-table|深度学习训练与验证轮次指标表]]

| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| epoch | int | 必需 | 训练轮次正整数（表内唯一） |
| train_loss | float | 必需 | 训练集该轮平均损失（有限实数） |
| validation_loss | float | 必需 | 训练内划分验证集平均损失（有限实数） |
| train_accuracy | float | 必需 | 训练集准确率（`[0, 1]` 比例或 `[0, 100]` 百分比，须与验证列同口径） |
| validation_accuracy | float | 必需 | 验证集准确率（与 `train_accuracy` 同口径） |

### 可覆盖的 style

- `accuracy_unit`：`"percent"`（`"percent"` 显示 `0–100` 与 `Accuracy (%)`；`"proportion"` 显示 `0–1` 与 `Accuracy`；以两列最大值 `<= 1` 判定为比例口径、`> 1` 判定为百分数口径，故全轮准确率均 `<= 1%` 的极端百分数表须先换算为比例口径再输入）
- `legend_position`：`"auto"`（逐面板四角碰撞避让，某面板四角均撞曲线时自动外置该面板底部）
- `show_best_val`：`false`（设为 `true` 时分别标出最低验证损失与最高验证准确率轮次竖虚线）
- `width_in`：`10.5`
- `height_in`：`4.4`
- `dpi`：`300`

## 公开示例与许可

- **公开数据集**：UCI Machine Learning Repository Dataset 151 *Connectionist Bench (Sonar, Mines vs. Rocks)*，创建者 **Terry Sejnowski & R. Gorman (1988)**（100 Epochs，基于 144 行训练集内的 **114 内训 / 30 验证**分层划分，未触碰 64 行独立测试集），来源：<https://archive.ics.uci.edu/dataset/151/connectionist+bench+sonar+mines+vs+rocks>（DOI: `10.24432/C5T01Q`），许可：[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)（随 `example/ATTRIBUTION.md` 同步分发）。
- **冻结溯源（Pack B v3）**：`source_manifest_packageB_v3.json`（SHA-256 `5a024d13e83fbd0cdc67c6e03949b8ce165c1cef87cd17eec87be2ec19238cfc`）、`packageB_v3_sha256.json`（SHA-256 `bb72254d6c8243390dc38661a9b6a86ed8b15c78dc3218cd2653ed8d46128c56`）；示例 CSV `example/dl-epoch-metrics-table.csv`（100 行，5,560 字节，SHA-256 `d1e172e68527a00f1fd3ac04c49fde58ff6bca791930d25fad59480b9f7321ad`）；本地校验器 `code/rwiki_table.R`（SHA-256 `131be0620e7d0f9ca87c073c5c35d0344967930a706439af7b6f0362c6b63c7e`）。
- **软件栈与许可**：渲染器本体为 `LicenseRef-Wiki-Original`，运行时依赖 R `jsonlite`（2.0.0, MIT）、`ggplot2`（4.0.3, MIT）、`patchwork`（1.3.2, MIT）；上游训练在 NVIDIA RTX 3080 Ti CUDA 12.4 环境下由 PyTorch（`2.6.0+cu124`, BSD-3-Clause）与 Python 3.10.11 实跑导出。
- **T2 科学边界**：本公开示例为小样本 114/30 训练内划分的真实 CUDA 实跑记录，100 Epoch 末段呈现明显过拟合特征（最终训练准确率 `1.000`、验证准确率 `0.867`、验证损失回升至 `0.462`）；如实保留过拟合形态用于教学诊断，不代表临床最优泛化模型。

## 使用记录

<!-- user:start -->
<!-- user:end -->
