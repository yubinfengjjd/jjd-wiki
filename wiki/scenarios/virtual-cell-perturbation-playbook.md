---
type: scenario
id: virtual-cell-perturbation-playbook
title: 虚拟细胞与计算机内扰动预测全链路决策树（Virtual Cell Playbook）
status: ready
data_domains:
- virtual-cell
picks:
- id: methods/sctenifoldknk-virtual-knockout
  note: Wave 1 · 野生型零扰动数据虚拟敲除（R 4.5.0 原生 PCNet + 张量去噪 + 流形对齐）
- id: methods/genki-vgae-knockout
  note: Wave 1 · 野生型零扰动数据变分图自编码器虚拟敲除（PyTorch/PyG VGAE）
- id: methods/celloracle-tf-knockout
  note: Wave 1 · 转录因子虚拟敲除信号传播与二维分化流场偏移（CellOracle）
- id: methods/regvelo-grn-knockout
  note: Wave 1 · 剪接动力学 ODE 与先验 GRN 联合虚拟敲除及命运偏移（RegVelo）
- id: methods/gears-perturbation-prediction
  note: Wave 1 · 单基因与双基因组合扰动表达外推与 GI 协同预测（GEARS）
- id: methods/scgen-perturbation-extrapolation
  note: Wave 2 · VAE 潜空间向量算术跨细胞类型扰动外推（scGen）
- id: methods/perturbnet-cinn-perturbation
  note: Wave 2 · cINN 条件可逆流耦合 scVI 化学扰动分布生成（PerturbNet）
- id: methods/prnet-chemical-perturbation
  note: Wave 2 · RDKit FCFP4 剂量指纹化学扰动响应预测（PRnet）
- id: methods/squidiff-diffusion-trajectory
  note: Wave 2 · 语义编码器 DDIM 条件扩散单细胞轨迹插值流场（Squidiff）
- id: methods/state-transition-perturbation
  note: Wave 2 · Arc Institute STATE 双向细胞集 Transformer 与能量 OT 扰动转移（arc-state）
- id: methods/cellflow-ot-perturbation
  note: Wave 2 · Theis Lab CellFlow 最优传输流匹配扰动分布生成（JAX CUDA + OTT-JAX）
- id: methods/dbdiffusion-cfg-perturbation
  note: Wave 2 · 无分类器引导潜空间扩散与训练集 PPI 去偏扰动预测（dbDiffusion）
- id: methods/celcomen-spatial-counterfactual
  note: Wave 2 · 空间微环境因果图神经网络与 simcomen 局部反事实敲除（Celcomen）
- id: methods/perturbation-benchmark-eval
  note: Wave 1 · 强制去系统偏移基准防线（Systema 全扰动质心 + cell-eval-aligned PDS/DE-F1 + scPerturBench
    + 留一法均值/线性基线）
tags:
- single-cell
- machine-learning
keywords:
- virtual cell
- in silico perturbation
- virtual knockout
- scTenifoldKnk
- CellOracle
- RegVelo
- GEARS
- GenKI
- Systema
- cell-eval
- scPerturBench
- Perturb-seq
- GRN
summary: 虚拟细胞（Virtual Cell）端到端研究与选型决策树：按数据前提分流野生型零扰动虚拟敲除（scTenifoldKnk/GenKI）、TF 调控流场与剪接动力学命运偏移（CellOracle/RegVelo）、单与组合扰动转录组外推（GEARS）及去系统偏移强制基线基准评测（Systema+cell-eval），并链接
  32 项前沿方法全景选型雷达与 7 大标准接口。
steps:
- id: vc-step-1-wt-knockout-screen
  step: 1
  title: 野生型单细胞网络虚拟敲除与靶基因响应排序
  method_id: sctenifoldknk-virtual-knockout
  when: 仅有野生型 scRNA-seq 数据、缺乏 Perturb-seq 实验数据时，预测敲除候选靶基因后受显著重塑的下游基因与功能模块
  inputs:
  - scrna-annotated-cells
  outputs:
  - virtual-ko-gene-rank-table
  interface: virtual-ko-gene-rank-table
  templates:
  - methods/sctenifoldknk-virtual-knockout
  - methods/genki-vgae-knockout
  next_steps:
  - vc-step-2-tf-vector-field
  - vc-step-3-splicing-grn-ko
  preconditions:
  - 虚拟敲除距离（manifold alignment distance / VGAE KL）反映野生型调控网络耦合度重塑，严禁直接宣称为真实湿实验 log2FC
    方向
  - 构建野生型 GRN 需先完成细胞类型提纯与基本质控，避免多谱系混杂产生虚假共表达边
  - scTenifoldKnk（PCNet+张量去噪+拉普拉斯对齐）与 GenKI（VGAE 图神经网络）估计量不同，可互为独立交叉验证，不可混用参数或合并打分
- id: vc-step-2-tf-vector-field
  step: 2
  title: 转录因子虚拟敲除信号传播与二维分化流场偏移
  method_id: celloracle-tf-knockout
  when: 已有单细胞转录组、2D 发育流形与基础 TF-target 调控网络（或配对 scATAC-seq），需评估敲除特定 TF 是否阻滞或逆转分化轨迹时
  inputs:
  - scrna-annotated-cells
  outputs:
  - perturbation-vector-field-table
  interface: perturbation-vector-field-table
  templates:
  - methods/celloracle-tf-knockout
  next_steps:
  - vc-step-4-combinatorial-perturbation
  preconditions:
  - 拟时序梯度与扰动流场必须在完全一致的二维嵌入坐标系下计算内积（Perturbation Score），严禁跨不同 UMAP 投影拼合箭头
  - 信号传播步数 n_propagation 决定网络多跳深度，必须固定并在 params_used 中披露，避免无限传播导致数值爆炸
- id: vc-step-3-splicing-grn-ko
  step: 3
  title: 剪接动力学 ODE 与先验 GRN 联合虚拟敲除
  method_id: regvelo-grn-knockout
  when: 具备真实 spliced 与 unspliced 剪接层计数及先验 TF-target 调控矩阵，需在连续时间动力学层面模拟调控边敲除对细胞速度与终末命运概率的影响时
  inputs:
  - scrna-annotated-cells
  outputs:
  - perturbation-vector-field-table
  interface: perturbation-vector-field-table
  templates:
  - methods/regvelo-grn-knockout
  - methods/squidiff-diffusion-trajectory
  next_steps:
  - vc-step-4-combinatorial-perturbation
  preconditions:
  - 必须确认 spliced 与 unspliced 来自真实内含子/外显子定量（velocyto/STARsolo），严禁把 total counts 复制充当两层
  - 先验 GRN 矩阵基因符号须与 AnnData var_names 严格对齐并披露交集覆盖率
- id: vc-step-4-combinatorial-perturbation
  step: 4
  title: 单基因、组合与化学扰动转录组外推（GEARS / scGen / PerturbNet / PRnet / STATE / CellFlow /
    dbDiffusion）
  method_id: gears-perturbation-prediction
  when: 已有部分单基因、组合或小分子扰动数据，需外推未见基因、双基因 GI 协同、跨细胞类型响应或新化合物/剂量转录组分布时
  inputs:
  - scrna-annotated-cells
  outputs:
  - perturbation-response-profile-table
  interface: perturbation-response-profile-table
  templates:
  - methods/gears-perturbation-prediction
  - methods/scgen-perturbation-extrapolation
  - methods/perturbnet-cinn-perturbation
  - methods/prnet-chemical-perturbation
  - methods/state-transition-perturbation
  - methods/cellflow-ot-perturbation
  - methods/dbdiffusion-cfg-perturbation
  next_steps:
  - vc-step-5-benchmark-eval
  preconditions:
  - 训练/验证/测试划分必须按未见扰动或未见细胞背景严格防泄漏切分，禁止同一扰动的细胞跨 train/test 泄漏
  - 输出 pred_mean、ctrl_mean 与 delta_pred 必须保持同一归一化表达尺度（如 log1p CP10K），并同步产出留出真值用于下一步基准核验
- id: vc-step-4b-spatial-counterfactual
  step: 5
  title: 空间微环境因果图神经网络反事实敲除与旁分泌通讯重塑（Celcomen）
  method_id: celcomen-spatial-counterfactual
  when: 具备带二维空间坐标的 Visium/Xenium 空间转录组切片，需模拟局部生态位基因敲除对邻域细胞通讯与表达的重塑效应时
  inputs:
  - scrna-annotated-cells
  outputs:
  - spatial-perturbation-comm-table
  interface: spatial-perturbation-comm-table
  templates:
  - methods/celcomen-spatial-counterfactual
  next_steps: []
  preconditions:
  - 必须提供真实二维组织空间坐标 obsm['spatial']，绘图前须按组织朝向校验律核对坐标轴方向
  - 反事实能量松弛与空间邻域置换 BH-FDR 反映模型化微环境耦合效应，不等同于体内湿实验直接干预 fold change
- id: vc-step-5-benchmark-eval
  step: 6
  title: 去系统偏移基准评测与强制简单基线对照（发表前必过门禁）
  method_id: perturbation-benchmark-eval
  when: 任何虚拟细胞扰动预测模型（GEARS/STATE/PerturbNet/scGPT 等）在宣称有效或投稿前，检验其是否超越均值/线性基线并剔除系统性非特异扰动偏移时
  inputs:
  - perturbation-response-profile-table
  outputs:
  - perturbation-benchmark-score-table
  interface: perturbation-benchmark-score-table
  templates:
  - methods/perturbation-benchmark-eval
  next_steps: []
  preconditions:
  - 必须同时报告经典 ctrl_mean 坐标系与 Systema 去系统偏移（全扰动质心 perturbation centroid）坐标系指标，严禁只报偏高的传统
    Pearson r(delta_ctrl)
  - 必须同表给出 ctrl_mean、留一法（leave-one-out）pert_mean 与 linear_additive 简单基线及净提升 baseline_delta，跑不赢简单基线不得宣称复杂模型有效
  - Top-20 DE 基因集必须仅从真实观测差异表达定义（或明确锁定评估基因集），禁止按模型自身预测排序挑选评估子集
---
# 虚拟细胞与计算机内扰动预测全链路决策树（Virtual Cell Playbook）

> 32 项选型目录（含第 1–14 项已验收实现、第 15–22 项来源与环境核验，以及第 23–32 项数据集、模型与评测框架的适用限制与本地核验状态）请先查阅：[[concepts/virtual-cell-frontier-radar|虚拟细胞前沿方法全景雷达与算力选型指南（2026）]]。

## 什么时候用

- 课题希望开展**计算机内基因敲除（in silico KO）**、**TF 扰动细胞命运流场模拟**、**未见单/组合 Perturb-seq 扰动响应预测**，或对已有虚拟细胞模型做**顶刊级去系统偏移基准评测**。
- 需要严格区分“零扰动野生型数据可行方法”与“需要 Perturb-seq 训练数据的方法”，避免错配算法前提或被传统 `Pearson r` 虚高假象误导。

## 首选组合

<!-- facts:start -->
| 条目 | 级别 | 状态 | 说明 |
|---|---|---|---|
| [[methods/sctenifoldknk-virtual-knockout|野生型单细胞调控网络虚拟敲除（scTenifoldKnk）]] | L2 | ready · 可用 | Wave 1 · 野生型零扰动数据虚拟敲除（R 4.5.0 原生 PCNet + 张量去噪 + 流形对齐） |
| [[methods/genki-vgae-knockout|野生型变分图自编码器虚拟敲除（GenKI）]] | L2 | ready · 可用 | Wave 1 · 野生型零扰动数据变分图自编码器虚拟敲除（PyTorch/PyG VGAE） |
| [[methods/celloracle-tf-knockout|转录因子虚拟敲除信号传播流场（CellOracle）]] | L2 | ready · 可用 | Wave 1 · 转录因子虚拟敲除信号传播与二维分化流场偏移（CellOracle） |
| [[methods/regvelo-grn-knockout|剪接动力学与调控网络联合虚拟敲除（RegVelo）]] | L2 | ready · 可用 | Wave 1 · 剪接动力学 ODE 与先验 GRN 联合虚拟敲除及命运偏移（RegVelo） |
| [[methods/gears-perturbation-prediction|单基因与组合扰动转录组图神经网络预测（GEARS）]] | L2 | ready · 可用 | Wave 1 · 单基因与双基因组合扰动表达外推与 GI 协同预测（GEARS） |
| [[methods/scgen-perturbation-extrapolation|变分自编码器潜空间向量算术跨细胞类型扰动预测（scGen）]] | L2 | ready · 可用 | Wave 2 · VAE 潜空间向量算术跨细胞类型扰动外推（scGen） |
| [[methods/perturbnet-cinn-perturbation|条件可逆神经网络化学扰动分布生成（PerturbNet）]] | L2 | ready · 可用 | Wave 2 · cINN 条件可逆流耦合 scVI 化学扰动分布生成（PerturbNet） |
| [[methods/prnet-chemical-perturbation|分子指纹与细胞上下文化学扰动响应预测（PRnet）]] | L2 | ready · 可用 | Wave 2 · RDKit FCFP4 剂量指纹化学扰动响应预测（PRnet） |
| [[methods/squidiff-diffusion-trajectory|条件扩散潜空间单细胞轨迹插值与流场偏移（Squidiff）]] | L2 | ready · 可用 | Wave 2 · 语义编码器 DDIM 条件扩散单细胞轨迹插值流场（Squidiff） |
| [[methods/state-transition-perturbation|细胞集 Transformer 扰动状态转移预测（STATE）]] | L2 | ready · 可用 | Wave 2 · Arc Institute STATE 双向细胞集 Transformer 与能量 OT 扰动转移（arc-state） |
| [[methods/cellflow-ot-perturbation|最优传输流匹配单细胞扰动分布生成（CellFlow）]] | L2 | ready · 可用 | Wave 2 · Theis Lab CellFlow 最优传输流匹配扰动分布生成（JAX CUDA + OTT-JAX） |
| [[methods/dbdiffusion-cfg-perturbation|无分类器引导潜空间扩散与预测赋能去偏扰动预测（dbDiffusion）]] | L2 | ready · 可用 | Wave 2 · 无分类器引导潜空间扩散与训练集 PPI 去偏扰动预测（dbDiffusion） |
| [[methods/celcomen-spatial-counterfactual|空间微环境因果图神经网络反事实扰动（Celcomen）]] | L2 | ready · 可用 | Wave 2 · 空间微环境因果图神经网络与 simcomen 局部反事实敲除（Celcomen） |
| [[methods/perturbation-benchmark-eval|虚拟细胞扰动预测去偏移基准评测（Systema+cell-eval）]] | L2 | ready · 可用 | Wave 1 · 强制去系统偏移基准防线（Systema 全扰动质心 + cell-eval-aligned PDS/DE-F1 + scPerturBench + 留一法均值/线性基线） |
<!-- facts:end -->

## 7 大标准中间表接口与可视化骨架对接

| 阶段 / 范式 | 标准中间表接口 | 下游可视化骨架方向（`Viz-Director` 配套） |
|---|---|---|
| 野生型虚拟敲除排序 | [[interfaces/virtual-ko-gene-rank-table|虚拟敲除扰动基因排序表]] | 显著受扰动基因棒棒糖/火山排序图 + 局部调控子网 |
| TF / 动力学扰动流场 | [[interfaces/perturbation-vector-field-table|扰动流场与细胞命运偏移表]] | 2D 扰动流线矢量场 + 发育梯度内积热图与命运转移条图 |
| 单/组合扰动表达响应 | [[interfaces/perturbation-response-profile-table|单与组合扰动转录组响应预测表]] | 预测 vs 观测 Δ 表达散点/热图 + GI 遗传互作协同象限图 |
| 跨模态翻译（Wave 3） | [[interfaces/cross-modal-translation-table|跨模态虚拟细胞映射与翻译表]] | 跨模态特征相关分布 + 顺式元件虚拟敲除效应轨图 |
| 空间反事实扰动（Wave 2 `Celcomen` 已实测；Wave 3 排期扩展） | [[interfaces/spatial-perturbation-comm-table|空间微环境扰动与细胞通讯重塑表]] | 组织切片 Δ 表达空间热点对照 + 邻域通讯重塑网络 |
| 细胞形态虚拟扰动（Wave 3） | [[interfaces/morphology-perturbation-table|细胞形态学虚拟扰动表]] | Cell Painting 形态偏移哑铃/雷达图 + FID 保真度对比 |
| 去偏移基准评测防线 | [[interfaces/perturbation-benchmark-score-table|虚拟细胞扰动模型基准评测表]] | Systema 去偏移前后哑铃图 + 6 指标基准热图（含基线红线） |

## 算力路由与防死机红线

- **远程算力主力（`big-ram`：`DESKTOP-TVGMF53`，26C/52T、256 GB RAM、RTX 3080 Ti 12 GB VRAM、Windows + WSL2 Ubuntu CUDA 12.6）**：所有虚拟细胞建模、GRN 张量去噪、PyTorch/PyG/ODE/JAX Flow/Diffusion 训练与基准批跑一律在 `big-ram` 隔离环境执行（Wave 1：Windows `R-lib-vc` / `vc-python`、WSL2 `vc-envs/regvelo` / `vc-envs/celloracle-mb`；Wave 2：Windows `vc-w2-torch`、WSL2 `vc-envs/scgen` / `vc-envs/cellflow` / `vc-envs/state`），严禁在仅 15.75 GB 内存的本机硬跑！
- **其余未实测目录条目**（如 `Tahoe-x1`、`scPRINT-2`、`C2S-Scale`、`AlphaGenome` 等，具体版本规格、许可与访问条件以 [[concepts/virtual-cell-frontier-radar|32 项选型目录]] 为准）：在选型页记录本地核验状态，须区分官方推荐或示例配置与实际设备实测（`big-ram` 实测单卡 12 GB VRAM，上述条目尚未在本机或 `big-ram` 测得显存峰值，不能宣称均超 12 GB 或硬件不可运行）。后续若经实测或官方配置核验确需更高显存或特定访问环境，再按需经 `google-colab-cli` 或外部算力开展，严禁手搓简化脚本冒充原模型。

## 科学红线摘要

1. **零空壳实测**：所有标为已验证的方法必须运行真实原生包，保留独立生产默认参数（与小测试参数解耦）、`params_used` 收据与 8 项负面反例自测矩阵。
2. **去系统偏移强制对照**：评估扰动转录组预测模型时，必须报告 `Systema` 坐标系与 `ctrl_mean`/`pert_mean`/`linear_additive` 简单基线，防止“所有模型预测趋同于平均扰动效应”造成的虚高 `Pearson r`。
3. **野生型 KO 边界**：`scTenifoldKnk` 与 `GenKI` 仅依赖野生型网络结构变化排序候选靶点，结果属于机制假设而非实验确认的上下调 fold change。

## 备注

<!-- user:start -->
<!-- user:end -->
