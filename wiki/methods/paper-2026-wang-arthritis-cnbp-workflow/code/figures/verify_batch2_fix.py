#!/usr/bin/env python3
"""
Deterministic Batch 2 4-Point Fix Verification Gate -> runs/visual_fidelity_gate_batch2_fix.json
Verifies all 4 pinpoint fixes on fig04, fig07, fig08 plus zero text-vs-data overlap and live source.json SHA-256 parity.
Zero hardcoded local paths. Does NOT touch fig06/sfig06/fig05/jtm_primitives.R/Pre-Wave4 receipts.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import sys
from datetime import datetime, timezone
from pathlib import Path
from statistics import median
import pymupdf

THIS_DIR = Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

from visual_fidelity_gate_v2 import (
    ORIG_DOT_ANCHOR_PT,
    DOT_TOL_REL,
    check_panel_text_vs_data_overlap,
    extract_data_primitive_boxes,
    resolve_root,
)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()


def verify_source_json_hashes(root: Path, fids: list[str]) -> dict:
    checked = 0
    mismatches = []

    def walk(obj, ctx: str):
        nonlocal checked
        if isinstance(obj, dict):
            if "path" in obj and "sha256" in obj:
                p = root / obj["path"]
                checked += 1
                if not p.exists():
                    mismatches.append({"ctx": ctx, "path": obj["path"], "reason": "missing"})
                else:
                    live_h = sha256_file(p)
                    live_sz = p.stat().st_size
                    if live_h != obj["sha256"] or ("size_bytes" in obj and live_sz != obj["size_bytes"]):
                        mismatches.append({"ctx": ctx, "path": obj["path"], "reason": "hash_or_size_mismatch"})
            for k, v in obj.items():
                walk(v, f"{ctx}.{k}")
        elif isinstance(obj, list):
            for idx, v in enumerate(obj):
                walk(v, f"{ctx}[{idx}]")

    for fid in fids:
        sj = json.loads((root / "figures" / f"{fid}_source.json").read_text(encoding="utf-8"))
        walk(sj, fid)
    return {"figures": fids, "checked_entries": checked, "mismatch_count": len(mismatches), "mismatches": mismatches, "passed": len(mismatches) == 0}


def check_fig04_he_isomorphism(root: Path) -> dict:
    code = (root / "src" / "panels" / "fig04" / "fig04_A.R").read_text(encoding="utf-8")
    has_aperm = "aperm(im_raw, c(2, 1, 3))" in code
    has_col_rev = "im[, dim(im)[2]:1, , drop = FALSE]" in code
    has_old_row_rev = "im[dim(im)[1]:1, , , drop = FALSE]" in code
    doc = pymupdf.open(str(root / "figures" / "fig04.pdf"))
    pg = doc[0]
    pages = len(doc)
    w_in, h_in = round(pg.rect.width / 72.0, 4), round(pg.rect.height / 72.0, 4)
    doc.close()
    passed = has_aperm and has_col_rev and (not has_old_row_rev) and pages == 1
    return {
        "has_transpose": has_aperm,
        "has_col_reverse_isomorphic_to_neg_spatial_y": has_col_rev,
        "old_180deg_row_reverse_removed": not has_old_row_rev,
        "pdf_pages": pages,
        "canvas_in": [w_in, h_in],
        "passed": passed,
    }


def check_fig07_j_proxy_labels(root: Path) -> dict:
    pdf_p = root / "runs" / "panels" / "fig07" / "fig07_J.pdf"
    doc = pymupdf.open(str(pdf_p))
    pg = doc[0]
    txt = pg.get_text("text")
    # Measure heatmap cells (filled non-white rectangles around 20-30 pt)
    cells = []
    for d in pg.get_drawings():
        r = d.get("rect")
        fill = d.get("fill")
        if r and fill and fill != (1.0, 1.0, 1.0) and 18.0 <= r.width <= 32.0 and 18.0 <= r.height <= 32.0:
            cells.append((r.width, r.height, r.width / r.height))
    doc.close()

    expected_rows = ["NK_km3_c1 (NCAM1-hi)", "NK_km3_c2 (NCAM1-lo)", "NK_km3_c3 (IL7R-hi)"]
    has_rows = all(lbl in txt for lbl in expected_rows)
    has_forbidden_cd16 = ("CD16+" in txt) or ("CD16\u207A" in txt) or ("CD56+" in txt) or ("CD56\u207A" in txt)
    med_ratio = round(median([c[2] for c in cells]), 4) if cells else None
    passed = has_rows and (not has_forbidden_cd16) and len(cells) == 48 and (med_ratio is not None and 0.80 <= med_ratio <= 1.20)
    return {
        "expected_proxy_row_labels": expected_rows,
        "all_proxy_labels_present": has_rows,
        "no_cd16_phenotype_claim_on_7J": not has_forbidden_cd16,
        "heatmap_cell_count": len(cells),
        "median_cell_aspect_ratio": med_ratio,
        "passed": passed,
    }


def check_fig07_k_common_scale_ruler(root: Path) -> dict:
    code = (root / "src" / "panels" / "fig07" / "fig07_K.R").read_text(encoding="utf-8")
    has_common_ylim = ("ymax_common" in code) and (code.count("ylim = c(0, ymax_common)") == 3)
    has_circos_yaxis = code.count("circlize::circos.yaxis(") == 3
    no_hardcoded_ruler = "r_ticks <- seq(-1.00" not in code
    doc = pymupdf.open(str(root / "runs" / "panels" / "fig07" / "fig07_K.pdf"))
    pg = doc[0]
    txt = pg.get_text("text")
    has_scale_ticks = ("2.5" in txt) and ("5" in txt) and ("0" in txt) and ("Common Disease R(o/e)" in txt)
    doc.close()
    passed = has_common_ylim and has_circos_yaxis and no_hardcoded_ruler and has_scale_ticks
    return {
        "unified_3track_common_ylim": has_common_ylim,
        "native_circos_yaxis_count": code.count("circlize::circos.yaxis("),
        "hardcoded_fake_ruler_removed": no_hardcoded_ruler,
        "scale_ticks_rendered_in_pdf": has_scale_ticks,
        "passed": passed,
    }


def check_fig08_a_label_outside_green_border(root: Path) -> dict:
    doc = pymupdf.open(str(root / "figures" / "fig08.pdf"))
    pg = doc[0]
    # Find panel label "A" bbox near top-left
    a_bbox = None
    for blk in pg.get_text("dict").get("blocks", []):
        if blk.get("type") != 0:
            continue
        for ln in blk.get("lines", []):
            txt = "".join(sp.get("text", "") for sp in ln.get("spans", [])).strip()
            if txt == "A" and ln["bbox"][0] < 40.0 and ln["bbox"][1] < 40.0:
                a_bbox = [round(float(v), 2) for v in ln["bbox"]]
                break
    # Find left green card border rect (stroke color near #2E7D41 -> g > r and g > b, width > 350 pt)
    green_rects = []
    for d in pg.get_drawings():
        r = d.get("rect")
        col = d.get("color")
        if r and col and len(col) >= 3 and col[1] > col[0] + 0.15 and col[1] > col[2] + 0.10 and r.width > 300.0 and r.height > 250.0:
            green_rects.append([round(float(r.x0), 2), round(float(r.y0), 2), round(float(r.x1), 2), round(float(r.y1), 2)])
    doc.close()
    green_rects.sort(key=lambda b: b[0])
    left_card = green_rects[0] if green_rects else None
    gap_pt = round(left_card[0] - a_bbox[2], 2) if (a_bbox and left_card) else None
    passed = (a_bbox is not None) and (left_card is not None) and (gap_pt is not None) and (gap_pt >= 6.0)
    return {
        "panel_A_bbox_pt": a_bbox,
        "left_green_card_border_pt": left_card,
        "horizontal_white_gap_pt": gap_pt,
        "passed": passed,
    }


def check_fig07_scatter_parity(root: Path) -> dict:
    res = {}
    all_ok = True
    for pid in ("L", "N"):
        rel_pdf = f"runs/panels/fig07/fig07_{pid}.pdf"
        pdf_p = root / rel_pdf
        ov = check_panel_text_vs_data_overlap(root, rel_pdf)
        doc = pymupdf.open(str(pdf_p))
        prims = extract_data_primitive_boxes(doc[0])
        doc.close()
        diams = [p["diam_pt"] for p in prims if p["kind"] == "scatter_circle"]
        med_d = round(median(diams), 3) if diams else None
        rel_dev = round(abs(med_d - ORIG_DOT_ANCHOR_PT) / ORIG_DOT_ANCHOR_PT, 4) if med_d else 1.0
        ok = ov["passed"] and (med_d is not None) and (rel_dev <= DOT_TOL_REL)
        res[f"fig07_{pid}"] = {
            "overlap_count": ov["overlap_count"],
            "stat_labels_checked": ov["stat_labels_checked"],
            "dot_count": len(diams),
            "median_diam_pt": med_d,
            "rel_dev_vs_orig_anchor": rel_dev,
            "passed": ok,
        }
        if not ok:
            all_ok = False
    return {"panels": res, "passed": all_ok}


def main() -> None:
    root = resolve_root()
    checks = {
        "fix1_fig04_he_isomorphism": check_fig04_he_isomorphism(root),
        "fix2_fig07_J_honest_proxy_subclusters": check_fig07_j_proxy_labels(root),
        "fix3_fig07_K_common_scale_true_ruler": check_fig07_k_common_scale_ruler(root),
        "fix4_fig08_A_label_outside_green_border": check_fig08_a_label_outside_green_border(root),
        "text_vs_data_overlap": {
            "fig04_A": check_panel_text_vs_data_overlap(root, "runs/panels/fig04/fig04_A.pdf"),
            "fig07_L": check_panel_text_vs_data_overlap(root, "runs/panels/fig07/fig07_L.pdf"),
            "fig07_M": check_panel_text_vs_data_overlap(root, "runs/panels/fig07/fig07_M.pdf"),
            "fig07_N": check_panel_text_vs_data_overlap(root, "runs/panels/fig07/fig07_N.pdf"),
            "fig08_A": check_panel_text_vs_data_overlap(root, "runs/panels/fig08/fig08_A.pdf"),
        },
        "fig07_scatter_dot_parity": check_fig07_scatter_parity(root),
        "source_json_live_sha256": verify_source_json_hashes(root, ["fig04", "fig07", "fig08"]),
    }
    ov_total = sum(v["overlap_count"] for v in checks["text_vs_data_overlap"].values())
    checks["text_vs_data_overlap"]["total_overlaps"] = ov_total
    checks["text_vs_data_overlap"]["passed"] = (ov_total == 0)

    overall = all(v["passed"] for v in checks.values())
    out = {
        "schema_version": 2,
        "mode": "batch2_4point_fix",
        "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "passed": overall,
        "checks": checks,
    }
    out_p = root / "runs" / "visual_fidelity_gate_batch2_fix.json"
    out_p.write_text(json.dumps(out, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(out, indent=2, ensure_ascii=False))
    if not overall:
        sys.exit(1)


if __name__ == "__main__":
    main()
