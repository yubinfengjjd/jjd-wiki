---
type: interface
slug: perturbation-response-profile-table
title: 单与组合扰动转录组响应预测表
columns:
  perturbation:
    type: str
    description: 扰动条件标识（单基因如 GENE1+ctrl、双基因组合如 GENE1+GENE2 或药物+浓度）
    required: true
  perturbation_type:
    type: str
    description: 扰动类型（single_ko、double_ko、crispri、crispra、drug 或 cytokine）
    required: true
  gene:
    type: str
    description: 预测表达变化的响应基因符号
    required: true
  pred_mean:
    type: float
    description: 扰动后模型预测的表达均值（与输入归一化尺度一致，如 log1p CP10K）
    required: true
  ctrl_mean:
    type: float
    description: 未扰动对照细胞群体表达均值
    required: true
  delta_pred:
    type: float
    description: 模型预测相对对照表达变化量（pred_mean - ctrl_mean）
    required: true
  obs_mean:
    type: float
    description: 留出测试集真实观测表达均值（纯未见扰动外推无真值时可缺省）
    required: false
  delta_obs:
    type: float
    description: 留出测试集真实观测表达变化量（obs_mean - ctrl_mean）
    required: false
  pred_std:
    type: float
    description: 模型预测不确定度或跨细胞/集成标准差
    required: false
  gi_synergy_score:
    type: float
    description: 双基因组合扰动的遗传互作（GI）非线性协同/拮抗偏移分数（相对加性模型）
    required: false
  cell_type:
    type: str
    description: 细胞类型或细胞系上下文
    required: false
  method_id:
    type: str
    description: 产出该表的虚拟细胞方法或实现分支标识
    required: false
---
# 单与组合扰动转录组响应预测表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| perturbation | str | 必需 | 扰动条件标识（单基因如 GENE1+ctrl、双基因组合如 GENE1+GENE2 或药物+浓度） |
| perturbation_type | str | 必需 | 扰动类型（single_ko、double_ko、crispri、crispra、drug 或 cytokine） |
| gene | str | 必需 | 预测表达变化的响应基因符号 |
| pred_mean | float | 必需 | 扰动后模型预测的表达均值（与输入归一化尺度一致，如 log1p CP10K） |
| ctrl_mean | float | 必需 | 未扰动对照细胞群体表达均值 |
| delta_pred | float | 必需 | 模型预测相对对照表达变化量（pred_mean - ctrl_mean） |
| obs_mean | float | 可选 | 留出测试集真实观测表达均值（纯未见扰动外推无真值时可缺省） |
| delta_obs | float | 可选 | 留出测试集真实观测表达变化量（obs_mean - ctrl_mean） |
| pred_std | float | 可选 | 模型预测不确定度或跨细胞/集成标准差 |
| gi_synergy_score | float | 可选 | 双基因组合扰动的遗传互作（GI）非线性协同/拮抗偏移分数（相对加性模型） |
| cell_type | str | 可选 | 细胞类型或细胞系上下文 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

- 产出方法：[[methods/cellflow-ot-perturbation|最优传输流匹配单细胞扰动分布生成（CellFlow）]] · [[methods/dbdiffusion-cfg-perturbation|无分类器引导潜空间扩散与预测赋能去偏扰动预测（dbDiffusion）]] · [[methods/gears-perturbation-prediction|单基因与组合扰动转录组图神经网络预测（GEARS）]] · [[methods/perturbnet-cinn-perturbation|条件可逆神经网络化学扰动分布生成（PerturbNet）]] · [[methods/prnet-chemical-perturbation|分子指纹与细胞上下文化学扰动响应预测（PRnet）]] · [[methods/scgen-perturbation-extrapolation|变分自编码器潜空间向量算术跨细胞类型扰动预测（scGen）]] · [[methods/state-transition-perturbation|细胞集 Transformer 扰动状态转移预测（Arc Institute STATE）]]
- 读取方法：[[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]]
- 使用的模板：[[templates/perturbation-response-gi-panel|单与组合扰动表达预测校验与遗传互作象限双联图]]
<!-- facts:end -->

## 含义

一行代表特定单基因、双基因组合或化学扰动（`perturbation`）在指定细胞背景（`cell_type`）下，某一目标基因（`gene`）的预测转录组表达水平（`pred_mean`）、对照基线（`ctrl_mean`）与预测净变化量（`delta_pred`）；若存在留出实验真值，则同步给出 `obs_mean` 与 `delta_obs` 以便对接基准评估（`perturbation-benchmark-eval`）。该接口统一承接 `GEARS`、`STATE`、`PerturbNet`、`scGen`、`PRnet`、`scGPT` 等响应预测模型。最易出错的前提是不同数据集的归一化尺度（log1p 归一化 vs 原始计数）混用，以及把相对未扰动对照的 `delta_pred`（`ctrl_mean` 坐标系）与去系统偏移 `Systema` 坐标系混为一谈。

<!-- user:start -->
<!-- user:end -->
