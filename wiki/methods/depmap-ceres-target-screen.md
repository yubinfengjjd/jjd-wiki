---
type: method
id: depmap-ceres-target-screen
title: DepMap CERES 依赖性与临床表达联合靶点筛选
status: ready
tags:
- computational-drug-design
- network-pharmacology
data_domains:
- drug-design
inputs: []
outputs: []
render_bridges: []
source:
  kind: written
license: none
cite:
- Tsherniak A, et al. Defining a cancer dependency map. Cell, 2017.
- Meyers RM, et al. Computational correction of copy number effect improves specificity
  of CRISPR-Cas9 essentiality screens in cancer cells. Nature Genetics, 2017.
favorite: false
method_kind: analysis
purposes:
- 靶点发现与药敏重定位
summary: 联合临床肿瘤表达-表型相关性与 DepMap 细胞系 CERES 基因依赖-表型相关性，交叉可成药基因清单筛选候选治疗靶点；输出双侧 Pearson
  p 值、BH FDR、有效样本/基因计数与体外依赖性边界说明。
data_contract:
  input: 基因×样本临床肿瘤表达矩阵及样本表型分数、基因×细胞系 DepMap CERES 矩阵及细胞系表型分数、非空可成药基因清单。
  output: 同时满足严格 expr_r > expr_r_min、ceres_r < ceres_r_max 与 raw_p 或 FDR 显著性阈值的候选靶点表
    target_screen.tsv；params_used.json 记录 p_mode、输入/有效样本数与输入/有效可成药基因数。
keywords:
- DepMap
- CERES
- CRISPR dependency
- druggable target
- Pearson correlation
- BH FDR
- target discovery
implementations:
- id: depmap-ceres-target-screen
  title: Python DepMap CERES 与临床表达联合靶点筛选
  impl_tier: default
  language: Python
  modality: bulk expression plus cell-line dependency matrix
  source_paper: 2025-sun-hcc-cacnb1
  entrypoint: code/depmap_ceres_target_screen.py:run_depmap_ceres_target_screen
  dependencies:
  - numpy
  - pandas
  - scipy
  verification: verification/depmap-ceres-target-screen.json
figure_relations: []
next_steps:
- direction: 候选靶点结构准备与分子对接
  when: 候选靶点具备可靠蛋白结构和明确配体/口袋依据
  analysis_templates:
  - methods/protein-ligand-docking
  intermediate_interface: protein-structure-pocket
  viz_templates: []
---
# DepMap CERES 依赖性与临床表达联合靶点筛选

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Tsherniak A, et al. Defining a cancer dependency map. Cell, 2017.；Meyers RM, et al. Computational correction of copy number effect improves specificity of CRISPR-Cas9 essentiality screens in cancer cells. Nature Genetics, 2017.
- 标签：computational-drug-design、network-pharmacology
- 分析用途：靶点发现与药敏重定位
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/depmap-ceres-target-screen/code/depmap_ceres_target_screen.py](/files/wiki/methods/depmap-ceres-target-screen/code/depmap_ceres_target_screen.py)
- 下一步分析导航（Step N → Step N+1）：
  - **候选靶点结构准备与分子对接**（触发条件：候选靶点具备可靠蛋白结构和明确配体/口袋依据；中间表：protein-structure-pocket；分析模版：methods/protein-ligand-docking；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

把临床队列中“高表达是否伴随目标表型/风险评分”与 DepMap 细胞系中“基因依赖性是否伴随同一表型”结合起来，交叉可成药基因清单，优先筛选既有临床表达相关性又有体外功能依赖证据的候选治疗靶点。

## 适用

- 临床肿瘤表达矩阵与表型评分有至少 5 个按样本 ID 精确对齐的重叠样本。
- DepMap CERES 矩阵与细胞系表型评分有至少 5 个按样本/细胞系 ID 精确对齐的重叠细胞系。
- 有可复现来源的非空可成药基因清单（如 DGIdb、ChEMBL、DrugBank、Open Targets 的交叉集）。

## 不适用

- 把 DepMap 细胞系依赖性直接解释为体内安全性、治疗窗或临床疗效。
- 样本 ID 不能精确对齐、重叠样本少于 5 个，或表型分数零方差。
- 用相关性筛选替代因果验证、结构验证或实验验证。

## 输入

表达矩阵和 CERES 矩阵均以基因为行、样本/细胞系为列；若存在 `gene` 列则以该列为行键。表型分数为 pandas Series 或以样本 ID 为键的字典。所有矩阵值和分数必须为数值。

## 怎么做

1. 分别按样本 ID 交集对齐临床表达-表型与 DepMap CERES-表型；无交集或重叠少于 5 个直接报错。
2. 检查表型分数非缺失、非无穷且非零方差。
3. 对每个同时存在于两类矩阵且在可成药清单中的基因，计算 Pearson r、双侧 p 值，并分别在临床侧与 DepMap 侧做 Benjamini-Hochberg FDR 校正。
4. 严格保留 `tumor_pearson_r > expr_r_min`、`depmap_pearson_r < ceres_r_max` 的基因；`p_mode="raw_p"` 默认要求两侧原始 p 均 `< p_max`，`p_mode="fdr"` 要求两侧 BH FDR 均 `< p_max`，边界等值一律不通过。
5. 写出 `target_screen.tsv` 与 `params_used.json`，并在结果列和参数收据中写入体外细胞系依赖性边界说明。

## 代码

入口为 `code/depmap_ceres_target_screen.py:run_depmap_ceres_target_screen`。

## 输出

`target_screen.tsv` 只包含通过双侧相关性和 FDR 阈值的候选靶点；无可成药交集或无通过阈值的基因时仍写出带表头的空表和有效计数收据，不产生假阳性。

## 参数

- `expr_r_min`：临床表达-表型 Pearson r 下限，默认 0.5。
- `ceres_r_max`：DepMap CERES-表型 Pearson r 上限，默认 -0.5。
- `p_max`：显著性上限，默认 0.05；`p_mode` 默认为 `raw_p`，也可设为 `fdr`，两种模式都始终计算并报告全基因 BH FDR。

## 上一步 / 下一步

上一步：准备临床表达矩阵、DepMap CERES 矩阵、表型分数与可成药基因清单。下一步：对优先靶点开展实验验证或在结构证据充分时进入 `protein-structure-pocket` 与分子对接。

## 知识关联检查

本 draft 明确区分临床表达相关性与体外 CRISPR 依赖性证据；CERES 分数更负代表细胞系增殖依赖性更强，但这不是体内治疗窗或患者获益证据。

## 使用记录

<!-- user:start -->
<!-- user:end -->
