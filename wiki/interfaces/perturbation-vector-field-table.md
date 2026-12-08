---
type: interface
slug: perturbation-vector-field-table
title: 扰动流场与细胞命运偏移表
columns:
  cell_id:
    type: str
    description: 单细胞唯一条码或观测索引标识
    required: true
  perturbation:
    type: str
    description: 扰动条件标签（如 TF 敲除名、WT 或 Control）
    required: true
  cell_type:
    type: str
    description: 细胞类型或分化状态注释
    required: true
  embed_1:
    type: float
    description: 二维低维嵌入第一坐标（如 UMAP_1 或 ForceAtlas2_1）
    required: true
  embed_2:
    type: float
    description: 二维低维嵌入第二坐标（如 UMAP_2 或 ForceAtlas2_2）
    required: true
  delta_1:
    type: float
    description: 虚拟扰动诱导的二维流场位移向量 X 分量（δx）
    required: true
  delta_2:
    type: float
    description: 虚拟扰动诱导的二维流场位移向量 Y 分量（δy）
    required: true
  pseudotime:
    type: float
    description: 野生型参考拟时序值（用于与扰动流场做内积评估分化阻滞或加速）
    required: false
  inner_product:
    type: float
    description: 扰动流场与参考发育梯度内积（Perturbation Score：正值示促进分化，负值示阻滞或逆转）
    required: false
  fate_prob_delta:
    type: float
    description: 扰动后细胞命运/动力学偏移标量：允许 CellRank 终末命运吸收概率变化（cellrank_absorption_prob_delta）或
      RegVelo 潜时间偏移（latent_time_shift_ko_minus_wt），须在 params_used.fate_metric 中显式声明
    required: false
  method_id:
    type: str
    description: 产出该表的虚拟细胞方法或实现分支标识
    required: false
---
# 扰动流场与细胞命运偏移表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| cell_id | str | 必需 | 单细胞唯一条码或观测索引标识 |
| perturbation | str | 必需 | 扰动条件标签（如 TF 敲除名、WT 或 Control） |
| cell_type | str | 必需 | 细胞类型或分化状态注释 |
| embed_1 | float | 必需 | 二维低维嵌入第一坐标（如 UMAP_1 或 ForceAtlas2_1） |
| embed_2 | float | 必需 | 二维低维嵌入第二坐标（如 UMAP_2 或 ForceAtlas2_2） |
| delta_1 | float | 必需 | 虚拟扰动诱导的二维流场位移向量 X 分量（δx） |
| delta_2 | float | 必需 | 虚拟扰动诱导的二维流场位移向量 Y 分量（δy） |
| pseudotime | float | 可选 | 野生型参考拟时序值（用于与扰动流场做内积评估分化阻滞或加速） |
| inner_product | float | 可选 | 扰动流场与参考发育梯度内积（Perturbation Score：正值示促进分化，负值示阻滞或逆转） |
| fate_prob_delta | float | 可选 | 扰动后细胞命运/动力学偏移标量：允许 CellRank 终末命运吸收概率变化（cellrank_absorption_prob_delta）或 RegVelo 潜时间偏移（latent_time_shift_ko_minus_wt），须在 params_used.fate_metric 中显式声明 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

- 产出方法：[[methods/celloracle-tf-knockout|转录因子虚拟敲除信号传播流场（CellOracle）]] · [[methods/regvelo-grn-knockout|剪接动力学与调控网络联合虚拟敲除（RegVelo）]] · [[methods/squidiff-diffusion-trajectory|条件扩散潜空间单细胞轨迹插值与流场偏移（Squidiff）]]
- 读取方法：无
- 使用的模板：[[templates/perturbation-fate-vector-triptych|虚拟扰动发育流场与内积命运偏移三联图]]
<!-- facts:end -->

## 含义

一行代表单个细胞（`cell_id`）在特定虚拟扰动（`perturbation`，如 TF 敲除或调控权重清零）下，于共享二维嵌入坐标系（`embed_1`, `embed_2`）中产生的状态转移向量（`delta_1`, `delta_2`）及可选的命运偏移标量（`inner_product` 与 `fate_prob_delta`）。该接口统一承接 `CellOracle`（静态 GRN 信号传播 + 转移概率矩阵投影）与 `RegVelo`（剪接动力学 ODE + 先验 GRN 敲除流场），供下游扰动流线图与内积热图模板直接渲染。与 `rna-velocity-embedding-table` 的区别在于：后者描述野生型内源 RNA 剪接速度场，而本接口强制绑定显式 `perturbation` 字段及扰动前后状态偏移量（`inner_product` / `fate_prob_delta`）。

<!-- user:start -->
<!-- user:end -->
