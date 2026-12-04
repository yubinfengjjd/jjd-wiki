#!/usr/bin/env python3
"""
Deterministic Visual Fidelity & Statistical Hygiene Gate (Plan A - Batch 1 & Batch 2).
Zero hardcoded local paths.

Usage:
  python visual_fidelity_gate.py --batch 1   -> writes runs/visual_fidelity_gate_batch1.json
  python visual_fidelity_gate.py --batch 2   -> writes runs/visual_fidelity_gate_batch2.json
"""
from __future__ import annotations

import json
import math
import os
import re
import sys
from datetime import datetime, timezone
from pathlib import Path
from statistics import median
import pandas as pd
import numpy as np
import yaml
import pymupdf


STAT_FN_PAT = re.compile(r"\b(wilcox\.test|t\.test|cor\.test|chisq\.test|fisher\.test|kruskal\.test)\s*\(")

# Batch 1 modified or newly created R panel scripts (MUST have 0 stat-test calls)
BATCH1_ZERO_STAT_SCRIPTS = {
    "src/panels/fig06/fig06_A.R",
    "src/panels/fig06/fig06_B.R",
    "src/panels/fig06/fig06_C.R",
    "src/panels/fig06/fig06_E.R",
    "src/panels/fig06/fig06_F.R",
    "src/panels/sfig06/sfig06_H.R",
    "src/panels/sfig07/sfig07_C.R",
}

# Batch 2 modified/new scripts: zero-stat scripts vs pre-existing signed-off stat counts (0 NEW stat tests allowed)
BATCH2_ALLOWED_LEGACY_STAT_COUNTS = {
    "src/panels/fig07/fig07_J.R": 0,
    "src/panels/fig07/fig07_K.R": 0,
    "src/panels/fig07/fig07_N.R": 0,
    "src/panels/fig08/fig08_A.R": 0,
    "src/panels/fig07/fig07_L.R": 1,   # pre-existing signed-off Wave 2 donor Spearman cor.test
    "src/panels/fig04/fig04_A.R": 1,   # pre-existing signed-off Wave 1 spatial ssGSEA wilcox.test
    "src/panels/fig05/fig05_F.R": 2,   # pre-existing signed-off Wave 2 spatial ssGSEA/gene wilcox.test
}

# 400-DPI Fig6.png calibrated outer scatter dot diameter on 13.60 in canvas:
FIG06_C_ORIG_DOT_DIAM_PT = 7.06
DOT_TOL_REL = 0.15
CROSS_FIG_DOT_SPREAD_MAX = 0.05

# 400-DPI panel aspect ratio anchors (width / height) for Batch 1 redrawn panels
BATCH1_ASPECT_ANCHORS = {
    ("fig06", "A"): 0.74,
    ("fig06", "B"): 0.78,
    ("fig06", "C"): 2.83,
    ("fig06", "E"): 0.85,
    ("fig06", "F"): 0.82,
    ("sfig07", "C"): 1.24,
}
ASPECT_TOL_REL = 0.20


def resolve_root() -> Path:
    env = os.environ.get("PAPER_ROOT", "").strip()
    if env and Path(env).is_dir():
        return Path(env).resolve()
    return Path(__file__).resolve().parents[2]


def scan_static_stat_tests(root: Path, batch: int = 1) -> dict:
    per_file = {}
    for fp in sorted((root / "src" / "panels").rglob("*.R")):
        rel = fp.relative_to(root).as_posix()
        hits = []
        for lineno, line in enumerate(fp.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
            code = line.split("#", 1)[0]
            for m in STAT_FN_PAT.finditer(code):
                hits.append({"line": lineno, "fn": m.group(1)})
        if hits:
            per_file[rel] = hits

    if batch == 1:
        violations = [
            {"script": s, "hits": per_file[s]}
            for s in sorted(BATCH1_ZERO_STAT_SCRIPTS)
            if s in per_file
        ]
        sfig06_h_hits = per_file.get("src/panels/sfig06/sfig06_H.R", [])
        return {
            "total_panel_scripts_scanned": len(list((root / "src" / "panels").rglob("*.R"))),
            "scripts_with_stat_calls_count": len(per_file),
            "per_file_inventory": per_file,
            "batch1_checked_scripts": sorted(BATCH1_ZERO_STAT_SCRIPTS),
            "batch1_violations": violations,
            "sfig06_H_stat_calls": len(sfig06_h_hits),
            "passed": len(violations) == 0 and len(sfig06_h_hits) == 0,
        }

    # Batch 2 check: 0 NEW unapproved stat tests beyond signed-off baseline
    b2_violations = []
    b2_summary = {}
    for s, max_allowed in sorted(BATCH2_ALLOWED_LEGACY_STAT_COUNTS.items()):
        actual = len(per_file.get(s, []))
        b2_summary[s] = {"actual_stat_calls": actual, "signed_off_baseline": max_allowed, "new_unapproved": max(0, actual - max_allowed)}
        if actual > max_allowed:
            b2_violations.append({"script": s, "actual": actual, "allowed": max_allowed, "hits": per_file.get(s, [])})
    return {
        "total_panel_scripts_scanned": len(list((root / "src" / "panels").rglob("*.R"))),
        "scripts_with_stat_calls_count": len(per_file),
        "batch2_script_audit": b2_summary,
        "batch2_new_unapproved_violations": b2_violations,
        "passed": len(b2_violations) == 0,
    }


def measure_pdf_vector_circles(pdf_path: Path) -> dict:
    if not pdf_path.exists():
        return {"passed": False, "error": f"Missing {pdf_path}"}
    doc = pymupdf.open(str(pdf_path))
    pg = doc[0]
    diams = []
    for d in pg.get_drawings():
        r = d.get("rect")
        if r is None:
            continue
        w, h = float(r.width), float(r.height)
        items = d.get("items", [])
        if not items or not all(it and it[0] == "c" for it in items):
            continue
        if len(items) == 2 and 2.5 <= min(w, h) <= 15.0:
            ratio = max(w, h) / max(min(w, h), 1e-6)
            if 1.25 <= ratio <= 1.42:
                diams.append(min(w, h))
        elif len(items) == 4 and 2.5 <= w <= 15.0 and abs(w - h) <= 0.6:
            diams.append(0.5 * (w + h))
    doc.close()
    if len(diams) < 20:
        return {"passed": False, "error": f"Too few vector circles detected ({len(diams)}) in {pdf_path.name}"}
    med_d = float(median(diams))
    rel_err = abs(med_d - FIG06_C_ORIG_DOT_DIAM_PT) / FIG06_C_ORIG_DOT_DIAM_PT
    return {
        "vector_circles_detected": len(diams),
        "median_diameter_pt": round(med_d, 3),
        "min_diameter_pt": round(min(diams), 3),
        "max_diameter_pt": round(max(diams), 3),
        "orig_400dpi_anchor_pt": FIG06_C_ORIG_DOT_DIAM_PT,
        "relative_deviation": round(rel_err, 4),
        "tolerance": DOT_TOL_REL,
        "passed": rel_err <= DOT_TOL_REL,
    }


def check_cross_fig_scatter_dots(root: Path) -> dict:
    panels = {
        "fig06_C": root / "runs" / "panels" / "fig06" / "fig06_C.pdf",
        "fig07_L": root / "runs" / "panels" / "fig07" / "fig07_L.pdf",
        "fig07_N": root / "runs" / "panels" / "fig07" / "fig07_N.pdf",
    }
    res = {}
    meds = []
    all_indiv_ok = True
    for k, p in panels.items():
        m = measure_pdf_vector_circles(p)
        res[k] = m
        if not m.get("passed"):
            all_indiv_ok = False
        if "median_diameter_pt" in m:
            meds.append(m["median_diameter_pt"])
    spread = (max(meds) - min(meds)) / min(meds) if len(meds) == 3 and min(meds) > 0 else 1.0
    return {
        "panels": res,
        "cross_figure_relative_spread": round(spread, 4),
        "max_allowed_spread": CROSS_FIG_DOT_SPREAD_MAX,
        "passed": all_indiv_ok and len(meds) == 3 and spread <= CROSS_FIG_DOT_SPREAD_MAX,
    }


def check_fig07_j_heatmap(root: Path) -> dict:
    tsv_path = root / "data_small" / "s6_syn_tnk_fig7j_21genes.tsv"
    df = pd.read_csv(tsv_path, sep="\t")
    sub = df[(df["grouping"] == "NK_3subset") & (df["present_in_matrix"] == True)]
    n_genes = int(sub["gene"].nunique())
    n_cats = int(sub["category"].nunique())

    pdf_path = root / "runs" / "panels" / "fig07" / "fig07_J.pdf"
    doc = pymupdf.open(str(pdf_path))
    pg = doc[0]
    cell_rects = []
    for d in pg.get_drawings():
        r = d.get("rect")
        fill = d.get("fill")
        if r is None or fill is None:
            continue
        w, h = float(r.width), float(r.height)
        # Heatmap cells: ~24.4 x 24.9 pt (8.6 x 8.8 mm), exclude white page background & narrow colorbar strips
        if 15.0 <= w <= 45.0 and 15.0 <= h <= 45.0 and fill != (1.0, 1.0, 1.0):
            cell_rects.append((w, h))
    doc.close()
    if len(cell_rects) < 40:
        return {"passed": False, "error": f"Expected >=48 heatmap cells in fig07_J.pdf, found {len(cell_rects)}"}
    med_w = float(median([c[0] for c in cell_rects]))
    med_h = float(median([c[1] for c in cell_rects]))
    ar = med_w / med_h
    orig_ar = 0.88
    rel_err = abs(ar - orig_ar) / orig_ar
    return {
        "detected_genes_plotted": n_genes,
        "expected_detected_genes": 16,
        "functional_categories_covered": n_cats,
        "heatmap_cells_detected_in_pdf": len(cell_rects),
        "median_cell_pt": [round(med_w, 2), round(med_h, 2)],
        "cell_aspect_w_over_h": round(ar, 4),
        "orig_anchor_aspect": orig_ar,
        "relative_deviation": round(rel_err, 4),
        "tolerance": 0.25,
        "passed": n_genes == 16 and n_cats == 6 and len(cell_rects) >= 48 and rel_err <= 0.25,
    }


def check_fig07_k_ring_occupancy(root: Path) -> dict:
    pdf_path = root / "runs" / "panels" / "fig07" / "fig07_K.pdf"
    doc = pymupdf.open(str(pdf_path))
    pg = doc[0]
    pw, ph = float(pg.rect.width), float(pg.rect.height)
    xs, ys = [], []
    for d in pg.get_drawings():
        r = d.get("rect")
        if r is None:
            continue
        # Skip full-page white background rectangle
        if r.width > 0.95 * pw and r.height > 0.95 * ph:
            continue
        xs.extend([float(r.x0), float(r.x1)])
        ys.extend([float(r.y0), float(r.y1)])
    txt = pg.get_text("text")
    for w in pg.get_text("words"):
        xs.extend([float(w[0]), float(w[2])])
        ys.extend([float(w[1]), float(w[3])])
    doc.close()
    w_occ = (max(xs) - min(xs)) / pw if xs else 0.0
    h_occ = (max(ys) - min(ys)) / ph if ys else 0.0
    eff_occ = max(w_occ, h_occ)
    ruler_present = all(tok in txt for tok in ("0.0", "1.0", "2.0", "Disease"))
    return {
        "panel_pdf": "runs/panels/fig07/fig07_K.pdf",
        "width_occupancy": round(w_occ, 4),
        "height_occupancy": round(h_occ, 4),
        "effective_occupancy": round(eff_occ, 4),
        "target_range": [0.78, 0.88],
        "bottom_left_radial_ruler_present": ruler_present,
        "passed": 0.78 <= eff_occ <= 0.88 and ruler_present,
    }


def check_spatial_orientation_and_fig08(root: Path, spec: dict) -> dict:
    # 1. Verify exact transform presence in all 3 spatial main scripts (fig04_A, fig05_F, fig08_A)
    scripts = {
        "fig04_A": root / "src" / "panels" / "fig04" / "fig04_A.R",
        "fig05_F": root / "src" / "panels" / "fig05" / "fig05_F.R",
        "fig08_A": root / "src" / "panels" / "fig08" / "fig08_A.R",
    }
    script_checks = {}
    for k, fp in scripts.items():
        txt = fp.read_text(encoding="utf-8")
        has_horiz = ("-spatial_y" in txt and "-spatial_x" in txt) or ("jtm_visium_orient_horiz" in txt)
        script_checks[k] = has_horiz

    # 2. Compute transformed GSM7146858 horizontal bounding box & principal axis angle
    v = pd.read_csv(root / "data_small" / "s13_visium_spots_c2l.tsv.gz", sep="\t", usecols=["sample", "spatial_x", "spatial_y"])
    g8 = v[v["sample"] == "GSM7146858"]
    x_plot = -g8["spatial_y"].to_numpy(dtype=float)
    y_plot = -g8["spatial_x"].to_numpy(dtype=float)
    bbox_w = float(x_plot.max() - x_plot.min())
    bbox_h = float(y_plot.max() - y_plot.min())
    pts = np.column_stack([x_plot - x_plot.mean(), y_plot - y_plot.mean()])
    cov = np.cov(pts.T)
    eigvals, eigvecs = np.linalg.eigh(cov)
    major = eigvecs[:, int(np.argmax(eigvals))]
    angle_deg = abs(math.degrees(math.atan2(major[1], major[0])))
    if angle_deg > 90.0:
        angle_deg = 180.0 - angle_deg

    # 3. Check fig08 single-card aspect (1x2 layout) & canvas gap ratio
    f8 = spec["figures"]["fig08"]
    cw, ch = float(f8["canvas_width_in"]), float(f8["canvas_height_in"])
    pa = f8["panels"]["A"]
    single_card_w = float(pa["width_in"]) / 2.0
    single_card_h = float(pa["height_in"])
    card_ar = single_card_w / single_card_h
    orig_card_ar = 1.18
    card_ar_err = abs(card_ar - orig_card_ar) / orig_card_ar
    occupied_ratio = (float(pa["width_in"]) * float(pa["height_in"])) / (cw * ch)
    gap_ratio = 1.0 - occupied_ratio

    passed = (
        all(script_checks.values())
        and bbox_w > bbox_h
        and angle_deg <= 30.0
        and card_ar_err <= 0.20
        and gap_ratio <= 0.25
    )
    return {
        "horizontal_transform_in_scripts": script_checks,
        "GSM7146858_transformed_bbox_w": round(bbox_w, 1),
        "GSM7146858_transformed_bbox_h": round(bbox_h, 1),
        "GSM7146858_horizontal_w_gt_h": bbox_w > bbox_h,
        "GSM7146858_principal_axis_angle_deg": round(angle_deg, 2),
        "max_allowed_angle_deg": 30.0,
        "fig08_A_single_card_size_in": [round(single_card_w, 3), round(single_card_h, 3)],
        "fig08_A_single_card_aspect": round(card_ar, 4),
        "orig_card_aspect_anchor": orig_card_ar,
        "card_aspect_relative_deviation": round(card_ar_err, 4),
        "fig08_canvas_in": [cw, ch],
        "fig08_gap_and_placeholder_area_ratio": round(gap_ratio, 4),
        "max_allowed_gap_ratio": 0.25,
        "passed": passed,
    }


def check_fig06_compact_canvas(root: Path, spec: dict) -> dict:
    f6 = spec["figures"]["fig06"]
    cw, ch = float(f6["canvas_width_in"]), float(f6["canvas_height_in"])
    total_area = cw * ch
    real_area = 0.0
    placeholder_area = 0.0
    placeholder_panels = []
    for pid, pc in f6["panels"].items():
        area = float(pc["width_in"]) * float(pc["height_in"])
        sk = str(pc.get("wiki_skeleton", "")).lower()
        fn = str(pc.get("native_fn", "")).lower()
        if "placeholder" in sk or "placeholder" in fn or "make_minimal_gap_panel" in fn:
            placeholder_area += area
            placeholder_panels.append(pid)
        else:
            real_area += area
    banner_area = sum(float(b["w_in"]) * float(b["h_in"]) for b in f6.get("banners", []))
    occupied_real_ratio = (real_area + banner_area) / total_area
    gap_and_placeholder_ratio = 1.0 - occupied_real_ratio
    return {
        "canvas_in": [cw, ch],
        "rendered_real_panels": len(f6["panels"]) - len(placeholder_panels),
        "placeholder_panels_on_canvas": placeholder_panels,
        "placeholder_area_ratio": round(placeholder_area / total_area, 4),
        "occupied_real_area_ratio": round(occupied_real_ratio, 4),
        "gap_and_placeholder_area_ratio": round(gap_and_placeholder_ratio, 4),
        "max_allowed_gap_ratio": 0.25,
        "passed": len(placeholder_panels) == 0 and gap_and_placeholder_ratio <= 0.25,
    }


def check_batch1_aspect_ratios(root: Path, spec: dict) -> dict:
    rows = []
    all_ok = True
    for (fid, pid), orig_ar in BATCH1_ASPECT_ANCHORS.items():
        pdf_p = root / "runs" / "panels" / fid / f"{fid}_{pid}.pdf"
        doc = pymupdf.open(str(pdf_p))
        pg = doc[0]
        w_in, h_in = pg.rect.width / 72.0, pg.rect.height / 72.0
        doc.close()
        rep_ar = w_in / h_in
        rel_err = abs(rep_ar - orig_ar) / orig_ar
        ok = rel_err <= ASPECT_TOL_REL
        if not ok:
            all_ok = False
        rows.append({
            "panel": f"{fid}_{pid}",
            "rendered_size_in": [round(w_in, 3), round(h_in, 3)],
            "rendered_aspect": round(rep_ar, 4),
            "orig_anchor_aspect": orig_ar,
            "relative_deviation": round(rel_err, 4),
            "passed": ok,
        })
    return {
        "tolerance": ASPECT_TOL_REL,
        "panels": rows,
        "max_relative_deviation": round(max(r["relative_deviation"] for r in rows), 4),
        "passed": all_ok,
    }


def main() -> None:
    root = resolve_root()
    spec = yaml.safe_load((root / "src" / "figures" / "panel_spec.yaml").read_text(encoding="utf-8"))
    batch = 1
    if "--batch" in sys.argv:
        i = sys.argv.index("--batch")
        if i + 1 < len(sys.argv):
            batch = int(sys.argv[i + 1])

    if batch == 1:
        c_stat = scan_static_stat_tests(root, batch=1)
        c_dot = measure_pdf_vector_circles(root / "runs" / "panels" / "fig06" / "fig06_C.pdf")
        c_dot["panel_pdf"] = "runs/panels/fig06/fig06_C.pdf"
        c_gap = check_fig06_compact_canvas(root, spec)
        c_ar = check_batch1_aspect_ratios(root, spec)
        passed = bool(c_stat["passed"] and c_dot["passed"] and c_gap["passed"] and c_ar["passed"])
        report = {
            "schema_version": 1,
            "batch": "Item133_PlanA_Batch1",
            "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "passed": passed,
            "checks": {
                "static_stat_test_scan": c_stat,
                "fig06_C_vector_dot_diameter": c_dot,
                "fig06_compact_canvas_gap_ratio": c_gap,
                "batch1_panel_aspect_ratios": c_ar,
            },
        }
        out_path = root / "runs" / "visual_fidelity_gate_batch1.json"
        out_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[VISUAL_GATE B1] passed={passed} -> {out_path}")
        if not passed:
            sys.exit(1)
        return

    # Batch 2 checks (5 hard gates)
    c1_dots = check_cross_fig_scatter_dots(root)
    c2_hm   = check_fig07_j_heatmap(root)
    c3_ring = check_fig07_k_ring_occupancy(root)
    c4_sp   = check_spatial_orientation_and_fig08(root, spec)
    c5_stat = scan_static_stat_tests(root, batch=2)

    passed = bool(c1_dots["passed"] and c2_hm["passed"] and c3_ring["passed"] and c4_sp["passed"] and c5_stat["passed"])
    report = {
        "schema_version": 1,
        "batch": "Item133_PlanA_Batch2",
        "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "passed": passed,
        "checks": {
            "cross_fig_scatter_dot_parity": c1_dots,
            "fig07_J_heatmap_cell_and_gene_coverage": c2_hm,
            "fig07_K_ring_occupancy_and_ruler": c3_ring,
            "spatial_horizontal_orientation_and_fig08_compactness": c4_sp,
            "static_stat_test_scan_batch2": c5_stat,
        },
    }
    out_path = root / "runs" / "visual_fidelity_gate_batch2.json"
    out_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[VISUAL_GATE B2] passed={passed} -> {out_path}")
    print(f"  1. cross_fig_dots: spread={c1_dots['cross_figure_relative_spread']} passed={c1_dots['passed']}")
    print(f"  2. fig07_J: genes={c2_hm.get('detected_genes_plotted')}/16 cats={c2_hm.get('functional_categories_covered')}/6 ar={c2_hm.get('cell_aspect_w_over_h')} rel_err={c2_hm.get('relative_deviation')} passed={c2_hm['passed']}")
    print(f"  3. fig07_K: w_occ={c3_ring['width_occupancy']} h_occ={c3_ring['height_occupancy']} eff={c3_ring['effective_occupancy']} ruler={c3_ring['bottom_left_radial_ruler_present']} passed={c3_ring['passed']}")
    print(f"  4. spatial+fig08: GSM7146858={c4_sp['GSM7146858_transformed_bbox_w']}x{c4_sp['GSM7146858_transformed_bbox_h']} angle={c4_sp['GSM7146858_principal_axis_angle_deg']}deg card_ar={c4_sp['fig08_A_single_card_aspect']} gap={c4_sp['fig08_gap_and_placeholder_area_ratio']} passed={c4_sp['passed']}")
    print(f"  5. stat_scan_b2: new_violations={len(c5_stat['batch2_new_unapproved_violations'])} passed={c5_stat['passed']}")
    if not passed:
        sys.exit(1)


if __name__ == "__main__":
    main()
