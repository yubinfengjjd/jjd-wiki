---
type: method
id: set-intersection-and-group-stats
title: 集合交集与通用组间统计分析
status: ready
tags:
- experimental-statistics
data_domains:
- general-viz-stats
inputs: []
outputs: []
render_bridges:
- interface: render-cell-membership
  from_output: 多分组基因集、细胞集合或候选特征列表的 0/1 成员定义
  extractor_note: 将多个命名集合的全集成员关系按实体×集合展开为完整笛卡尔长表（cell, set, member 只取 0 或 1），禁止缺行或重复行，供维恩图与
    UpSet 图直接渲染。
  unit: 实体 × 集合
- interface: render-correlation-heatmap
  from_output: 样本间、基因间或细胞亚群间两两相关系数或余弦相似度矩阵
  extractor_note: 将完整的 row × column 相似度/相关性矩阵展平为长表（row, column, similarity, row_group,
    column_group, row_order, column_order），明确度量为 Pearson/Spearman/Cosine，供相关性聚类热图绘制。
  unit: 行实体 × 列实体
- interface: group-continuous-values
  from_output: 同一独立观测单位下的单因素 2 组或多组连续变量观测表
  extractor_note: 显式提取分组列 group 与原尺度连续值列 value（可选 sample_id）为长表，配合可选预计算统计表 slice-group-stats
    供箱线小提琴散点图展示；假设检验在上游统计层完成，模板不做内联检验。
  unit: 独立观测 × 连续变量
source:
  kind: written
license: none
cite:
- 'Lex A, et al. UpSet: visualization of intersecting sets. IEEE Transactions on Visualization
  and Computer Graphics, 2014.'
- 'Gao CH, et al. ggVennDiagram: an intuitive, easy-to-use, and highly customizable
  R package to generate Venn diagram. Frontiers in Genetics, 2021.'
- Wilcoxon F. Individual comparisons by ranking methods. Biometrics Bulletin, 1945.
favorite: false
method_kind: analysis
purposes:
- 集合与通用统计
summary: 提供多集合交集定量（Venn / UpSet）、多变量两两相关性与距离检验、组间分布假设检验（Wilcoxon / Kruskal-Wallis
  / PERMANOVA）及探索性降维排序（PCA / PCoA）的通用分析规范与模板桥接。
data_contract:
  input: 已去重且定义明确的命名集合列表（基因/细胞集合），或同一独立观测单位下的分组连续/分类变量矩阵。
  output: 集合交集计数表与 0/1 成员矩阵、成对相关系数与校正 P 值矩阵、组间假设检验统计量表（均须显式标注采样单位）。
keywords:
- Venn
- UpSet
- correlation
- PCA
- PCoA
- Wilcoxon
- Kruskal-Wallis
- set intersection
- 集合交集
- 组间统计
figure_relations:
- figure: templates/notched-box-violin-jitter
  compatibility: adaptable
  reason: 本方法覆盖的 2 组或多组连续变量分布比较与非参检验（Wilcoxon / Kruskal-Wallis）可将逐观测值导出为 group-continuous-values、将上游检验结果导出为可选
    slice-group-stats，由本模板同图展示全小提琴、凹口箱线、固定抖动散点与预计算 P 值/括号，不引入新统计。
  prerequisites:
  - 明确独立观测单位与原尺度量纲，各组具备非恒定观测（默认 n >= 3）；如附统计标注，slice-group-stats 必须由同一批观测在上游计算并携带匹配组名与样本量。
  adaptation: 经 rwiki render --bindings 将分组列与连续值列映射为 (group, value)，并将上游 Wilcoxon
    / Kruskal-Wallis 结果整理为可选 slice-group-stats.csv（无统计表时省略标注并披露）。
  evidence:
  - methods/set-intersection-and-group-stats.md#输出
  - templates/notched-box-violin-jitter/spec.json
  - interfaces/group-continuous-values.md
  - interfaces/slice-group-stats.md
  verification:
    state: not_run
    scope: 2026-12-13 核对方法输出语义与接口及模板 spec.json 契约；模板已用真实两组/四组示例与同源预计算统计通过回放，尚未执行方法→绘图端到端课题联调。
    evidence: []
- figure: templates/multiset-ellipse-venn
  compatibility: adaptable
  reason: 可显示少量集合的精确互斥交集计数。
  prerequisites:
  - 实体全集明确并导出完整二值成员关系。
  adaptation: 按接口导出 render-cell-membership.csv。
  evidence:
  - interfaces/render-cell-membership.md
  - templates/multiset-ellipse-venn/spec.json
  verification:
    state: not_run
    scope: 核对上游数据契约；原课题分析到出图未联调。
    evidence: []
- figure: templates/density-gradient-ridgeline
  compatibility: adaptable
  reason: 可对照分组连续值的核密度形态和中位数。
  prerequisites:
  - 每组至少三个观测且非恒定，所有组使用同一单位与指标。
  adaptation: 按接口导出 render-grouped-values.csv。
  evidence:
  - interfaces/render-grouped-values.md
  - templates/density-gradient-ridgeline/spec.json
  verification:
    state: not_run
    scope: 核对上游数据契约；原课题分析到出图未联调。
    evidence: []
- figure: templates/split-diagonal-cor-pval-heatmap
  compatibility: adaptable
  reason: 可在同格查看配对相关系数与同一检验的上游概率。
  prerequisites:
  - 有完整配对表并明确相关方法、配对单位与 P 值校正范围。
  adaptation: 按接口导出 correlation-pvalue-matrix.csv。
  evidence:
  - interfaces/correlation-pvalue-matrix.md
  - templates/split-diagonal-cor-pval-heatmap/spec.json
  verification:
    state: not_run
    scope: 核对上游数据契约；原课题分析到出图未联调。
    evidence: []
next_steps:
- direction: 方向 1：交集核心基因的功能富集（ORA / GO / KEGG）
  when: 从多集合交集（如 DEG ∩ WGCNA ∩ 单细胞 Marker）提取核心候选基因列表后，解析其功能通路富集时
  analysis_templates:
  - methods/gene-set-enrichment
  intermediate_interface: pathway-score-table
  viz_templates:
  - templates/seurat-faceted-multibox-dotplot
- direction: 方向 2：交集候选标志物进入机器学习特征筛选与评估
  when: 将交集筛选出的稳健候选特征送入 LASSO/SVM-RFE/随机森林建模及交叉验证评估时
  analysis_templates:
  - methods/regression-resampling-evaluation
  - methods/shap-explanation
  - methods/binary-ml-benchmark
  intermediate_interface: candidate-biomarker-list
  viz_templates:
  - templates/resampling-metric-box
  - templates/shap-importance-bar
- direction: 方向 3：交集标志物的临床生存分层与亚组效应验证
  when: 检验交集候选基因或分组变量在独立随访队列中的生存分层与预后风险比时
  analysis_templates:
  - methods/survival-prognosis-analysis
  intermediate_interface: survival-time-event-group
  viz_templates:
  - templates/km-paired-topbox-survminer
  - templates/aligned-table-arrow-forest
---
# 集合交集与通用组间统计分析

<!-- facts:start -->
- 来源：依据文献 / 官方文档编写
- 许可证：仅供个人研究参考
- 引用：Lex A, et al. UpSet: visualization of intersecting sets. IEEE Transactions on Visualization and Computer Graphics, 2014.；Gao CH, et al. ggVennDiagram: an intuitive, easy-to-use, and highly customizable R package to generate Venn diagram. Frontiers in Genetics, 2021.；Wilcoxon F. Individual comparisons by ranking methods. Biometrics Bulletin, 1945.
- 标签：experimental-statistics
- 分析用途：集合与通用统计
- 输入接口：未声明
- 输出接口：未声明
- 接口结构匹配的图（仅结构候选，未核实语义）：暂无
- 接口结构匹配的下一步方法（仅结构候选，未核实语义）：暂无
- 代码模板：无
- 下一步分析导航（Step N → Step N+1）：
  - **方向 1：交集核心基因的功能富集（ORA / GO / KEGG）**（触发条件：从多集合交集（如 DEG ∩ WGCNA ∩ 单细胞 Marker）提取核心候选基因列表后，解析其功能通路富集时；中间表：pathway-score-table；分析模版：methods/gene-set-enrichment；可视化模版：templates/seurat-faceted-multibox-dotplot）
  - **方向 2：交集候选标志物进入机器学习特征筛选与评估**（触发条件：将交集筛选出的稳健候选特征送入 LASSO/SVM-RFE/随机森林建模及交叉验证评估时；中间表：candidate-biomarker-list；分析模版：methods/regression-resampling-evaluation、methods/shap-explanation、methods/binary-ml-benchmark；可视化模版：templates/resampling-metric-box、templates/shap-importance-bar）
  - **方向 3：交集标志物的临床生存分层与亚组效应验证**（触发条件：检验交集候选基因或分组变量在独立随访队列中的生存分层与预后风险比时；中间表：survival-time-event-group；分析模版：methods/survival-prognosis-analysis；可视化模版：templates/km-paired-topbox-survminer、templates/aligned-table-arrow-forest）

- 方法配图关系（语义审查）：
  - [[templates/notched-box-violin-jitter|凹口箱线小提琴与黑框抖动散点对比图]]（ready）：需要适配（adaptable）；调用验证：not_run；范围：2026-12-13 核对方法输出语义与接口及模板 spec.json 契约；模板已用真实两组/四组示例与同源预计算统计通过回放，尚未执行方法→绘图端到端课题联调。
    - 依据：本方法覆盖的 2 组或多组连续变量分布比较与非参检验（Wilcoxon / Kruskal-Wallis）可将逐观测值导出为 group-continuous-values、将上游检验结果导出为可选 slice-group-stats，由本模板同图展示全小提琴、凹口箱线、固定抖动散点与预计算 P 值/括号，不引入新统计。；前提：明确独立观测单位与原尺度量纲，各组具备非恒定观测（默认 n >= 3）；如附统计标注，slice-group-stats 必须由同一批观测在上游计算并携带匹配组名与样本量。；适配：经 rwiki render --bindings 将分组列与连续值列映射为 (group, value)，并将上游 Wilcoxon / Kruskal-Wallis 结果整理为可选 slice-group-stats.csv（无统计表时省略标注并披露）。
    - 关系证据：methods/set-intersection-and-group-stats.md#输出；templates/notched-box-violin-jitter/spec.json；interfaces/group-continuous-values.md；interfaces/slice-group-stats.md；运行证据：无
  - [[templates/multiset-ellipse-venn|多集合交集维恩图]]（draft）：需要适配（adaptable）；调用验证：not_run；范围：核对上游数据契约；原课题分析到出图未联调。
    - 依据：可显示少量集合的精确互斥交集计数。；前提：实体全集明确并导出完整二值成员关系。；适配：按接口导出 render-cell-membership.csv。
    - 关系证据：interfaces/render-cell-membership.md；templates/multiset-ellipse-venn/spec.json；运行证据：无
  - [[templates/density-gradient-ridgeline|多组连续梯度山脊图]]（draft）：需要适配（adaptable）；调用验证：not_run；范围：核对上游数据契约；原课题分析到出图未联调。
    - 依据：可对照分组连续值的核密度形态和中位数。；前提：每组至少三个观测且非恒定，所有组使用同一单位与指标。；适配：按接口导出 render-grouped-values.csv。
    - 关系证据：interfaces/render-grouped-values.md；templates/density-gradient-ridgeline/spec.json；运行证据：无
  - [[templates/split-diagonal-cor-pval-heatmap|相关系数与检验概率分格热图]]（draft）：需要适配（adaptable）；调用验证：not_run；范围：核对上游数据契约；原课题分析到出图未联调。
    - 依据：可在同格查看配对相关系数与同一检验的上游概率。；前提：有完整配对表并明确相关方法、配对单位与 P 值校正范围。；适配：按接口导出 correlation-pvalue-matrix.csv。
    - 关系证据：interfaces/correlation-pvalue-matrix.md；templates/split-diagonal-cor-pval-heatmap/spec.json；运行证据：无
<!-- facts:end -->

## 用途

提供跨组学通用的基础统计与集合整理流程：包括多来源基因/细胞集合的精确交集统计（Venn 与 UpSet）、多变量成对相关性矩阵计算与显著性校正、样本级组间参数/非参数分布检验，以及探索性主成分/主坐标分析（PCA / PCoA）。

## 适用

- 来自同一物种与同一基因/细胞 ID 体系下的多个独立候选集合的交集筛选。
- 需要明确独立采样单位（样本或受试者）并校验正态性/方差齐性后的多组均值或中位数比较。
- 多指标之间两两线性（Pearson）或秩相关（Spearman）关联矩阵的探索性分析与多重比较校正。

## 不适用

- **忽略背景全集与 ID 对齐**：不同基因命名版本（Symbol vs Ensembl）或跨物种直接求交集；或仅把交集数目当成显著性（未做背景置换或超几何检验）。
- **把技术重复或单细胞当独立样本**：做组间箱线/小提琴统计检验时混淆患者数与细胞数。
- **把相关性当因果**：高相关系数不代表直接调控，也可能是混杂批次或细胞比例变化所致。

## 输入

本页覆盖通用统计学与集合比较场景，输入可为多个命名基因/细胞集合列表，或标准样本×特征观测矩阵（暂不绑定单一特定组学 `inputs` 接口）。

## 怎么做

1. **统一 ID 与定义全集**：对所有集合做去重与基因/细胞标识对齐，明确背景全集；若需出图，构造完整的实体×集合 0/1 成员矩阵。
2. **明确检验单位与多重校正**：组间比较先确认观测独立性，选择合适的参数（t 检验/ANOVA）或非参数（Wilcoxon/Kruskal-Wallis）方法，并对多指标检验应用 BH/FDR 校正。
3. **计算相关或降维矩阵**：按度量需求计算 Pearson/Spearman 相关矩阵或距离矩阵（PCA/PCoA/PERMANOVA），记录缺失值处理与样本排序规则。
4. **经桥接接口导出**：整理为 `render-cell-membership` 或 `render-correlation-heatmap` 交付对应模板绘制。

## 代码

本锚点页当前尚未封装独立可运行的本库分析模块（状态为 `not_run`）。本方法通过 `render-cell-membership` 与 [[templates/irgsea-activated-upset]]、[[templates/concentric-funnel-ml-upset]] 对接，支撑多集合交集与特征筛选可视化。

## 输出

本页暂无单一固定语义输出接口（`outputs: []`）；分析结果通过 `render_bridges` 明确转换为绘图长表 `render-cell-membership` 与 `render-correlation-heatmap` 对接标准化单 panel 模板。

## 知识关联检查

已核对多集合交集模板 [[templates/irgsea-activated-upset]] 与 [[templates/concentric-funnel-ml-upset]]，均消费 `render-cell-membership` 标准 0/1 成员长表，不虚构超几何检验。2026-12-13：补充核对 [[templates/notched-box-violin-jitter]] 与接口 [[interfaces/group-continuous-values]] + 可选 [[interfaces/slice-group-stats]]，建立 `adaptable` 语义配图关系（统计与绘制分离，上游计算 Wilcoxon/Kruskal-Wallis，模板零内联检验）。

## 使用记录

<!-- user:start -->
<!-- user:end -->
