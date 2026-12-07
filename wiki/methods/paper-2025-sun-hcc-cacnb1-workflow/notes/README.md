# `paper-2025-sun-hcc-cacnb1-workflow` 逐图方法学边界与披露说明档案

遵循全公司铁律 7A（图面纯净与披露分层制）：以下 10 份 `fig01_notes.md`–`fig10_notes.md` 与经 `Reviewer-QA` Gate 3 终审通过（`10/10 PASS`, `round 2`）的 10 张发表级主图（95 个计算面板 + 1 个剥离示意图 `Fig. 2A`）一一对应，完整记录队列样本量、数据口径、方法学边界与统计披露，严禁向图面塞入灰字免责声明。

## 关键跨图方法学与数据口径披露摘要

- **Fig. 2K（NAFLD 队列纳入与去重口径）**：严格剔除非 NAFLD 对照/无关样本，并在 Kiel 队列（`GSE48452`/`GSE61260` 患者重叠）执行患者级去重敏感性校验（`fig02k_sample_inclusion_manifest.tsv`、`fig02k_kiel_sensitivity.tsv`）。
- **Fig. 7I（CNV 代理口径）**：采用 TCGA-LIHC SNP6 去多态片段（`TCGA.LIHC.SNP6_nocnv_segment.gz`）的 **5 Mb 分箱有符号幅度代理（`amp_proxy_score` / `del_proxy_score`）**（`evidence_tier: proxy`），而非分层重跑的 GISTIC2 G-score，已在 `fig07_notes.md` 显式披露。
- **Fig. 7N（450K 甲基化探针覆盖与 `ICOSLG` 披露）**：Illumina HumanMethylation450 (`hg19 GPL16304 TCGAlegacy`) 在 `MBDS-low`/`MBDS-high` 两组内分别独立计算表达-甲基化 Spearman 相关与 BH FDR；51 个免疫调节基因中 50/51 两组完整覆盖，`ICOSLG` 因该旧版平台无匹配探针如实保留 `NA`（0 探针）。
- **Fig. 8J（AutoDock Vina + ProLIF 真实分子互作实测）**：10 种靶向 CACNB1（PDB `7VFS` chain C）候选药均完成 RDKit ADMET/PAINS 筛查、确定性 Vina 3D 构象搜索及 ProLIF 原子级真实互作检测；10 个展示构象中**盐桥均为 `none`（0 个盐桥）**，共检出 **3 个药物合计 4 个 ProLIF 真氢键**（外加疏水接触等非共价作用，并披露同残基互作合并与最多 8 项外围标记规则），同步沉淀为独立模板 `templates/docking-3d-2d-panel`。
- **Fig. 9（Track A 零泄漏锁模预后口径）**：Fig. 9A 展示 Track A 的 77 个模型，全部有效（231/231 C-index 单元格有限）；探索性 Track B 另有 75 个有效、2 个 NA。与 77 模型展示矩阵明确区分，Track A 锁模流程在 **GSE14520** 训练集内基于 **20 个预注册候选模型、5 折 OOF** 选定并锁定 **GBM**（含训练预处理与风险截断值），随后用于 **GSE14520 训练集分层（Fig. 9B）** 及 **TCGA-LIHC 与 HCCDB18（LIRI-JP）外部验证（Fig. 9C–D）**，并附 Cox PH Schoenfeld 残差与 EPV 诊断。

## 逐图披露文档索引

- `fig01_notes.md` — Fig. 1（A–M，13 面板）：NAFLD 多队列整合、MBC1/MBC2 共识聚类与代谢/免疫景观
- `fig02_notes.md` — Fig. 2（B–L，11 计算面板；A 为剥离示意图）：MBDS 跨队列验证、纤维化与 aPEAR GSEA 网络
- `fig03_notes.md` — Fig. 3（A–I，9 面板）：65,535 组合 GMM 诊断模型、嵌套 CV 与外部验证经验 ROC
- `fig04_notes.md` — Fig. 4（A–I，9 面板）：GSE136103 肝硬化单细胞整合、114 代谢 RF 与 CellChat 通讯
- `fig05_notes.md` — Fig. 5（A–L，12 面板）：间质亚群 Monocle2 拟时序、Mfuzz 6 模式与 N-Glycan 重构
- `fig06_notes.md` — Fig. 6（A–E，5 面板）：TCGA-LIHC WGCNA 模块树、MM-GS 2D KDE/OLS 与 GO/BP 富集
- `fig07_notes.md` — Fig. 7（A–Q，17 面板）：3 队列 WES 互斥、Sigminer、5 Mb CNV 代理、CIBERSORT、51 免疫调节分子与 Thorsson 12 性状
- `fig08_notes.md` — Fig. 8（A–J，10 面板）：CTRP v2.0 `pRRophetic` 药敏、DepMap CERES 靶点筛查与 CACNB1 10 药对接（`docking-3d-2d-panel`）
- `fig09_notes.md` — Fig. 9（A–E，5 面板）：77-ML 生存基准、Track A 锁模 KM 与临床特征 C-index 对比
- `fig10_notes.md` — Fig. 10（A–D，4 面板）：TCGA 32 实体瘤泛癌（n=9,676）RF500 Hallmark 重要性与 MBDS-EMT 关联
