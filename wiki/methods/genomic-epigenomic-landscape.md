---
type: method
id: genomic-epigenomic-landscape
title: 基因组突变、CNV 与表观遗传图谱
status: ready
tags:
- multi-omics
data_domains:
- genomics-epigenomics
inputs: []
outputs: []
render_bridges: []
source:
  kind: written
license: none
cite:
- 'Mayakonda A, et al. Maftools: efficient and comprehensive analysis of somatic variants
  in cancer. Genome Research, 2018.'
- Mermel CH, et al. GISTIC2.0 facilitates sensitive and confident localization of
  the targets of focal somatic copy-number alteration in human cancers. Genome Biology,
  2011.
- 'Blokzijl F, et al. MutationalPatterns: comprehensive genome-wide analysis of mutational
  processes. Genome Medicine, 2018.'
favorite: false
method_kind: analysis
purposes:
- 变异与表观调控
summary: 涵盖体细胞突变景观（oncoplot / TMB / TiTv / 共现互斥 / COSMIC 突变签名）、拷贝数变异（GISTIC CNV /
  单细胞 infercnvpy TotalCNV）、DNA 甲基化年龄/差异及 ChIP-seq/bigWig 信号轨迹分析；已内置原生 Python `infercnvpy`
  单细胞拷贝数负荷可执行实现。
data_contract:
  input: 体细胞突变 MAF 文件、GISTIC 拷贝数矩阵、甲基化芯片 Beta 矩阵或基因组 bigWig/BED 区间轨及样本分组信息。
  output: 高频突变频率表、TMB 与碱基替换谱、COSMIC 签名权重、显著 CNV 区域/基因变异景观及表观信号曲线数据。
keywords:
- oncoplot
- MAF
- maftools
- TMB
- CNV
- GISTIC
- methylation
- ChIP-seq
- mutational signature
- 基因组变异
- 表观遗传
- infercnvpy
- scanpy
- anndata
- TotalCNV
- 单细胞CNV
- 拷贝数变异
- 基因组不稳定性
- infercnv
figure_relations: []
next_steps:
- direction: 方向 1：高频突变或 CNV 状态驱动的转录组表达差异检验
  when: 识别关键驱动突变基因或拷贝数扩增/缺失后，检验其对下游基因表达或通路活性的顺式/反式影响时
  analysis_templates:
  - methods/differential-expression
  intermediate_interface: deg-result-table
  viz_templates:
  - templates/libra-deltapct-volcano
- direction: 方向 2：肿瘤突变负荷（TMB）/通路突变评分与生存预后建模
  when: 评估高/低 TMB、特定突变签名或通路突变评分对患者临床结局的分层价值时
  analysis_templates:
  - methods/survival-prognosis-analysis
  intermediate_interface: survival-time-event-group
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
- direction: 方向 3：基因组变异景观与免疫微环境浸润耦合分析
  when: 分析高频突变/新抗原负荷或 MSI 状态是否与免疫细胞浸润及免疫逃逸特征相关时
  analysis_templates:
  - methods/immune-infiltration-tme
  - methods/gene-set-scoring
  intermediate_interface: pathway-score-table
  viz_templates: []
implementations:
- id: infercnvpy-totalcnv
  title: 原生 infercnvpy 单细胞拷贝数变异与 TotalCNV 负荷评分
  impl_tier: default
  language: Python
  modality: scRNA-seq
  source_paper: 2026-li-pdac-lmic
  entrypoint: code/infercnvpy_totalcnv.py:run_infercnvpy_totalcnv
  dependencies:
  - anndata
  - infercnvpy
  - numpy
  - pandas
  - scanpy
  - scipy
  verification: verification/infercnvpy-totalcnv.json
---
# 基因组突变、CNV 与表观遗传图谱

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Mayakonda A, et al. Maftools: efficient and comprehensive analysis of somatic variants in cancer. Genome Research, 2018.；Mermel CH, et al. GISTIC2.0 facilitates sensitive and confident localization of the targets of focal somatic copy-number alteration in human cancers. Genome Biology, 2011.；Blokzijl F, et al. MutationalPatterns: comprehensive genome-wide analysis of mutational processes. Genome Medicine, 2018.
- 标签：multi-omics
- 分析用途：变异与表观调控
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：[methods/genomic-epigenomic-landscape/code/infercnvpy_totalcnv.py](/files/wiki/methods/genomic-epigenomic-landscape/code/infercnvpy_totalcnv.py)
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：高频突变或 CNV 状态驱动的转录组表达差异检验**（触发条件：识别关键驱动突变基因或拷贝数扩增/缺失后，检验其对下游基因表达或通路活性的顺式/反式影响时；中间表：deg-result-table；分析模版：methods/differential-expression；可视化模版：templates/libra-deltapct-volcano）
  - **方向 2：肿瘤突变负荷（TMB）/通路突变评分与生存预后建模**（触发条件：评估高/低 TMB、特定突变签名或通路突变评分对患者临床结局的分层价值时；中间表：survival-time-event-group；分析模版：methods/survival-prognosis-analysis；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）
  - **方向 3：基因组变异景观与免疫微环境浸润耦合分析**（触发条件：分析高频突变/新抗原负荷或 MSI 状态是否与免疫细胞浸润及免疫逃逸特征相关时；中间表：pathway-score-table；分析模版：methods/immune-infiltration-tme、methods/gene-set-scoring；可视化模版：无）

- 方法配图关系（语义审查）：
  - 暂无已记录关系；接口或标签相同不代表语义已核实。
<!-- facts:end -->

## 用途

系统刻画体细胞点突变/插入缺失（MAF）、肿瘤突变负荷（TMB）、COSMIC 三核苷酸突变签名、体细胞拷贝数变异（GISTIC2 CNV）、DNA 甲基化（如甲基化年龄加速与表观调控）及 ChIP-seq / ATAC-seq 基因组区间信号分布。

## 适用

- 统一参考基因组版本（hg19 vs hg38）下的 WES/WGS 体细胞突变 MAF、SNP6/WES 拷贝数片段或 450K/EPIC 甲基化 Beta 值矩阵。
- 拥有标准化信号轨（bigWig）与明确区域注释（BED）的染色质修饰或转录因子结合富集分析。
- 多组学分子分型中需要将突变、CNV 与转录/免疫/临床特征联合注释的场景。

## 不适用

- **混用不同参考基因组版本或捕获区域口径**：未核对外显子捕获区间大小（如 38 Mb vs 50 Mb）即直接跨队列比较 TMB 数值。
- **忽略肿瘤纯度与倍性**：在低纯度样本中未考虑测序深度与纯度限制而武断解释低频突变或 CNV 缺失。
- **把相关性当作表观因果调控**：仅凭甲基化与表达负相关即断言表观沉默因果机制。

## 输入

标准输入材料依具体子任务而定：MAF 体细胞突变注释表、GISTIC `all_thresholded.by_genes.txt`、甲基化 Beta 值矩阵或 ChIP-seq/bigWig 与 BED 区间文件（本页 `inputs` 暂留空以适配多类基因组输入格式）。

## 怎么做

1. **核对参考基因组与样本条码**：确认 hg19/hg38 一致性，统一 TCGA/队列样本 ID 截取粒度（如患者级 vs 样本级）。
2. **变异/信号定量**：使用 `maftools` / `MutSigCV` 计算高频突变、TMB、Ti/Tv 与共现互斥（DISCOVER）；使用 `deconstructSigs` + NMF 分解突变签名；使用 `GISTIC2` 或 `ChAMP` 处理 CNV 与甲基化。
3. **多维度整合注释**：按分子亚型或通路分组汇总变异事件，并检验与表达谱、免疫浸润及生存结局的关联。

## 代码

本锚点页当前尚未封装独立可运行的本库分析模块（状态为 `not_run`）。本方法已封装原生 `infercnvpy-totalcnv` 实现，并与 [[templates/infercnv-chromosome-heatmap]] 及 [[templates/cancersea-multitrack-oncoplot]] 形成标准接口闭环。

## 输出

本页暂无统一标准化接口输出（`outputs: []`）；各上游工作流产出突变频率矩阵、COSMIC 签名权重表、CNV 阈值矩阵或区域信号均值矩阵供下游关联分析或专用绘图脚本消费。

## 知识关联检查

已对接 [[templates/infercnv-chromosome-heatmap]]（绑定 `cnv-chromosome-matrix`）与 [[templates/cancersea-multitrack-oncoplot]]（绑定 `render-group-heatmap`），形成单细胞 CNV 与肿瘤多轨突变全景标准可视化闭环。

## 使用记录

<!-- user:start -->
<!-- user:end -->
