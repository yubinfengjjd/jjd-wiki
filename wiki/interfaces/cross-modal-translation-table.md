---
type: interface
slug: cross-modal-translation-table
title: 跨模态虚拟细胞映射与翻译表
columns:
  entity_id:
    type: str
    description: 单细胞、伪批量细胞类型或基因组位点唯一标识
    required: true
  source_modality:
    type: str
    description: 源输入模态（如 atac_chromatin、rna_transcriptome、dna_sequence）
    required: true
  target_modality:
    type: str
    description: 目标预测模态（如 rna_expression、protein_abundance、chromatin_accessibility）
    required: true
  feature:
    type: str
    description: 目标模态分子特征标识（基因符号、蛋白表位或染色质开放峰值）
    required: true
  pred_value:
    type: float
    description: 跨模态虚拟细胞模型预测的目标模态表达或活性值
    required: true
  obs_value:
    type: float
    description: 配对多组学真值测定值（验证评估用；纯跨模态推理场景可缺省）
    required: false
  uncertainty:
    type: float
    description: 预测不确定度、后验标准差或置信区间半宽
    required: false
  perturbation:
    type: str
    description: 顺式调控元件/基因扰动条件标签（野生型填 WT）
    required: false
  cell_type:
    type: str
    description: 细胞类型、谱系或组织上下文
    required: false
  method_id:
    type: str
    description: 产出该表的虚拟细胞方法或实现分支标识
    required: false
---
# 跨模态虚拟细胞映射与翻译表

<!-- facts:start -->
| 列 | 类型 | 必需 | 含义 |
|---|---|---|---|
| entity_id | str | 必需 | 单细胞、伪批量细胞类型或基因组位点唯一标识 |
| source_modality | str | 必需 | 源输入模态（如 atac_chromatin、rna_transcriptome、dna_sequence） |
| target_modality | str | 必需 | 目标预测模态（如 rna_expression、protein_abundance、chromatin_accessibility） |
| feature | str | 必需 | 目标模态分子特征标识（基因符号、蛋白表位或染色质开放峰值） |
| pred_value | float | 必需 | 跨模态虚拟细胞模型预测的目标模态表达或活性值 |
| obs_value | float | 可选 | 配对多组学真值测定值（验证评估用；纯跨模态推理场景可缺省） |
| uncertainty | float | 可选 | 预测不确定度、后验标准差或置信区间半宽 |
| perturbation | str | 可选 | 顺式调控元件/基因扰动条件标签（野生型填 WT） |
| cell_type | str | 可选 | 细胞类型、谱系或组织上下文 |
| method_id | str | 可选 | 产出该表的虚拟细胞方法或实现分支标识 |

- 产出方法：无
- 读取方法：无
- 使用的模板：无
<!-- facts:end -->

## 含义

一行代表单个细胞、细胞类型或调控位点（`entity_id`）经跨模态虚拟细胞模型从源模态（`source_modality`，如染色质可及性 ATAC 或转录组 RNA）翻译至目标模态（`target_modality`，如基因表达或表面蛋白丰度）后，某一特征（`feature`）的预测值（`pred_value`）及可选配对实测值（`obs_value`）。该接口服务于 `GET Foundation`（ATAC→RNA 与顺式元件虚拟敲除）、`scTranslator`（RNA→Protein 单细胞翻译）等跨模态基础模型。核心注意事项：必须明确记录源/目标模态各自的缩放单位（如 log1p CPM vs CLR 蛋白计数），严禁跨未配准细胞类型静默推断零样本跨物种活性。

<!-- user:start -->
<!-- user:end -->
