#!/usr/bin/env python3
"""
Stage 7A Wave A Swap-Data & Edge-Case Stress-Test Suite for all 9 new gold templates.
Covers: group-count changes, long labels, scale perturbations, missing groups,
duplicate keys (must reject), zero-total ternary rows (must reject), single-track/single-row,
and strict zero inline statistical test calls across all 9 render.R scripts.
Outputs receipt: runs/stage7a_templates_stress_receipt.json.
"""
from __future__ import annotations

import csv
import json
import math
import os
import random
import re
import shutil
import subprocess
import tempfile
from datetime import datetime, timezone
from pathlib import Path

PAPER = Path(os.environ.get("PAPER_ROOT", Path(__file__).resolve().parents[2]))
WIKI_T = Path(os.environ.get("RWIKI_TEMPLATES_DIR", PAPER.parents[3] / "research-wiki" / "wiki" / "templates"))
RSCRIPT = os.environ.get("RSCRIPT_EXE", shutil.which("Rscript") or "Rscript")
RLIBS = os.environ.get("R_LIBS_USER", "")

TEMPLATES = [
    "ggtern-gradient-spatial-ternary",
    "circlize-quarterarc-multitrack-roe",
    "visium-compact-card-paired-box",
    "black-canvas-kde-umap-density",
    "unrooted-transcriptomic-tree-hull",
    "multi-cluster-strip-volcano",
    "functional-grouped-physical-cell-heatmap",
    "split-half-violin-raincloud-box",
    "multivar-lm-adjusted-forest",
]

STAT_PAT = re.compile(r"\b(wilcox\.test|t\.test|cor\.test|chisq\.test|fisher\.test|kruskal\.test)\s*\(")
rng = random.Random(2026)


def write_csv(path: Path, cols: list[str], rows: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=cols)
        w.writeheader()
        w.writerows(rows)


def run_render(tpl_id: str, data_dir: Path, out_dir: Path, style: dict | None = None) -> tuple[int, str]:
    import os
    env = os.environ.copy()
    env["R_LIBS_USER"] = RLIBS
    cmd = [RSCRIPT, "--vanilla", str(WIKI_T / tpl_id / "code" / "render.R"), "--data", str(data_dir), "--out", str(out_dir)]
    if style is not None:
        sf = data_dir / "style_override.json"
        sf.write_text(json.dumps(style, indent=2), encoding="utf-8")
        cmd.extend(["--style", str(sf)])
    proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", env=env)
    msg = (proc.stderr.strip() or proc.stdout.strip())[-300:]
    return proc.returncode, msg


def outputs_ok(out_dir: Path) -> bool:
    return all((out_dir / f).exists() and (out_dir / f).stat().st_size > 200 for f in ("figure.png", "figure.pdf", "figure.svg"))


def main() -> None:
    tmp_root = Path(tempfile.mkdtemp(prefix="stage7a_stress_"))
    cases = []

    def record(tpl_id: str, case_name: str, expect_ok: bool, rc: int, out_dir: Path, msg: str, expect_err_sub: str = "") -> None:
        if expect_ok:
            passed = (rc == 0) and outputs_ok(out_dir)
        else:
            passed = (rc != 0) and (not expect_err_sub or expect_err_sub.lower() in msg.lower())
        cases.append({
            "template_id": tpl_id,
            "case": case_name,
            "expect_ok": expect_ok,
            "exit_code": rc,
            "outputs_valid": outputs_ok(out_dir) if expect_ok else None,
            "passed": passed,
            "note": msg[:180],
        })
        print(f"[{'PASS' if passed else 'FAIL'}] {tpl_id} :: {case_name} (rc={rc}, expect_ok={expect_ok})")

    try:
        # 1. ggtern-gradient-spatial-ternary
        t = "ggtern-gradient-spatial-ternary"
        d1 = tmp_root / "t1_swap"; o1 = tmp_root / "o1_swap"
        rows = []
        grps = ["Inflammatory_Macrophage_Niche_Alpha", "Proliferative_Stromal_Fibroblast_Beta", "Cytotoxic_NK_Immuno_Gamma", "Regulatory_T_Delta", "Vascular_Endothelial_Eps"]
        for sl in ("Slice_Long_Cohort_A", "Slice_Long_Cohort_B", "Slice_Long_Cohort_C"):
            for i in range(45):
                rows.append({
                    "slice_id": sl, "spot_id": f"SP_{i:03d}",
                    "axis_a": round(rng.uniform(1, 500), 2), "axis_b": round(rng.uniform(1, 500), 2), "axis_c": round(rng.uniform(1, 500), 2),
                    "group": grps[i % len(grps)],
                })
        write_csv(d1 / "spatial-ternary-table.csv", ["slice_id", "spot_id", "axis_a", "axis_b", "axis_c", "group"], rows)
        rc, msg = run_render(t, d1, o1, {"axis_labels": ["Macrophage_Hotspot_Proximity", "Myeloid_Total_Density", "Coldspot_Reference_Score"], "ncol": 3})
        record(t, "swap_3slices_5groups_longlabels_scale500", True, rc, o1, msg)

        d1z = tmp_root / "t1_zero"; o1z = tmp_root / "o1_zero"
        rows_z = rows[:10] + [{"slice_id": "S1", "spot_id": "ZERO_1", "axis_a": 0, "axis_b": 0, "axis_c": 0, "group": "G1"}]
        write_csv(d1z / "spatial-ternary-table.csv", ["slice_id", "spot_id", "axis_a", "axis_b", "axis_c", "group"], rows_z)
        rc, msg = run_render(t, d1z, o1z)
        record(t, "guard_zero_sum_row_rejected", False, rc, o1z, msg, "zero-sum")

        d1d = tmp_root / "t1_dup"; o1d = tmp_root / "o1_dup"
        rows_d = rows[:10] + [rows[0]]
        write_csv(d1d / "spatial-ternary-table.csv", ["slice_id", "spot_id", "axis_a", "axis_b", "axis_c", "group"], rows_d)
        rc, msg = run_render(t, d1d, o1d)
        record(t, "guard_duplicate_spot_key_rejected", False, rc, o1d, msg, "duplicate")

        # 2. circlize-quarterarc-multitrack-roe
        t = "circlize-quarterarc-multitrack-roe"
        d2a = tmp_root / "t2_single"; o2a = tmp_root / "o2_single"
        write_csv(d2a / "cell-proportion-stats.csv", ["sample_id", "group", "cell_type", "count", "proportion", "roe_value", "p_adj"], [
            {"sample_id": "S1", "group": "Ctrl", "cell_type": "Single_Track_Macrophage", "count": 50, "proportion": 0.2, "roe_value": 0.8, "p_adj": 0.05},
            {"sample_id": "S2", "group": "Mild", "cell_type": "Single_Track_Macrophage", "count": 120, "proportion": 0.4, "roe_value": 1.6, "p_adj": 0.01},
            {"sample_id": "S3", "group": "Severe", "cell_type": "Single_Track_Macrophage", "count": 280, "proportion": 0.6, "roe_value": 3.2, "p_adj": 0.001},
        ])
        rc, msg = run_render(t, d2a, o2a)
        record(t, "edge_single_track_3groups", True, rc, o2a, msg)

        d2b = tmp_root / "t2_multi"; o2b = tmp_root / "o2_multi"
        r2b = []
        grps2 = ["Healthy_Control", "Early_Inflam", "Chronic_RA", "Severe_PsA", "Refractory_AS", "Post_AntiTNF"]
        trks2 = ["CNBP_Macrophage_Sub1", "CD56bright_NK_Sub2", "RGS10_Effector_T", "SPP1_Fibrosis_Mac", "Cytotoxic_CD8_GZMB"]
        for gi, g in enumerate(grps2):
            for ti, tk in enumerate(trks2):
                if gi == 5 and ti == 4:  # deliberately missing group-track pair
                    continue
                r2b.append({"sample_id": f"S{gi}_{ti}", "group": g, "cell_type": tk, "count": 100 + gi * 30, "proportion": 0.15, "roe_value": round(rng.uniform(0.2, 13.5), 2), "p_adj": 0.01})
        write_csv(d2b / "cell-proportion-stats.csv", ["sample_id", "group", "cell_type", "count", "proportion", "roe_value", "p_adj"], r2b)
        rc, msg = run_render(t, d2b, o2b, {"arc_span_deg": 180})
        record(t, "swap_5tracks_6groups_missingcell_180deg_scale14", True, rc, o2b, msg)

        # 3. visium-compact-card-paired-box
        t = "visium-compact-card-paired-box"
        d3a = tmp_root / "t3_swap"; o3a = tmp_root / "o3_swap"
        sp3, bx3 = [], []
        for si, sl in enumerate(("Visium_Long_Tissue_Slide_01", "Visium_Long_Tissue_Slide_02")):
            for i in range(120):
                grp = "Hotspot_Niche" if i < 35 else ("Coldspot_Niche" if i < 70 else "Background")
                val = round(rng.gauss(2.2 if grp == "Hotspot_Niche" else 0.7, 0.4), 3)
                sp3.append({"slice_id": sl, "spot_id": f"S{i}", "x": (i % 12) * 10, "y": (i // 12) * 10, "feature": "Score_X", "value": val, "group": grp})
                if si == 0 and grp != "Background":  # slide 2 deliberately missing box values (missing-group stress!)
                    bx3.append({"celltype": sl, "group": grp, "value": val})
        write_csv(d3a / "spatial-spot-feature-table.csv", ["slice_id", "spot_id", "x", "y", "feature", "value", "group"], sp3)
        write_csv(d3a / "render-grouped-values.csv", ["celltype", "group", "value"], bx3)
        write_csv(d3a / "slice-group-stats.csv", ["slice_id", "feature", "group_a", "group_b", "p_value", "stat_label"], [
            {"slice_id": "Visium_Long_Tissue_Slide_01", "feature": "Score_X", "group_a": "Hotspot_Niche", "group_b": "Coldspot_Niche", "p_value": 1e-8, "stat_label": "Wilcox P = 1.0e-08"}
        ])
        rc, msg = run_render(t, d3a, o3a, {"coord_transform": "rot90_cw"})
        record(t, "swap_rot90cw_missing_box_slice2_longlabels", True, rc, o3a, msg)

        d3d = tmp_root / "t3_dup"; o3d = tmp_root / "o3_dup"
        write_csv(d3d / "spatial-spot-feature-table.csv", ["slice_id", "spot_id", "x", "y", "feature", "value", "group"], sp3[:20] + [sp3[0]])
        write_csv(d3d / "render-grouped-values.csv", ["celltype", "group", "value"], bx3[:10])
        write_csv(d3d / "slice-group-stats.csv", ["slice_id", "feature", "group_a", "group_b", "p_value", "stat_label"], [
            {"slice_id": "Visium_Long_Tissue_Slide_01", "feature": "Score_X", "group_a": "Hotspot_Niche", "group_b": "Coldspot_Niche", "p_value": 0.01, "stat_label": "P = 0.01"}
        ])
        rc, msg = run_render(t, d3d, o3d)
        record(t, "guard_duplicate_spot_key_rejected", False, rc, o3d, msg, "duplicate")

        # 4. black-canvas-kde-umap-density
        t = "black-canvas-kde-umap-density"
        d4a = tmp_root / "t4_swap"; o4a = tmp_root / "o4_swap"
        r4 = []
        cid = 0
        for cond, n_c in (("Single_Condition_Alpha_Long", 180), ("Condition_Beta_Long_Name", 160), ("Sparse_Edge_Condition", 3), ("Condition_Delta_Long", 150)):
            for _ in range(n_c):
                cid += 1
                r4.append({"cell_id": f"K{cid}", "umap_1": round(rng.gauss(0, 2), 3), "umap_2": round(rng.gauss(0, 2), 3), "group": cond})
        write_csv(d4a / "render-umap-groups.csv", ["cell_id", "umap_1", "umap_2", "group"], r4)
        rc, msg = run_render(t, d4a, o4a, {"ncol": 2})
        record(t, "swap_4conds_no_cluster_sparse_n3_longlabels", True, rc, o4a, msg)

        d4d = tmp_root / "t4_dup"; o4d = tmp_root / "o4_dup"
        write_csv(d4d / "render-umap-groups.csv", ["cell_id", "umap_1", "umap_2", "group"], r4[:20] + [r4[0]])
        rc, msg = run_render(t, d4d, o4d)
        record(t, "guard_duplicate_cell_id_rejected", False, rc, o4d, msg, "duplicate")

        # 5. unrooted-transcriptomic-tree-hull
        t = "unrooted-transcriptomic-tree-hull"
        d5a = tmp_root / "t5_swap"; o5a = tmp_root / "o5_swap"
        r5 = []
        grps5 = [
            ("Inflammatory_Macrophage_C01", "Macrophage"), ("Tissue_Resident_Mac_C02", "Macrophage"),
            ("Glycolytic_CNBP_Mac_C03", "Macrophage"), ("Classical_CD14_Monocyte_C04", "Monocyte"),
            ("NonClassical_CD16_Mono_C05", "Monocyte"), ("Intermediate_Mono_C06", "Monocyte"),
            ("Singleton_Rare_pDC_Cluster", "pDC_Singleton"), ("Conventional_cDC1_Cluster", "DC"),
            ("Conventional_cDC2_Cluster", "DC"), ("Migratory_LAMP3_DC_Cluster", "DC"),
        ]
        for gi, (g, lin) in enumerate(grps5, 1):
            for fi in range(1, 15):
                r5.append({"group": g, "feature": f"Gene_{fi:02d}", "value": round(rng.gauss(gi * 0.4, 0.8), 3), "lineage": lin})
        write_csv(d5a / "group-feature-matrix.csv", ["group", "feature", "value", "lineage"], r5)
        rc, msg = run_render(t, d5a, o5a, {"n_clades": 4})
        record(t, "swap_10groups_singleton_lineage_longlabels", True, rc, o5a, msg)

        d5d = tmp_root / "t5_dup"; o5d = tmp_root / "o5_dup"
        write_csv(d5d / "group-feature-matrix.csv", ["group", "feature", "value", "lineage"], r5[:20] + [r5[0]])
        rc, msg = run_render(t, d5d, o5d)
        record(t, "guard_duplicate_group_feature_rejected", False, rc, o5d, msg, "duplicate")

        # 6. multi-cluster-strip-volcano
        t = "multi-cluster-strip-volcano"
        d6a = tmp_root / "t6_single"; o6a = tmp_root / "o6_single"
        r6a = [{"gene": f"G{i}", "group_case": "Single_Cluster_PosOnly", "group_ctrl": "Rest", "log2FC": round(rng.uniform(0.1, 4.5), 3), "p_val": 1e-4, "padj": 0.01} for i in range(120)]
        write_csv(d6a / "deg-result-table.csv", ["gene", "group_case", "group_ctrl", "log2FC", "p_val", "padj"], r6a)
        rc, msg = run_render(t, d6a, o6a)
        record(t, "edge_single_cluster_missing_celltype_posonly", True, rc, o6a, msg)

        d6b = tmp_root / "t6_multi"; o6b = tmp_root / "o6_multi"
        r6b = []
        for cl in ("Macrophage_Sub1", "Monocyte_Sub2", "CD8_Effector_T", "CD4_Memory_T", "NK_Cytotoxic", "Fibroblast_Syn", "Endothelial_Vasc"):
            for i in range(80):
                r6b.append({"gene": f"{cl[:3]}_G{i}", "group_case": cl, "group_ctrl": "Rest", "cell_type": cl, "log2FC": round(rng.gauss(0, 1.8), 3), "p_val": 1e-5, "padj": 0.005 if i < 6 else 0.2})
        write_csv(d6b / "deg-result-table.csv", ["gene", "group_case", "group_ctrl", "cell_type", "log2FC", "p_val", "padj"], r6b)
        rc, msg = run_render(t, d6b, o6b, {"top_n": 3})
        record(t, "swap_7clusters_bidirectional_longlabels", True, rc, o6b, msg)

        # 7. functional-grouped-physical-cell-heatmap
        t = "functional-grouped-physical-cell-heatmap"
        d7a = tmp_root / "t7_swap"; o7a = tmp_root / "o7_swap"
        r7 = []
        fgs = ["Glycolysis_Pathway", "Inflammatory_Cytokines", "Antigen_Presentation_MHC", "Checkpoints_Inhibitory"]
        for gi, g in enumerate(("Very_Long_Macrophage_Cluster_Alpha", "Very_Long_Macrophage_Cluster_Beta", "Monocyte_Cluster_Gamma", "NK_Cluster_Delta"), 1):
            for fi in range(1, 17):
                r7.append({
                    "group": g, "feature": f"LongGeneSymbol_{fi:02d}", "value": round(rng.uniform(0, 15), 3),
                    "feature_group": fgs[(fi - 1) // 4], "group_order": gi, "feature_order": fi,
                })
        write_csv(d7a / "group-feature-matrix.csv", ["group", "feature", "value", "feature_group", "group_order", "feature_order"], r7)
        rc, msg = run_render(t, d7a, o7a, {"value_mode": "row_zscore", "cell_width_mm": 6.5, "cell_height_mm": 6.5})
        record(t, "swap_4groups_16genes_rowzscore_longlabels", True, rc, o7a, msg)

        d7b = tmp_root / "t7_singlefg"; o7b = tmp_root / "o7_singlefg"
        r7b = [{"group": r["group"], "feature": r["feature"], "value": r["value"]} for r in r7[:24]]
        write_csv(d7b / "group-feature-matrix.csv", ["group", "feature", "value"], r7b)
        rc, msg = run_render(t, d7b, o7b, {"value_mode": "precomputed"})
        record(t, "edge_no_feature_group_precomputed", True, rc, o7b, msg)

        d7d = tmp_root / "t7_dup"; o7d = tmp_root / "o7_dup"
        write_csv(d7d / "group-feature-matrix.csv", ["group", "feature", "value"], r7b + [r7b[0]])
        rc, msg = run_render(t, d7d, o7d)
        record(t, "guard_duplicate_group_feature_rejected", False, rc, o7d, msg, "duplicate")

        # 8. split-half-violin-raincloud-box
        t = "split-half-violin-raincloud-box"
        d8a = tmp_root / "t8_portrait"; o8a = tmp_root / "o8_portrait"
        r8a = (
            [{"celltype": "Cohort_A", "group": "Normal_Reactive_Control", "value": 0.5} for _ in range(25)]  # zero-variance constant group!
            + [{"celltype": "Cohort_A", "group": "Inflammatory_Active_Case", "value": round(rng.gauss(1.2, 0.3), 3)} for _ in range(24)]
            + [{"celltype": "Cohort_A", "group": "Inflammatory_Active_Case", "value": 12.5}]  # extreme outlier!
        )
        write_csv(d8a / "render-grouped-values.csv", ["celltype", "group", "value"], r8a)
        rc, msg = run_render(t, d8a, o8a, {"mode": "two_group_portrait"})
        record(t, "edge_two_group_portrait_zerovar_outlier_nostats", True, rc, o8a, msg)

        d8b = tmp_root / "t8_10grps"; o8b = tmp_root / "o8_10grps"
        r8b = []
        for gi in range(1, 11):
            for _ in range(30):
                r8b.append({"celltype": f"Long_Subcluster_Name_{gi:02d}_Activated", "group": "All", "value": round(rng.gauss(gi * 0.25, 0.2), 3)})
        write_csv(d8b / "render-grouped-values.csv", ["celltype", "group", "value"], r8b)
        write_csv(d8b / "slice-group-stats.csv", ["slice_id", "feature", "group_a", "group_b", "p_value", "stat_label"], [
            {"slice_id": "Global", "feature": "Score", "group_a": "All", "group_b": "All", "p_value": 1e-12, "stat_label": "Global KW P = 1.0e-12"}
        ])
        rc, msg = run_render(t, d8b, o8b)
        record(t, "swap_10groups_longlabels_with_stats", True, rc, o8b, msg)

        # 9. multivar-lm-adjusted-forest
        t = "multivar-lm-adjusted-forest"
        d9a = tmp_root / "t9_single"; o9a = tmp_root / "o9_single"
        write_csv(d9a / "linear-regression-forest-table.csv", ["label", "beta", "lower", "upper", "p_value", "fdr", "null_value"], [
            {"label": "Single_Negative_Endpoint", "beta": -1.45, "lower": -2.30, "upper": -0.60, "p_value": 0.0012, "fdr": 0.0048, "null_value": 0.0}
        ])
        rc, msg = run_render(t, d9a, o9a)
        record(t, "edge_single_row_negative_beta", True, rc, o9a, msg)

        d9b = tmp_root / "t9_10rows"; o9b = tmp_root / "o9_10rows"
        r9b = []
        for i in range(1, 11):
            b = round((i - 5.5) * 1.8, 3)
            r9b.append({
                "label": f"Clinical_Adjusted_Endpoint_{i:02d}_LongName",
                "beta": b, "lower": round(b - 2.1, 3), "upper": round(b + 2.1, 3),
                "p_value": 0.0004 if abs(b) > 4 else 0.25, "fdr": 0.002 if abs(b) > 4 else 0.35, "null_value": 0.0,
            })
        write_csv(d9b / "linear-regression-forest-table.csv", ["label", "beta", "lower", "upper", "p_value", "fdr", "null_value"], r9b)
        rc, msg = run_render(t, d9b, o9b)
        record(t, "swap_10rows_neg_zero_pos_longlabels", True, rc, o9b, msg)

        d9e = tmp_root / "t9_badci"; o9e = tmp_root / "o9_badci"
        write_csv(d9e / "linear-regression-forest-table.csv", ["label", "beta", "lower", "upper", "p_value", "fdr"], [
            {"label": "Bad_CI_Order", "beta": 1.0, "lower": 2.5, "upper": 3.0, "p_value": 0.01, "fdr": 0.02}
        ])
        rc, msg = run_render(t, d9e, o9e)
        record(t, "guard_invalid_ci_order_rejected", False, rc, o9e, msg, "ordering")

        # 10. Static zero-inline-stats audit across all 9 render.R scripts
        stat_violations = []
        for tid in TEMPLATES:
            rp = WIKI_T / tid / "code" / "render.R"
            for ln_no, line in enumerate(rp.read_text(encoding="utf-8").splitlines(), 1):
                code = line.split("#", 1)[0]
                for m in STAT_PAT.finditer(code):
                    stat_violations.append({"template_id": tid, "line": ln_no, "fn": m.group(1)})

        all_passed = all(c["passed"] for c in cases) and (len(stat_violations) == 0)
        receipt = {
            "schema_version": 1,
            "paper_id": "2026-wang-arthritis-cnbp",
            "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "templates_tested": len(TEMPLATES),
            "cases_total": len(cases),
            "cases_passed": sum(1 for c in cases if c["passed"]),
            "cases_failed": sum(1 for c in cases if not c["passed"]),
            "zero_inline_stats_violations": stat_violations,
            "passed": all_passed,
            "cases": cases,
        }
        out_p = PAPER / "runs" / "stage7a_templates_stress_receipt.json"
        out_p.write_text(json.dumps(receipt, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[STRESS_RECEIPT] total={len(cases)} passed={receipt['cases_passed']} failed={receipt['cases_failed']} stat_violations={len(stat_violations)} overall={all_passed} -> {out_p}")
        if not all_passed:
            raise SystemExit(1)
    finally:
        shutil.rmtree(tmp_root, ignore_errors=True)


if __name__ == "__main__":
    main()
