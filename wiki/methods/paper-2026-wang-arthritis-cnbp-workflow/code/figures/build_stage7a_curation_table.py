#!/usr/bin/env python3
"""
Programmatically generate runs/stage7_templates_curation_proposal.md with an exact
153-row per-panel unique assignment table verified 1:1 against src/panels/*/*.R on disk.
Zero modification to any locked PDF, PNG, or R panel script.
"""
from __future__ import annotations

import os
import yaml
from pathlib import Path
from collections import Counter

root = Path(os.environ.get("PAPER_ROOT", Path(__file__).resolve().parents[2]))

spec = {"figures": {}}
for fn in [
    "panel_spec.yaml",
    "panel_spec_wave4.yaml",
    "panel_spec_wave4b.yaml",
    "panel_spec_wave4b_fix.yaml",
    "panel_spec_wave4b_sfig11_fix.yaml",
]:
    p = root / "src" / "figures" / fn
    if p.exists():
        spec["figures"].update(yaml.safe_load(p.read_text(encoding="utf-8")).get("figures", {}))

disk_scripts = sorted(p.relative_to(root).as_posix() for p in (root / "src" / "panels").glob("*/*.R"))
spec_map = {}
for fid, fcfg in sorted(spec["figures"].items()):
    for pid, pcfg in fcfg.get("panels", {}).items():
        key = f"{fid}_{pid}"
        spec_map[key] = (fid, pid, str(pcfg.get("script", "")).replace("\\", "/"), pcfg)

assert len(disk_scripts) == 153 and len(spec_map) == 153
assert set(disk_scripts) == {v[2] for v in spec_map.values()}

# Mutually exclusive, collectively exhaustive assignment of all 153 panels
# Tuple: (cluster_code, destination_type, target_template_or_reason, style_note)
# destination_type in: "new_gold_template", "reuse_skeleton_skin_override", "paper_specific_only"
ASSIGN = {}

def reg(panels, cluster, dest, target, style_note):
    for pid in panels:
        assert pid not in ASSIGN, f"Duplicate assignment: {pid}"
        ASSIGN[pid] = (cluster, dest, target, style_note)

# === A. 9 Approved craft_tier: gold Templates (33 panels) ===
reg(["fig04_B"], "A01", "new_gold_template", "ggtern-gradient-spatial-ternary",
    "JTM 2026 skin (tri-color gradient bg + dual ternary)")
reg(["fig02_M", "fig07_K"], "A02", "new_gold_template", "circlize-quarterarc-multitrack-roe",
    "JTM 2026 skin (90°/180° shared-scale circlize rings)")
reg(["fig04_A", "fig05_F", "fig08_A", "sfig08_A"], "A03", "new_gold_template", "visium-compact-card-paired-box",
    "JTM 2026 green-header Visium card + paired narrow boxplot")
reg(["fig01_E", "fig03_D", "fig07_C"], "A04", "new_gold_template", "black-canvas-kde-umap-density",
    "JTM 2026 black-canvas magma 2D-KDE + dashed cluster contours")
reg(["fig03_B", "sfig02_G"], "A05", "new_gold_template", "unrooted-transcriptomic-tree-hull",
    "JTM 2026 unrooted ape+ggtree + translucent lineage hulls")
reg(["fig01_J", "sfig02_C"], "A06", "new_gold_template", "multi-cluster-strip-volcano",
    "JTM 2026 parallel multi-cluster strip volcano + ggrepel")
reg(["fig07_J"], "A07", "new_gold_template", "functional-grouped-physical-cell-heatmap",
    "JTM 2026 physical-mm-locked ComplexHeatmap + row-split group bar")
reg([
    "fig02_E", "fig02_H", "fig04_C", "fig05_B", "fig06_E", "fig06_F", "fig06_R",
    "sfig05_C", "sfig05_D", "sfig07_A", "sfig07_B", "sfig07_E", "sfig07_H",
    "sfig08_B", "sfig10_H", "sfig12_K", "sfig13_B",
], "A08", "new_gold_template", "split-half-violin-raincloud-box",
    "JTM 2026 gghalves half-violin + embedded white box + coord_cartesian")
reg(["sfig09_A"], "A09", "new_gold_template", "multivar-lm-adjusted-forest",
    "JTM 2026 multivariable linear Beta ± 95% CI (null=0) + P/FDR table")

# === B. Reuse Existing Template Skeleton + 100% JTM 2026 Skin Override (94 panels) ===
# Note: NOT reuse_identical (different journal skin: Times New Roman / JTM pastel palette), strictly skeleton reuse + 100% skin override!
reg([
    "fig01_D", "fig01_G", "fig02_A", "fig03_A", "fig06_L", "fig06_P", "fig07_A", "fig07_H",
    "sfig01_B", "sfig02_A", "sfig02_E", "sfig06_A", "sfig10_E", "sfig10_G", "sfig10_K",
    "sfig10_L", "sfig11_A", "sfig11_B", "sfig11_G", "sfig11_H", "sfig12_A", "sfig12_E",
], "B01", "reuse_skeleton_skin_override", "scrna-celltype-umap",
    "Skeleton reuse + 100% JTM skin override (not reuse_identical)")
reg([
    "fig02_J", "fig03_C", "fig05_A", "sfig02_B", "sfig02_D", "sfig02_F",
    "sfig05_B", "sfig06_B", "sfig07_C", "sfig11_D", "sfig11_M", "sfig12_B",
], "B02", "reuse_skeleton_skin_override", "scrna-feature-umap-grid",
    "Skeleton reuse + 100% JTM skin override")
reg([
    "fig03_E", "sfig02_H", "sfig06_C", "sfig06_E", "sfig10_F", "sfig10_I",
    "sfig10_N", "sfig11_C", "sfig11_N", "sfig12_C",
], "B03", "reuse_skeleton_skin_override", "seurat-classic-openaxis-dotplot",
    "Skeleton reuse + 100% JTM skin override (sfig06_E disk-verified 9-marker DotPlot)")
reg([
    "fig02_C", "fig03_F", "fig06_A", "fig06_B", "fig07_M", "sfig01_A", "sfig03_G",
    "sfig05_E", "sfig06_F", "sfig06_H", "sfig06_I", "sfig08_C", "sfig11_O", "sfig12_G", "sfig12_H",
], "B04", "reuse_skeleton_skin_override", "classic-grouped-boxplot-outliers-bh",
    "Skeleton reuse + 100% JTM skin override")
reg(["fig02_K", "sfig07_D"], "B05", "reuse_skeleton_skin_override", "outlier-free-classic-grouped-boxplot",
    "Skeleton reuse + 100% JTM skin override")
reg(["fig02_I", "fig07_E", "fig07_F", "sfig10_J", "sfig10_M"], "B06", "reuse_skeleton_skin_override", "borderless-violin-pointrange",
    "Skeleton reuse + 100% JTM skin override")
reg(["sfig11_I", "sfig11_J", "sfig12_F"], "B07", "reuse_skeleton_skin_override", "stacked-zero-gap-multi-method-violin",
    "Skeleton reuse + 100% JTM skin override")
reg(["fig05_D", "fig06_C", "fig07_L", "fig07_N", "sfig12_I", "sfig12_J"], "B08", "reuse_skeleton_skin_override", "grouped-spearman-lm-scatter",
    "Skeleton reuse + unified 7.5pt dot token (deferred to P1 enhancement)")
reg(["fig02_G", "fig05_E", "fig06_N", "fig06_O", "sfig06_D", "sfig07_F", "sfig07_G"], "B09", "reuse_skeleton_skin_override", "monocle2-ddrtree-pseudotime-ridges / monocle3-umap-pseudotime / gam-pseudotime-gene-curves",
    "Skeleton reuse + 100% JTM skin override")
reg(["fig02_B"], "B10", "reuse_skeleton_skin_override", "roe-centered-colorbar-heatmap + dual-scale-pathway-comp-heatmap",
    "Log2(Ro/e) heatmap + top/left composition stacked bars (moved out of A07)")
reg(["sfig04_A", "sfig06_G"], "B11", "reuse_skeleton_skin_override", "ml-111-combo-auc-heatmap / roe-centered-colorbar-heatmap",
    "LODO AUROC cohort-by-threshold heatmaps (moved out of A07)")
reg(["fig01_F", "fig06_Q", "fig07_B"], "B12", "reuse_skeleton_skin_override", "cell-prop-flow-bar",
    "Alluvial stacked proportion flow (deferred from Stage 7A per Owner e1523 9-template scope)")
reg(["fig02_L"], "B13", "reuse_skeleton_skin_override", "gseavis-multigrid-running-es",
    "Skeleton reuse + 100% JTM dual-pathway skin override")
reg(["fig07_O"], "B14", "reuse_skeleton_skin_override", "cellchat-single-prgn-bottomleft-bubble",
    "Skeleton reuse + 100% JTM skin override")
reg(["sfig05_F"], "B15", "reuse_skeleton_skin_override", "irgsea-activated-upset",
    "Skeleton reuse + 100% JTM skin override")
reg(["sfig04_B"], "B16", "reuse_skeleton_skin_override", "ml-multimodel-pr-curve",
    "7-fold LODO PR curves + exact AUPRC header")
reg(["sfig05_A"], "B17", "reuse_skeleton_skin_override", "scmetabolism-multidot-ribbon-lollipop",
    "Skeleton reuse + 100% JTM GO-BP lollipop skin override")
reg(["sfig13_A"], "B18", "reuse_skeleton_skin_override", "visium-multislice-uniform-square-grid",
    "Skeleton reuse + 100% JTM skin override")

# === C. Paper-Specific / Low-Reusability One-Off Panels (26 panels) ===
reg(["fig01_B", "fig01_C", "fig01_H", "fig01_I", "fig01_K", "fig06_M", "sfig11_E"], "C01", "paper_specific_only", "none (retained in workflow code/panels/)",
    "Basic bars/pie/radar/slope/2D contour one-offs")
reg(["fig02_D", "fig07_G", "fig07_I", "sfig11_F", "sfig11_L", "sfig12_D"], "C02", "paper_specific_only", "none (retained in workflow code/panels/)",
    "Paper-specific R(o/e) lollipops/dotplots/lines (sfig11_F cap-arrow rule documented in playbook)")
reg(["fig02_N", "fig03_G", "fig03_H", "fig05_C", "fig07_D"], "C03", "paper_specific_only", "none (retained in workflow code/panels/)",
    "Fixed-node TF networks / profile lines / 2D CellChat scatter")
reg(["sfig03_A", "sfig03_B", "sfig03_C", "sfig03_E", "sfig03_F"], "C04", "paper_specific_only", "none (retained in workflow code/panels/)",
    "QC ROGUE resolution 0.1..1.0 sweep barplots")
reg(["fig02_F", "sfig08_D", "sfig13_C"], "C05", "paper_specific_only", "none (retained in workflow code/panels/)",
    "External-missing disclosure / dual-ellipse Venn / 1000x permutation histogram")

assert set(ASSIGN.keys()) == set(spec_map.keys()), (
    f"Mismatch! Missing={set(spec_map)-set(ASSIGN)} Extra={set(ASSIGN)-set(spec_map)}"
)
assert len(ASSIGN) == 153

cnt = Counter(v[1] for v in ASSIGN.values())
a_panels_by_tpl = {}
for pid, (cl, dest, tgt, _) in sorted(ASSIGN.items()):
    if dest == "new_gold_template":
        a_panels_by_tpl.setdefault(tgt, []).append(pid)

lines = [
    "# Stage 7A 模板策展方案（终版 · 老板批复 `e1523` 9 套 `gold` 模板 + 153 面板程序化唯一归口表）",
    "",
    "- **论文项目**：`2026-wang-arthritis-cnbp`（`PMC13169754`，*Journal of Translational Medicine* 2026;24:673）",
    "- **批准口径**：老板 `e1523` 精简去重版——**9 套 `craft_tier: gold` 标杆模板**（已移除原候选 `#10 count-aligned-cell-prop-flow-bar`）；逐条吸收 `Reviewer-QA` 抽审意见修复 3 处分类笔误并完成全量 153 面板程序化唯一归口。",
    "- **磁盘核验纠偏说明**：",
    "  1. `sfig04_A` 与 `sfig06_G`（LODO AUROC 队列×阈值热图）与 `fig02_B`（Log2 Ro/e + 堆叠组成条热图）已移出 `#7 functional-grouped-physical-cell-heatmap`，分别归入 `B11`（`ml-111-combo-auc-heatmap / roe-centered-colorbar-heatmap`）与 `B10`（`roe-centered-colorbar-heatmap + dual-scale-pathway-comp-heatmap`）；",
    "  2. 经实盘核查 `src/panels/sfig06/sfig06_E.R` 源码（`Macrophage-subset 9-marker blue DotPlot across SynMye_0,2,4,5`），确认 `sfig06_E` 实际为 9 标志基因气泡点图（归 `B03`），而本篇 7 折 LODO 曲线面板位于 `sfig04_B.R`（归 `B16 ml-multimodel-pr-curve`），不存在气泡图与 ROC/PR 混淆；",
    "  3. `#8 split-half-violin-raincloud-box` 覆盖的全部 **17 个面板**已在下表与逐格总表中逐名列齐，零省略号；",
    "  4. 严格区分「结构骨架复用 + 100% JTM 原刊皮肤覆写（`reuse_skeleton_skin_override`）」与「三同铁律完全一致复用（`reuse_identical`）」：因本篇采用 JTM 2026 *Times New Roman* + 柔彩画风，与库内既有 *npj Precision Oncology* 2026 `gold` 模板画风不同，全部 94 个复用面板均如实标为 `reuse_skeleton_skin_override`。",
    "",
    "---",
    "",
    "## 一、153 面板三类归口汇总（程序化校验 `153 == 153`，零遗漏零重复）",
    "",
    "| 归口类别 | 覆盖 Panel 数 | 占比 | 说明 |",
    "|---|---:|---:|---|",
    f"| **A. 新建 9 套 `craft_tier: gold` 标杆模板 (`new_gold_template`)** | **{cnt['new_gold_template']}** | {cnt['new_gold_template']/153*100:.1f}% | 全部实跑 `rwiki verify-template` + 极限压测 + `lint --ci` |",
    f"| **B. 复用既有模板骨架 + 100% 原刊皮肤覆写 (`reuse_skeleton_skin_override`)** | **{cnt['reuse_skeleton_skin_override']}** | {cnt['reuse_skeleton_skin_override']/153*100:.1f}% | 复用成熟原生包调用骨架，表层皮肤 100% 随 JTM 2026 原刊 |",
    f"| **C. 论文特化一次性面板 (`paper_specific_only`)** | **{cnt['paper_specific_only']}** | {cnt['paper_specific_only']/153*100:.1f}% | 保留在工作流 `code/panels/` 溯源，不入正式模板库 |",
    f"| **合计** | **{sum(cnt.values())}** | **100.0%** | **磁盘 `src/panels/*/*.R` = 153，规格卡 = 153，集合差 = ∅** |",
    "",
    "---",
    "",
    "## 二、批准落库的 9 套 `craft_tier: gold` 标杆模板清单（接口严谨对齐版）",
    "",
    "| # | `template_id` | 槽位 `(primary_method, chart_types[0])` | `style_tier` | 绑定标准接口（精准解耦） | 全部覆盖面板（逐名列齐） |",
    "|---|---|---|---|---|---|",
    f"| 1 | `ggtern-gradient-spatial-ternary` | `(spatial-transcriptomics-microenvironment, ternary)` | `default` | `spatial-ternary-table` *(新建；唯一 `(slice_id, spot_id)` + 三轴总和 > 0 断言)* | `{', '.join(a_panels_by_tpl['ggtern-gradient-spatial-ternary'])}` (1) |",
    f"| 2 | `circlize-quarterarc-multitrack-roe` | `(cell-proportion-composition, circos)` | `default` | `cell-proportion-stats` *(支持单轨与多轨共尺径向刻度)* | `{', '.join(a_panels_by_tpl['circlize-quarterarc-multitrack-roe'])}` (2) |",
    f"| 3 | `visium-compact-card-paired-box` | `(spatial-transcriptomics-microenvironment, spatial-map)` | `variant` | `spatial-spot-feature-table` + `render-grouped-values` + `slice-group-stats` *(3 表分离 + 显式 `coord_transform`)* | `{', '.join(a_panels_by_tpl['visium-compact-card-paired-box'])}` (4) |",
    f"| 4 | `black-canvas-kde-umap-density` | `(dimensionality-reduction, umap)` | `default` | `render-umap-groups` *(纯黑底 `MASS::kde2d` + 虚线等高线)* | `{', '.join(a_panels_by_tpl['black-canvas-kde-umap-density'])}` (3) |",
    f"| 5 | `unrooted-transcriptomic-tree-hull` | `(cell-clustering, tree)` *(补建 `chart-types/tree.md`)* | `default` | `group-feature-matrix` *(新建；无 `percent` 语义污染)* | `{', '.join(a_panels_by_tpl['unrooted-transcriptomic-tree-hull'])}` (2) |",
    f"| 6 | `multi-cluster-strip-volcano` | `(differential-expression, volcano)` | `variant` | `deg-result-table` *(多亚群并列条带 + `ggrepel` Top-N)* | `{', '.join(a_panels_by_tpl['multi-cluster-strip-volcano'])}` (2) |",
    f"| 7 | `functional-grouped-physical-cell-heatmap` | `(cell-type-annotation, heatmap)` | `default` | `group-feature-matrix` *(显式 `value_mode: precomputed vs row_zscore` + 物理 `mm` 锁格)* | `{', '.join(a_panels_by_tpl['functional-grouped-physical-cell-heatmap'])}` (1) |",
    f"| 8 | `split-half-violin-raincloud-box` | `(gene-set-scoring, violin)` | `variant` | `render-grouped-values` + 可选 `slice-group-stats` *(零内联统检 + `coord_cartesian`)* | `{', '.join(a_panels_by_tpl['split-half-violin-raincloud-box'])}` (17) |",
    f"| 9 | `multivar-lm-adjusted-forest` | `(regression-resampling-evaluation, forest)` | `default` | `linear-regression-forest-table` *(新建；显式 `beta`, `null_value=0`, `fdr` 隔离 `OR/HR`)* | `{', '.join(a_panels_by_tpl['multivar-lm-adjusted-forest'])}` (1) |",
    "",
    "---",
    "",
    "## 三、全量 153 面板程序化逐格唯一归口表（每格仅出现 1 次）",
    "",
    "| # | Panel | 磁盘脚本 | 归口簇 | 复用/新建类型 | 目标模板 / 处置去向 | 代表预览 | 画风与结构说明 |",
    "|---:|---|---|---|---|---|---|---|",
]

for idx, key in enumerate(sorted(spec_map.keys()), 1):
    fid, pid, script, pcfg = spec_map[key]
    cl, dest, tgt, snote = ASSIGN[key]
    prev = f"runs/panels/{fid}/{fid}_{pid}.png"
    lines.append(f"| {idx} | `{key}` | `{script}` | `{cl}` | `{dest}` | `{tgt}` | `{prev}` | {snote} |")

out_md = root / "runs" / "stage7_templates_curation_proposal.md"
out_md.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"[CURATION_MD] Wrote exact {len(spec_map)}-row unique table to {out_md} (A={cnt['new_gold_template']}, B={cnt['reuse_skeleton_skin_override']}, C={cnt['paper_specific_only']})")
