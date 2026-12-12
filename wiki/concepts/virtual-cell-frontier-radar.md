---
type: concept
id: virtual-cell-frontier-radar
title: 虚拟细胞前沿方法全景雷达与算力选型指南（2026）
data_domains:
- virtual-cell
- single-cell
tags:
- single-cell
- machine-learning
- multi-omics
keywords:
- virtual cell
- perturbation prediction
- in silico knockout
- scTenifoldKnk
- CellOracle
- RegVelo
- GEARS
- GenKI
- Systema
- cell-eval
- scPerturBench
- STATE
- PerturbNet
- CellFlow
- Squidiff
- scGPT
- Tahoe-100M
- AlphaGenome
summary: 收录 2026 年虚拟细胞（Virtual Cell）与计算机内扰动预测领域 32 项主流与前沿方法/框架/数据集，按 6 大科学范式、7 套标准中间表接口与 7 套顶刊可视化骨架建立全景选型矩阵，并基于 big-ram（RTX 3080 Ti 12 GB + 256 GB RAM + Windows/WSL2）真实硬件勘察给出诚实可跑性分级。
---
# 虚拟细胞前沿方法全景雷达与算力选型指南（2026）

> **核验范围（2026-12-13）**　Wave 1 和 Wave 2 共 14 项已实测并标为 `ready`，状态仅涵盖对应实现的验证范围。Wave 3 第 15–22 项已核对公开来源和八个现有环境，原生推理与训练均未运行。其余条目按可访问性、硬件和任务类型列出限制。

---

## 一、`big-ram` 算力节点实测基线（2026-12-08）

| 硬件 / 环境维度 | 实测指标（`DESKTOP-TVGMF53`） | 虚拟细胞任务适配意义 |
|---|---|---|
| CPU / 内存 | Intel Xeon Platinum 8171M（26C / 52T）；**254.67 GB DDR4 RAM**（空闲 **224.94 GB**） | 轻松承载全基因组 GRN 构建、大矩阵张量去噪、多核 CPU 信号传播（`scTenifoldKnk` / `CellOracle`）与多模态数据预处理 |
| GPU / 驱动 / CUDA | **NVIDIA GeForce RTX 3080 Ti（12,288 MiB VRAM**，空闲 11,141 MiB）；Driver 560.94；**CUDA 12.6** | 足以流畅运行中小规模 PyTorch/PyG/ODE/Flow/Diffusion 虚拟细胞训练与 10M–100M 级基础模型微调/推理（FP16/BF16）；**硬天花板为 12 GB VRAM**（>= 1B–27B 模型全参/推理受限） |
| 磁盘空间 | 数据盘空闲 **648.5 GB**；系统盘空闲 **261.7 GB** | 足以存放隔离 Conda/R 环境与中小规模权重；亿级细胞全量原始语料（如 Tahoe-100M 全集）需按需切片 |
| 双系统能力 | 原生 Windows + **R 4.5.0（含 Rtools 4.5）** + Conda/uv；同时 **WSL2 Ubuntu 2 运行中且已直通 RTX 3080 Ti CUDA** | 既支持原生 Windows R/Python 隔离环境，又为依赖 Unix 工具链（如 `velocyto`/`gimmemotifs`/Linux `scvi-tools`）的开源包提供同机 WSL2 GPU 实装通道 |
| 隔离虚拟环境策略 | Wave 1：Windows `R-lib-vc`（`scTenifoldKnk 2.0.0`）、`vc-python`（`cell-gears 0.1.2` + `GenKI`）、WSL2 `vc-envs/regvelo`（`regvelo 1.0.0` CUDA）、`vc-envs/celloracle-mb`（`celloracle 0.20.0`）；Wave 2：Windows `vc-w2-torch`（`torch 2.6.0+cu124` + `PyG 2.8.1` + `RDKit 2026.9.2` + `celcomen 0.0.2` + `Squidiff 1.0.8` + `PRnet` + `dbDiffusion`）、WSL2 `vc-envs/scgen`（`scgen 2.1.1` + `PerturbNet 0.0.3` + `scvi-tools 1.1.2` CUDA）、WSL2 `vc-envs/cellflow`（`cellflow-tools 0.0.11.dev0` + `jax 0.12.1 [cuda:0]` + `ott-jax 0.6.0`）、WSL2 `vc-envs/state`（`arc-state 0.11.3` + `torch 2.9.1+cu126` + `geomloss 0.3.1` CUDA） | 绝不污染既有 `R-lib`、旧版 R 4.3.1 或 Wave 1 已验证环境；严禁降级回 15.75 GB 本机硬跑 |

---

## 二、虚拟细胞 6 大范式 × 7 大标准接口 × 7 套可视化骨架映射

| 范式维度 | 核心科学问题 | 标准中间表接口（`wiki/interfaces/`） | 对应顶刊可视化骨架（供 `Viz-Director` 配套） | Wave 1 首批核心方法 |
|---|---|---|---|---|
| 1. 野生型网络虚拟敲除（零扰动数据） | 仅有野生型 scRNA-seq，预测敲除靶基因后受重塑的下游基因排序与子网 | `virtual-ko-gene-rank-table` | **骨架 1**：虚拟敲除显著基因排名棒棒糖 + 受扰动 GRN 子网 / 通路富集组合图 | `scTenifoldKnk`（R）、`GenKI`（PyG） |
| 2. 调控网络流场与分化命运偏移 | 虚拟敲除关键 TF 后，细胞在发育流形上的转移方向是阻滞、逆转还是改道？ | `perturbation-vector-field-table` | **骨架 2**：二维扰动流场流线图 + 发育梯度内积（Perturbation Score）与命运概率偏移图 | `CellOracle`（CPU/GRN）、`RegVelo`（ODE+GRN） |
| 3. 单/组合扰动转录组响应与 GI 协同 | 给定部分 Perturb-seq / 药物扰动数据，外推未见基因、双基因组合协同（GI）或新细胞背景下的表达变化 | `perturbation-response-profile-table` | **骨架 3**：预测 vs 实测 Δ 表达散点/基因热图 + 双基因遗传互作（GI）协同/拮抗象限图 | `GEARS`（PyG） |
| 4. 跨模态翻译与顺式调控解码 | 从染色质开放（ATAC）或 DNA 序列预测转录组，或 RNA→蛋白单细胞跨模态映射 | `cross-modal-translation-table` | **骨架 4**：跨模态特征预测相关性分布 + 顺式元件/靶点扰动效应轨图 | Wave 3（`GET Foundation`、`scTranslator`） |
| 5. 空间微环境反事实扰动与通讯重塑 | 在组织切片上敲除特定配体或耗竭某类微环境细胞后，邻域空间表达与通讯如何重塑？ | `spatial-perturbation-comm-table` | **骨架 5**：空间切片基线 vs 反事实扰动 Δ 热点对照图 + 细胞间通讯重塑网络 | Wave 2 已实测（`Celcomen`）；`Nicheformer` 与 `PULSAR` 的表征不能直接提供通讯变化量 |
| 6. 细胞形态学图像虚拟扰动 | 预测小分子或基因敲除后的高内涵显微形态变化（Cell Painting） | `morphology-perturbation-table` | **骨架 6**：形态学特征偏移雷达/哑铃图 + 生成分布保真度（FID/余弦相似度）对比图 | Wave 3 候选 `IMPA`，需配对图像及特征提取。第 22 项所查同名模型不适用 |
| 7. 严苛去偏移基准评测与基线防线 | 复杂虚拟细胞模型是否真正跑赢均值/线性基线？是否被系统性非特异扰动偏移误导？ | `perturbation-benchmark-score-table` | **骨架 7**：`Systema` 去偏移前后对比哑铃图 + 多模型 × 6 指标基准热图/排名条图（强制标出均值与线性基线红线） | `perturbation-benchmark-eval`（`Systema` + `cell-eval` + `scPerturBench` + 线性基线） |

---

## 三、全量 32 项前沿方法全景选型雷达表（2026-04 20 讲 + 2026-05..12 前沿更新）

### A. Wave 1 首批核心（6 项：`big-ram` 优先全量实跑入库）

| # | 方法名 | 发表 / 来源 | 核心原理与算法骨架 | 输入数据前提 | 输出标准接口 | 硬件 / OS 门槛 | 当前状态 |
|---|---|---|---|---|---|---|---|
| 1 | **scTenifoldKnk** | Osorio et al., *Patterns* 2022 (`cailab-tamu/scTenifoldKnk`) | 野生型单细胞 PCNet 主成分回归构网 → CANDECOMP/PARAFAC 张量去噪 → 虚拟清零靶基因出边 → 拉普拉斯流形对齐 + Box-Cox χ² 检验 | **仅需野生型 scRNA-seq 计数矩阵**（零扰动训练数据） | `virtual-ko-gene-rank-table` | CPU + R 4.5.0（`big-ram` 原生 R 隔离库 `R-lib-vc`） | **Wave 1 实测入库** |
| 2 | **CellOracle** | Kamimoto et al., *Nature* 2023 (`morris-lab/CellOracle`) | 基础 GRN（先验/ATAC motif）结合单细胞表达拟合细胞群特异 Ridge/Bagging GRN → TF 置零线性信号多步传播 → 转移概率矩阵投影至 2D 流场与发育梯度内积 | scRNA-seq + 2D 嵌入 + 细胞群注释 + 基础 GRN（或 scATAC-seq） | `perturbation-vector-field-table` | CPU（256 GB RAM 轻松胜任）；Windows/WSL2 隔离环境 | **Wave 1 实测入库** |
| 3 | **RegVelo** | Wang / Theis lab, *Cell* 2026 (`theislab/regvelo`) | 剪接动力学（spliced/unspliced）ODE 与先验 TF-target GRN 耦合（VAE + Neural ODE）→ 虚拟清零调控权重预测细胞速度场与潜时间/命运偏移（`fate_prob_delta` 支持 `CellRank` 吸收概率变化或 `latent_time_shift_ko_minus_wt`，由 `params_used.fate_metric` 显式声明） | 含 `spliced`/`unspliced` layers 的 AnnData + 先验 GRN 矩阵 | `perturbation-vector-field-table` | GPU CUDA（`big-ram` RTX 3080 Ti 12 GB 可跑） | **Wave 1 实测入库** |
| 4 | **GEARS** | Roohani et al., *Nat Biotechnol* 2024 (`snap-stanford/GEARS`) | 基因共表达图 + Gene Ontology (GO) 生物学知识双图 GNN，跨基因与跨扰动消息传递，外推未见单基因及双基因组合扰动表达与遗传互作（GI）协同 | Perturb-seq 单/组合扰动 AnnData（含 `ctrl` 与 `condition` 列） | `perturbation-response-profile-table` | GPU CUDA + PyTorch Geometric（`big-ram` RTX 3080 Ti 12 GB 可跑） | **Wave 1 实测入库** |
| 5 | **GenKI** | Yang et al., *Nucleic Acids Research* 2023 (`cailab-tamu/GenKI`) | 基于野生型 scRNA-seq 共表达/调控图训练变分图自编码器（VGAE），虚拟移除靶基因节点边后比较 WT vs KO 潜空间高斯分布 KL/L2 偏移与经验零分布检验 | **仅需野生型 scRNA-seq 矩阵**（无需扰动训练数据） | `virtual-ko-gene-rank-table` | GPU CUDA + PyG（`big-ram` RTX 3080 Ti 12 GB 可跑） | **Wave 1 实测入库** |
| 6 | **perturbation-benchmark-eval** | `Systema` (*Nat Biotechnol* 2025) + `cell-eval-aligned` PDS/DE-F1 重实现 + `scPerturBench` | 双坐标系评估（`ctrl_mean` vs `Systema` 全扰动质心 `perturbation centroid`）+ 6 维指标（Pearson Δ、Top20 DE MSE/方向一致率、E-distance/MMD、PDS 辨别度、DE F1）+ 强制 `ctrl_mean`/留一法 `pert_mean`/`linear_additive` 基线红线 | 观测与预测扰动表达矩阵（多扰动 + 对照组） | `perturbation-benchmark-score-table` | CPU / GPU 均可（纯数值向量化 + 分布核计算） | **Wave 1 实测入库** |

### B. Wave 2 已实测（#7–#14）与 Wave 3 排期清单（#15–#22，共 16 项）

| # | 方法名 | 科学范式 | 核心原理 | `big-ram` 可跑性分级 | 关键依赖与风险提示 | 对应接口 | 当前状态 |
|---|---|---|---|---|---|---|---|
| 7 | **scGen** | 单/跨细胞扰动外推 | VAE 潜空间向量算术（`z_pred = z_ctrl + δ_pert`）跨细胞类型预测扰动响应（`theislab/scgen`） | **Wave 2 实测通过（WSL2 CUDA，`scgen 2.1.1` + `scvi-tools 1.1.2`）** | 严格留出目标细胞类型防泄漏；WSL2 `vc-envs/scgen` 隔离环境 | `perturbation-response-profile-table` | **Wave 2 实测入库**（`methods/scgen-perturbation-extrapolation`） |
| 8 | **PerturbNet** | 化学/遗传条件生成 | cINN 可逆神经网络（`ConditionalFlatCouplingFlow` + `NLL`）耦合 RDKit 化学结构指纹与 `scVI` 潜空间生成未见药物响应分布（`welch-lab/PerturbNet`） | **Wave 2 实测通过（WSL2 CUDA，`PerturbNet 0.0.3` + `scvi-tools 1.1.2` + `RDKit`）** | 使用现代 PyTorch `scvi-tools` + 原生 cINN 栈（绕开上游废弃的 Py3.7/TF 1.15 `data_vae`） | `perturbation-response-profile-table` | **Wave 2 实测入库**（`methods/perturbnet-cinn-perturbation`） |
| 9 | **PRnet** | 化学扰动响应预测 | 编码器-扰动适配-解码器网络（PGM），融合 RDKit Morgan FCFP4 剂量加权指纹与配对对照细胞上下文预测未见化合物响应（`Perturbation-Response-Prediction/PRnet`） | **Wave 2 实测通过（Windows CUDA，`torch 2.6.0+cu124` + `RDKit 2026.9.2`）** | 需提供 `PRNET_REPO_DIR` 或 `repo_dir`；高斯 NLL 输出均值与方差 | `perturbation-response-profile-table` | **Wave 2 实测入库**（`methods/prnet-chemical-perturbation`） |
| 10 | **STATE（Arc Institute ST / 轻量版）** | 基础模型扰动转移（Arc Institute） | `StateTransitionPerturbationModel` 双向细胞集 Transformer + `geomloss` 能量距离分布 OT 损失（`ArcInstitute/state`） | **Wave 2 实测通过（WSL2 CUDA，`arc-state 0.11.3` + `torch 2.9.1+cu126`，验证峰值显存 `33.33 MB`）** | HF 非门控检查点核验：`ST-HVG-Replogle` 471 MB、`SE-100M` 869 MB、`ST-HVG-Tahoe` 1.07 GB 均适配 12 GB VRAM；`SE-600M` 全训需 >12 GB | `perturbation-response-profile-table` | **Wave 2 实测入库**（`methods/state-transition-perturbation`） |
| 11 | **CellFlow** | 流匹配扰动分布生成 | 最优传输流匹配（OTFM / `ott-jax`）在训练集 PCA 空间将对照分布连续传输至未见扰动分布（`theislab/CellFlow`） | **Wave 2 实测通过（WSL2 CUDA 12.6，`cellflow-tools 0.0.11.dev0` + `jax 0.12.1 [cuda:0]` + `ott-jax 0.6.0`）** | 依赖 Python 3.12 + Linux/WSL2 `jax[cuda12]`；许可证 `PolyForm-Noncommercial-1.0.0` | `perturbation-response-profile-table` | **Wave 2 实测入库**（`methods/cellflow-ot-perturbation`） |
| 12 | **Squidiff** | 单细胞扩散轨迹插值 | 语义编码器条件扩散模型与 DDIM 采样在潜空间连续插值分化与扰动轨迹并投影至二维流场（`siyuh/Squidiff`） | **Wave 2 实测通过（Windows CUDA，`Squidiff 1.0.8` + `torch 2.6.0+cu124`）** | 共享初始噪声下对比基线与 `z_mod` 生成流场偏移 | `perturbation-vector-field-table` | **Wave 2 实测入库**（`methods/squidiff-diffusion-trajectory`） |
| 13 | **dbDiffusion** | 无分类器引导扩散与去偏 | 潜空间 VAE + 无分类器引导（CFG）高斯扩散 U-Net（`Cell_Unet_classifier_free`）+ 训练集预测赋能推理（PPI）去偏校正（`ergan-shang/dbDiffusion`，*PNAS*） | **Wave 2 实测通过（Windows CUDA，`torch 2.6.0+cu124` + `einops 0.8.2`）** | 需 `DBDIFFUSION_REPO_DIR` 或 `repo_dir`；PPI 偏差校正严格仅用训练集扰动防泄漏 | `perturbation-response-profile-table` | **Wave 2 实测入库**（`methods/dbdiffusion-cfg-perturbation`） |
| 14 | **Celcomen** | 空间微环境因果扰动 | 因果空间图神经网络（`GCNConv` 细胞间 `g2g` + `Linear` 细胞内 `g2g_intra` + 平均场配分函数 MFT）与 `simcomen` 局部空间反事实敲除（`Teichlab/celcomen`） | **Wave 2 实测通过（Windows CUDA，`celcomen 0.0.2` + `PyG 2.8.1` + `torch 2.6.0+cu124`）** | 已产出 100-Spot 3 生态位 × 4 配受体对真实样例 `spatial-perturbation-comm-table.csv` 供骨架 5 联调 | `spatial-perturbation-comm-table` | **Wave 2 实测入库**（`methods/celcomen-spatial-counterfactual`） |
| 15 | **scGPT** | 单细胞预训练基础模型 | 生成式预训练 Transformer；官方原生能力是表达重建、细胞/基因嵌入与下游微调，预训练嵌入本身不能被解释为扰动响应 | **Tier C（本轮未实测，许可链与依赖环境未闭合）** | 代码 MIT；HF whole-human 权重无独立 license 元数据；在现有 `big-ram` 环境中未找到满足版本要求的 `cell-gears`、`scib`、`orbax` 和 `scvi-tools` 组合，`flash-attn` 仅为可选加速 | `perturbation-response-profile-table`（仅扰动微调后候选；表征本身不直连） | `待实测（权重许可/依赖未闭合）` |
| 16 | **GET Foundation** | 跨模态染色质→转录组 | General Expression Transformer，由染色质可及性/序列调控上下文预测细胞类型特异表达，并可做顺式调控元件扰动分析；不是 RNA→蛋白翻译器 | **Tier C（访问与许可阻塞，本轮未实测）** | 代码声明 CC BY-NC 4.0；教程数据 CC-BY-4.0 不能外推为权重授权；权重/演示桶为 Requester-Pays 且匿名访问 403，另有公开 checkpoint 请求 issue 未关闭 | `cross-modal-translation-table`（ATAC/调控序列→RNA 候选） | `待实测（checkpoint 访问/许可/依赖阻塞）` |
| 17 | **scPRINT** | 大规模预训练去噪与 GRN | 50M 细胞预训练基础模型；官方原生任务是表达去噪、细胞嵌入/标签预测与基因网络推断，网络边或注意力权重不等于基因敲除效应排序 | **Tier C（接口不匹配且依赖未闭合，本轮未实测）** | 论文链接的实现为 `cantinilab/scPRINT`，其 `LICENSE` 文件为 GPL-3.0 但 `pyproject` 又声明 MIT（许可元数据冲突）；HF 权重为 Apache-2.0；`torch==2.2.0`、`lamindb`、`scDataLoader`、`GRnnData`、`BenGRN` 等精确栈在现有环境中缺失 | `virtual-ko-gene-rank-table`（不可直连；需独立的敲除效应估计和验证） | `待实测（接口不匹配/依赖未闭合）` |
| 18 | **scTranslator** | 跨模态 RNA→蛋白翻译 | 预训练生成式 Transformer 将单细胞转录组翻译为蛋白丰度，理论上最接近配对 RNA→protein 跨模态接口 | **Tier C（许可与旧依赖阻塞，本轮未实测）** | GitHub 无机器可检测许可证，license issue 仍开放；README 指向 Google Drive 权重但未澄清再分发/使用条款；要求 Python 3.8 + PyTorch 1.12 + `local-attention` 旧栈，现有环境未闭合 | `cross-modal-translation-table` | `待实测（许可/旧依赖未闭合）` |
| 19 | **Nicheformer** | 空间转录组基础模型 | 在解离与空间细胞语料上预训练的 Transformer，输出细胞/niche 表征与空间上下文信息；不直接输出扰动后空间表达或配受体通讯变化 | **Tier C（接口不匹配且依赖未闭合，本轮未实测）** | 代码 BSD-3-Clause、HF 权重 MIT 但需 `trust_remote_code` 安全审查；`pyensembl==2.3.13`、Merlin、`dask-cuda`、固定 `numpy==1.26.4/pandas==1.5.3` 等依赖在现有环境未闭合 | `spatial-perturbation-comm-table`（不直连；需另配扰动/通讯测量头） | `待实测（接口不匹配/依赖未闭合）` |
| 20 | **PULSAR** | 外周免疫多尺度基础模型 | 基因→细胞→供体层级表征学习，面向 PBMC/外周免疫表型；其扰动模块是 PBMC/细胞因子语境，不是空间微环境反事实通讯模型 | **Tier C（Python/依赖/接口均未闭合，本轮未实测）** | 代码与 HF 权重 MIT；`pyproject` 要求 Python `>=3.13`、`torch>=2.8`、`transformers>=4.57`、`scanpy>=1.11.4`、`datasets/duckdb`，现有 `big-ram` 环境为 Python 3.10/3.12 且依赖组合不完整 | `spatial-perturbation-comm-table`（不直连；PBMC 表征需另行定义空间任务） | `待实测（Python/依赖/接口不匹配）` |
| 21 | **IMPA** | 细胞形态学图像扰动 | 自编码器 + GAN 风格迁移预测 Cell Painting 图像在化学/遗传扰动下的形态变化；科学评估必须基于真实图像批、匹配对照、统一特征提取与分布级指标 | **Tier C（许可链、旧依赖与真实图像输入未闭合，本轮未实测）** | GitHub 无机器可检测许可证；Zenodo 代码快照与数据/权重记录为 CC-BY-4.0，但需逐项区分；`torch==2.1.0`、PL 2.1、`sacred`、`POT`、Hydra 等旧栈在现有环境未闭合 | `morphology-perturbation-table`（仅真实图像、匹配对照与分布指标齐备后候选） | `待实测（许可链/依赖/真实图像输入未闭合）` |
| 22 | **GENESIS** | 原形态候选来源未确认 | 旧条目未注明论文或项目。另查到 Conci 等（2026 预印本）的同名模型，预测单细胞转录响应分布，现有证据不支持将其用于形态图 | **Tier C（原候选身份待澄清，本轮未实测）** | 仅就同名模型而言，代码 MIT。HF 权重 gated auto，Tahoe/PBMC 分别为 CC-BY-4.0/CC-BY-NC-4.0 混合许可，不能在无登录/未授权条件下获取。精确栈含 `torch==2.7.1+cu128`、`scdataset` 等，现有环境未闭合 | 暂不绑定接口 | `待实测（原候选来源未确认，同名模型权重受限）` |

#### Wave 3 官方来源与运行条件（2026-12-13）

本轮核对公开资料与八个现有环境，未安装新包、登录或申请受控权重。未找到满足完整官方依赖组合的环境。精简推理路径及显存峰值均待验证，不能据此断定 12 GB GPU 无法运行。两份模拟表只用于检查列结构和排版。

**图型与硬件依据**　以下均为候选用途，未测最低显存。第 15 项官方支持 CPU 或 GPU，可画嵌入投影。第 16 项需核实 PyTorch 环境和匹配的表达观测，可画跨模态散点图。第 17 项可核查 CPU 路径，输出适合网络图。第 18 项官方展示 CPU 与 16 GB GPU 示例，可画配对蛋白相关分布，示例配置不能视作最低要求。第 19、20 项分别适合空间表征图和供体投影图，需另测批大小与内存。第 21 项适合配对形态特征哑铃图，显存与图像尺寸和批量有关。第 22 项同名候选的官方推理需要 CUDA，可画 RNA 表达分布。

| # | 官方来源与版本核验 | 许可/访问核验 | 本轮接口与依赖结论 |
|---|---|---|---|
| 15 | `bowang-lab/scGPT` @ `cebd6fae655b9c585a4807daa3ac31bb764f06b4`；*Nature Methods* 2024，DOI `10.1038/s41592-024-02201-0`；HF `wanglab/scGPT-human` @ `a24c237737a40f3720f75abb555489e9fe753be6` | 代码 MIT；HF 权重页无 license metadata，不能将代码许可自动外推为权重许可 | 未找到满足版本要求的 `cell-gears`、`scib`、`orbax` 和 `scvi-tools` 组合；零样本嵌入不等于扰动预测 |
| 16 | `GET-Foundation/get_model` @ `fb05735325350d83c104b5020e50b8ae8ebf13cb`；*Nature* 2025，DOI `10.1038/s41586-024-08391-z` | 代码声明 CC BY-NC 4.0；Zenodo 教程数据为 CC-BY-4.0，但不证明权重授权；S3 Requester-Pays 匿名 403 | Git 依赖 `gcell/minlora/pyranges` 与 tutorial 系统工具未闭合；checkpoint 不可匿名核验 |
| 17 | 论文 DOI `10.1038/s41467-025-58699-1` 指向 `cantinilab/scPRINT` @ `e7c60766cbff58bb7280a1c8fe4b7461b1af1911`；`ONERAI/scPRINT` 是旧 fork | `LICENSE` 文件为 GPL-3.0 但 `pyproject` 声明 MIT，代码许可元数据冲突；HF `jkobject/scPRINT` 权重 Apache-2.0，代码/权重许可须分开记录 | `torch==2.2.0`、`lamindb`、`scDataLoader`、`GRnnData`、`BenGRN` 等未在现有环境闭合；GRN 边不是 KO 排序 |
| 18 | `TencentAILabHealthcare/scTranslator` @ `c2187015a6f1856d13bed0cf47c2451b99483988`；*Nature Biomedical Engineering*，DOI `10.1038/s41551-025-01528-z` | GitHub 无机器可检测许可证；license issue 开放；Google Drive 权重使用/再分发条款不清 | 理论接口最贴近 RNA→protein paired translation，但 Python 3.8/Torch 1.12/`local-attention` 旧栈未闭合 |
| 19 | `theislab/nicheformer` @ `485cadbc5caa15119adfd54228f8a8af835fcabc`；*Nature Methods* 2025，DOI `10.1038/s41592-025-02814-z`；HF `theislab/Nicheformer` @ `0ba4ba162f9ad3d6c8b713761954c31be2fa69ed` | 代码 BSD-3-Clause；HF 权重 MIT；自定义 remote code 执行前必须人工审查 | 输出不是扰动/通讯 Δ；`pyensembl`、Merlin、`dask-cuda`、固定 numpy/pandas 组合未闭合 |
| 20 | `snap-stanford/PULSAR` @ `7a806fe96221b9d0874661530e94e714879b6b43`；bioRxiv DOI `10.1101/2025.11.24.685470`；HF `KuanP/PULSAR-pbmc`/`aligned` | 代码与 HF 权重 MIT；预印本 CC BY-NC-ND | `requires-python>=3.13` 与现有 Python 3.10/3.12 冲突；模型面向 PBMC 供体表征，不是空间通讯扰动接口 |
| 21 | `theislab/IMPA` @ `13eb82f582268b43ffe5173e75c3ba8b3f42c8d8`；*Nature Communications* 2025，DOI `10.1038/s41467-024-55707-8`；Zenodo `14060881`/`14618599` | GitHub 无机器可检测许可证；Zenodo 记录为 CC-BY-4.0，代码、数据、权重边界需逐项确认 | 需要真实 Cell Painting 图像批、匹配对照与统一形态特征/FID；模拟 `morph.csv` 只能做版式联调，不能证明 IMPA 推理 |
| 22 | 同名研究 [Conci 等，2026 年预印本](https://pubmed.ncbi.nlm.nih.gov/42990453/)，`rickconci/GENESIS` @ `27b29d1876e5b492d5495510d007d4ba077bce26`，bioRxiv DOI `10.64898/2026.10.30.763081`，HF `RConci/GENESIS` | 代码 MIT。HF 权重 gated auto 且 Tahoe/PBMC 许可不同（CC-BY-4.0 / CC-BY-NC-4.0），本轮未请求访问 | 该研究预测单细胞转录响应分布。现有记录无法确认旧版形态候选指向该研究，暂不绑定形态接口 |

### C. 超显存 / 闭源 / 纯数据集 / API / 评测基准框架（10 项：诚实登记 `待实测`，绝不造假空壳）

| # | 名称 | 类型 | 核心原理与定位 | 适用前提与输出 | 不可在 `big-ram` 直接全量实跑的原因 / 硬件门槛 | 诚实状态 |
|---|---|---|---|---|---|---|
| 23 | **Tahoe-100M** | 超大规模单细胞药物扰动数据集 | 1 亿单细胞 × 50 癌细胞系 × 1,100+ 小分子药物（多剂量）Plate-based scRNA-seq 语料（Vevo / Arc） | 药物扰动基础模型预训练与跨细胞系泛化评测真值源 | **纯数据资产**（全量 TB 级存储/带宽），非独立推理算法；可按需切片作为评测数据 | `待实测（纯数据集）` |
| 24 | **Tahoe-x1 (3B)** | 30 亿参数扰动基础模型 | 基于 Tahoe-100M 预训练的 3B 参数虚拟细胞模型，支持药物响应与表型表征 | 超大规模跨细胞系药物扰动推理 | **超出 12 GB 显存**（FP16 仅权重即 ~6 GB，激活与 KV cache 需 `>= 24–80 GB` A100/H100 或量化云端部署） | `待实测（需 >12GB 显存 / A100）` |
| 25 | **scPRINT-2** | 3.5 亿细胞二代预训练大模型 | 扩展至 3.5 亿跨物种/多组织细胞的二代基因调控与扰动基础模型 | 大规模零样本调控网络与扰动推理 | **超出 12 GB 显存**且大模型权重与长上下文推理需多卡或 `>= 40–80 GB` 显存 | `待实测（需 >12GB 显存 / 集群）` |
| 26 | **C2S-Scale (27B)** | 270 亿参数 Cell2Sentence LLM | 将单细胞表达谱转译为排序基因句子（Cell Sentences），在 27B 大语言模型上统一执行细胞生成、注释与扰动问答 | 自然语言-单细胞联合推演与跨任务泛化 | **严重超出 12 GB 显存**（27B 需多张 A100/H100 80 GB 集群或 4-bit `>= 20 GB` VRAM） | `待实测（需 >24–80GB 集群）` |
| 27 | **AlphaGenome (450M / API)** | 1 Mb DNA 序列多模态调控模型（DeepMind） | 百万碱基级序列到多模态基因组轨（RNA/剪接/染色质/接触图）端到端预测与变异效应打分 | 非编码变异与顺式调控元件虚拟突变效应评估 | **API / 受限权重服务**（需 DeepMind API 密钥或云端 TPU/高显存节点，非本地离线开源包） | `待实测（API / 受限访问）` |
| 28 | **Stack** | 闭源/企业级虚拟细胞平台 | 工业级多模态细胞状态叠加建模与虚拟筛选管线 | 企业闭源管线参考 | **闭源 / 无公开可复现本地代码与权重** | `待实测（闭源）` |
| 29 | **CellularAI** | 闭源商业虚拟细胞平台 | 商业化 AI 虚拟细胞研发平台 | 商业合作参考 | **闭源 / 商业平台** | `待实测（闭源）` |
| 30 | **VCBench** | 虚拟细胞统一评测基准框架 | 聚焦虚拟细胞跨任务泛化能力评测的数据集与排行榜规范 | 基准方案设计与指标对齐参考（核心去偏移评测已在 `perturbation-benchmark-eval` 落地） | **基准规范/排行榜体系**（需配合大规模托管基准数据集运行） | `待实测（基准框架）` |
| 31 | **SubcellPert** | 亚细胞级蛋白/形态扰动前沿模型 | 面向亚细胞定位与显微形态的细粒度扰动建模 | 亚细胞影像扰动研究 | **需高显存图像骨干与大规模亚细胞标注库**，暂待公开稳定包与显存评估 | `待实测（前沿/高显存）` |
| 32 | **CellCompass** | 大规模细胞状态导航/扰动框架 | 面向跨组织多模态细胞状态导航的前沿框架 | 跨组织状态映射参考 | **开源包稳定性与硬件门槛待核验** | `待实测（待公开稳定包）` |

---

## 四、选型速查决策流（先问数据，再选范式）

1. **我只有野生型 scRNA-seq，没有任何 Perturb-seq / 药物扰动实验数据**：
   - 要排受影响基因清单 → 选 **`scTenifoldKnk`**（R，纯矩阵 PCNet+张量去噪+流形对齐）或 **`GenKI`**（PyG，VGAE 潜空间敲除），产出 `virtual-ko-gene-rank-table`。
   - 要看敲除某 TF 后分化轨迹流向变化 → 选 **`CellOracle`**（常规 scRNA-seq + GRN 信号传播）或 **`RegVelo`**（有 `spliced`/`unspliced` 层时优先，耦合剪接动力学 ODE），产出 `perturbation-vector-field-table`。
2. **我已有部分单基因或药物扰动 scRNA-seq，想外推未见基因、双基因组合协同（GI）、跨细胞类型或小分子药物**：
   - 单/双基因组合与 GI 协同 → 选 **`GEARS`**（Wave 1 已实测），产出 `perturbation-response-profile-table`。
   - 跨细胞类型外推 / 细胞集分布转移 / 最优传输流匹配 / 去偏扩散 → 选 Wave 2 已实测入库的 **`scGen`** / **`STATE`** / **`CellFlow`** / **`dbDiffusion`**；连续潜空间扩散轨迹插值 → 选 **`Squidiff`**（`perturbation-vector-field-table`）。
   - 小分子化合物与剂量梯度外推 → 选 Wave 2 已实测入库的 **`PRnet`**（SMILES FCFP4 + 剂量）或 **`PerturbNet`**（cINN + scVI 分布生成）。
3. **我有空间转录组切片（Visium / Xenium），想做局部微环境反事实敲除与旁分泌通讯重塑**：
   - 选 Wave 2 已实测入库的 **`Celcomen`**（因果空间 GNN + `simcomen`），产出 `spatial-perturbation-comm-table`。
4. **无论用哪个预测模型，发表前必须过基准防线**：
   - 强制运行 **`perturbation-benchmark-eval`**，在 **`Systema` 去系统偏移坐标系**下把你的模型与 **`ctrl_mean` / `pert_mean` / `linear_additive`** 同台比拼 6 维指标，确认真正超越简单基线后再下科学结论！

<!-- user:start -->
<!-- user:end -->
