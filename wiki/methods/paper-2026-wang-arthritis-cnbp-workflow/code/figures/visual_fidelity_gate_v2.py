#!/usr/bin/env python3
"""
Deterministic Visual Fidelity & Anti-Overlap Gate v2 (Plan A - Pre-Wave 4 & Wave 4).
Zero hardcoded local paths. Does NOT modify visual_fidelity_gate.py or Batch 1/2 receipts.

Hard gates enforced:
  1. text_vs_data_overlap: extracts statistical annotation text bboxes (P =, P <, FDR =, R =, r =)
     from vector PDFs via PyMuPDF and verifies ZERO geometric intersection with true data primitives
     (Bezier scatter circles, violin/KDE filled polygons, curves, boxplots) plus single-legend check.
  2. strict_zero_new_stats: enforces 0 calls to wilcox.test / t.test / cor.test / chisq.test /
     fisher.test / kruskal.test across src/panels/sfig08..13/*.R (and Pre-Wave 4 target scripts).
  3. primitive_and_layout_parity: verifies scatter dot diameter parity (<= 15% vs 400-DPI anchor),
     compact canvas gap/placeholder ratio (<= 25%), and Wave 4 per-figure checks via --wave4.

Usage:
  python visual_fidelity_gate_v2.py --mode prewave4        -> runs/visual_fidelity_gate_v2_prewave4.json
  python visual_fidelity_gate_v2.py --mode wave4 --figs sfig08,sfig09,... -> runs/visual_fidelity_gate_v2_wave4.json
"""
from __future__ import annotations

import json
import os
import re
import sys
from datetime import datetime, timezone
from pathlib import Path
from statistics import median
import yaml
import pymupdf


STAT_FN_PAT = re.compile(r"\b(wilcox\.test|t\.test|cor\.test|chisq\.test|fisher\.test|kruskal\.test)\s*\(")
STAT_LABEL_PAT = re.compile(r"(\bP\s*[=<]|\bFDR\s*=|\bR\s*=|\br\s*=)")
ORIG_DOT_ANCHOR_PT = 7.06
DOT_TOL_REL = 0.15


def resolve_root() -> Path:
    env = os.environ.get("PAPER_ROOT", "").strip()
    if env and Path(env).is_dir():
        return Path(env).resolve()
    return Path(__file__).resolve().parents[2]


def rect_intersects(a: tuple[float, float, float, float], b: tuple[float, float, float, float], pad: float = 0.3) -> bool:
    return not (
        a[2] + pad <= b[0]
        or b[2] + pad <= a[0]
        or a[3] + pad <= b[1]
        or b[3] + pad <= a[1]
    )


def extract_stat_text_boxes(pg: pymupdf.Page) -> list[dict]:
    boxes = []
    td = pg.get_text("dict")
    for blk in td.get("blocks", []):
        if blk.get("type") != 0:
            continue
        for ln in blk.get("lines", []):
            txt = "".join(sp.get("text", "") for sp in ln.get("spans", [])).strip()
            if not txt:
                continue
            if STAT_LABEL_PAT.search(txt):
                bb = ln["bbox"]
                boxes.append({"text": txt, "bbox": [round(float(v), 2) for v in bb]})
    return boxes


def extract_data_primitive_boxes(pg: pymupdf.Page) -> list[dict]:
    pw, ph = float(pg.rect.width), float(pg.rect.height)
    prims = []
    for d in pg.get_drawings():
        r = d.get("rect")
        if r is None:
            continue
        w, h = float(r.width), float(r.height)
        items = d.get("items", [])
        fill = d.get("fill")
        col = d.get("color")
        # Ignore full-page white backgrounds & wide header banners
        if w > 0.85 * pw or h > 0.90 * ph:
            continue
        if fill == (1.0, 1.0, 1.0) and col is None:
            continue
        # Ignore small bottom legend swatches (bottom 14% of page)
        if r.y0 > 0.86 * ph and w <= 16.0 and h <= 16.0:
            continue

        # 1. Cairo 2-arc Bezier circle (exact true bbox is centered square of side min(w,h))
        if items and all(it and it[0] == "c" for it in items):
            if len(items) == 2 and 2.5 <= min(w, h) <= 15.0:
                ratio = max(w, h) / max(min(w, h), 1e-6)
                if 1.25 <= ratio <= 1.42:
                    diam = min(w, h)
                    cx, cy = 0.5 * (r.x0 + r.x1), 0.5 * (r.y0 + r.y1)
                    prims.append({
                        "kind": "scatter_circle",
                        "diam_pt": diam,
                        "bbox": [cx - 0.5 * diam, cy - 0.5 * diam, cx + 0.5 * diam, cy + 0.5 * diam],
                    })
                    continue
            if len(items) == 4 and 2.5 <= w <= 15.0 and abs(w - h) <= 0.6:
                diam = 0.5 * (w + h)
                prims.append({"kind": "scatter_circle", "diam_pt": diam, "bbox": [float(r.x0), float(r.y0), float(r.x1), float(r.y1)]})
                continue

        # 2. Filled violin / KDE / density / ribbon polygons (>= 12 vertices, non-white fill)
        if fill is not None and fill != (1.0, 1.0, 1.0) and len(items) >= 12:
            # Exclude wide flat title banners (h < 18 pt and w > 80 pt)
            if not (h < 18.0 and w > 80.0):
                prims.append({"kind": "filled_polygon", "bbox": [float(r.x0), float(r.y0), float(r.x1), float(r.y1)]})
                continue

        # 3. Boxplot bodies & multi-segment data curves (ignore 1-segment axis/tick lines)
        if len(items) >= 4 and not (w < 1.5 or h < 1.5):
            if fill is not None and fill != (1.0, 1.0, 1.0) and w <= 0.40 * pw and h <= 0.70 * ph:
                prims.append({"kind": "box_or_bar", "bbox": [float(r.x0), float(r.y0), float(r.x1), float(r.y1)]})
            elif col is not None and len(items) >= 8:
                prims.append({"kind": "curve", "bbox": [float(r.x0), float(r.y0), float(r.x1), float(r.y1)]})
    return prims


def check_panel_text_vs_data_overlap(root: Path, rel_pdf: str) -> dict:
    pdf_path = root / rel_pdf
    if not pdf_path.exists():
        return {"panel_pdf": rel_pdf, "passed": False, "error": f"Missing {rel_pdf}"}
    doc = pymupdf.open(str(pdf_path))
    pg = doc[0]
    stat_boxes = extract_stat_text_boxes(pg)
    prims = extract_data_primitive_boxes(pg)
    doc.close()

    overlaps = []
    for sb in stat_boxes:
        sbb = tuple(sb["bbox"])
        for pr in prims:
            pbb = tuple(pr["bbox"])
            if rect_intersects(sbb, pbb, pad=0.3):
                overlaps.append({
                    "label": sb["text"],
                    "label_bbox": sb["bbox"],
                    "primitive_kind": pr["kind"],
                    "primitive_bbox": [round(v, 2) for v in pbb],
                })
    return {
        "panel_pdf": rel_pdf,
        "stat_labels_checked": len(stat_boxes),
        "data_primitives_checked": len(prims),
        "overlap_count": len(overlaps),
        "overlaps": overlaps[:10],
        "passed": len(stat_boxes) > 0 and len(overlaps) == 0,
    }


def check_sfig06_h_single_legend(root: Path) -> dict:
    pdf_path = root / "runs" / "panels" / "sfig06" / "sfig06_H.pdf"
    doc = pymupdf.open(str(pdf_path))
    pg = doc[0]
    ph = float(pg.rect.height)
    bottom_lines = []
    for blk in pg.get_text("dict").get("blocks", []):
        if blk.get("type") != 0:
            continue
        for ln in blk.get("lines", []):
            if ln["bbox"][1] >= 0.85 * ph:
                txt = "".join(sp.get("text", "") for sp in ln.get("spans", [])).strip()
                if txt:
                    bottom_lines.append(txt)
    doc.close()
    joined = " | ".join(bottom_lines)
    mac_cnt = joined.count("macrophage")
    tnk_cnt = joined.count("T/NK cell")
    return {
        "panel_pdf": "runs/panels/sfig06/sfig06_H.pdf",
        "bottom_legend_lines": bottom_lines,
        "macrophage_legend_entries": mac_cnt,
        "tnk_legend_entries": tnk_cnt,
        "passed": mac_cnt == 1 and tnk_cnt == 1,
    }


def check_strict_zero_new_stats(root: Path, extra_scripts: list[str]) -> dict:
    targets = list(extra_scripts)
    for fig_i in range(8, 14):
        d = root / "src" / "panels" / f"sfig{fig_i:02d}"
        if d.is_dir():
            for fp in sorted(d.glob("*.R")):
                targets.append(fp.relative_to(root).as_posix())
    targets = sorted(set(targets))
    violations = []
    for rel in targets:
        fp = root / rel
        if not fp.exists():
            continue
        for lineno, line in enumerate(fp.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
            code = line.split("#", 1)[0]
            for m in STAT_FN_PAT.finditer(code):
                violations.append({"script": rel, "line": lineno, "fn": m.group(1)})
    return {
        "checked_scripts_count": len(targets),
        "checked_scripts": targets,
        "violation_count": len(violations),
        "violations": violations,
        "passed": len(violations) == 0,
    }


def check_dot_and_gap_parity(root: Path, spec: dict, fig_ids: list[str]) -> dict:
    out = {}
    all_ok = True
    for fid in fig_ids:
        if fid not in spec.get("figures", {}):
            continue
        fs = spec["figures"][fid]
        cw, ch = float(fs["canvas_width_in"]), float(fs["canvas_height_in"])
        total = cw * ch
        real_area = sum(float(pc["width_in"]) * float(pc["height_in"]) for pc in fs["panels"].values())
        ban_area = sum(float(b["w_in"]) * float(b["h_in"]) for b in fs.get("banners", []))
        gap_ratio = 1.0 - (real_area + ban_area) / total
        ok_gap = gap_ratio <= 0.25
        if not ok_gap:
            all_ok = False
        entry = {
            "canvas_in": [cw, ch],
            "gap_and_placeholder_area_ratio": round(gap_ratio, 4),
            "gap_passed": ok_gap,
        }
        if fid == "fig06":
            doc = pymupdf.open(str(root / "runs" / "panels" / "fig06" / "fig06_C.pdf"))
            prims = extract_data_primitive_boxes(doc[0])
            doc.close()
            diams = [p["diam_pt"] for p in prims if p["kind"] == "scatter_circle"]
            med_d = float(median(diams)) if diams else 0.0
            rel_err = abs(med_d - ORIG_DOT_ANCHOR_PT) / ORIG_DOT_ANCHOR_PT
            ok_dot = len(diams) >= 50 and rel_err <= DOT_TOL_REL
            if not ok_dot:
                all_ok = False
            entry["fig06_C_dot_count"] = len(diams)
            entry["fig06_C_median_diam_pt"] = round(med_d, 3)
            entry["fig06_C_dot_rel_dev"] = round(rel_err, 4)
            entry["fig06_C_dot_passed"] = ok_dot
        if fid == "sfig11":
            # Measure S11G vs S11H point-cloud raster bbox 1:1 parity & S11O dual boxplot frame narrow-portrait ratio
            gh_boxes = {}
            for pid in ("G", "H"):
                gp = root / "runs" / "panels" / "sfig11" / f"sfig11_{pid}.pdf"
                if gp.exists():
                    doc = pymupdf.open(str(gp))
                    imgs = doc[0].get_image_info(xrefs=True)
                    doc.close()
                    if imgs:
                        # Largest embedded point-cloud raster layer
                        imgs.sort(key=lambda im: (im["bbox"][2] - im["bbox"][0]) * (im["bbox"][3] - im["bbox"][1]), reverse=True)
                        bb = imgs[0]["bbox"]
                        gh_boxes[pid] = [round(float(bb[2] - bb[0]), 2), round(float(bb[3] - bb[1]), 2)]
            if "G" in gh_boxes and "H" in gh_boxes:
                gw, gh_h = gh_boxes["G"]
                hw, hh_h = gh_boxes["H"]
                w_rel = abs(gw - hw) / max(gw, hw, 1e-6)
                h_rel = abs(gh_h - hh_h) / max(gh_h, hh_h, 1e-6)
                ok_gh = (w_rel <= 0.01) and (h_rel <= 0.01)
                if not ok_gh:
                    all_ok = False
                entry["sfig11_G_raster_wh_pt"] = gh_boxes["G"]
                entry["sfig11_H_raster_wh_pt"] = gh_boxes["H"]
                entry["sfig11_GH_width_rel_diff"] = round(w_rel, 5)
                entry["sfig11_GH_height_rel_diff"] = round(h_rel, 5)
                entry["sfig11_GH_projection_parity_passed"] = ok_gh
            o_pdf = root / "runs" / "panels" / "sfig11" / "sfig11_O.pdf"
            if o_pdf.exists():
                doc = pymupdf.open(str(o_pdf))
                pg = doc[0]
                seen_frames = {}
                for d in pg.get_drawings():
                    r = d.get("rect")
                    if r and d.get("color") is not None and 50.0 <= r.width <= 300.0 and 100.0 <= r.height <= 220.0:
                        key = (round(float(r.x0), 1), round(float(r.y0), 1))
                        seen_frames[key] = (round(float(r.width), 2), round(float(r.height), 2))
                doc.close()
                f_list = [seen_frames[k] for k in sorted(seen_frames.keys())]
                aspects = [round(w / max(h, 1e-6), 4) for w, h in f_list]
                ok_o = (len(f_list) == 2) and all(0.65 <= a <= 0.95 for a in aspects)
                if not ok_o:
                    all_ok = False
                entry["sfig11_O_slice_frames_wh_pt"] = [[w, h] for w, h in f_list]
                entry["sfig11_O_slice_aspects_w_over_h"] = aspects
                entry["sfig11_O_aspect_passed"] = ok_o
        if fid == "sfig12":
            # Measure S12K effective inner plot-frame aspect ratio (w/h) & S12I/J scatter dot diameter parity
            k_pdf = root / "runs" / "panels" / "sfig12" / "sfig12_K.pdf"
            if k_pdf.exists():
                doc = pymupdf.open(str(k_pdf))
                pg = doc[0]
                frame_boxes = []
                for d in pg.get_drawings():
                    r = d.get("rect")
                    col = d.get("color")
                    if r and col is not None and 50.0 <= r.width <= pg.rect.width * 0.95 and 100.0 <= r.height <= pg.rect.height * 0.92:
                        frame_boxes.append((r.width * r.height, float(r.width), float(r.height)))
                doc.close()
                if frame_boxes:
                    frame_boxes.sort(reverse=True)
                    _, fw, fh = frame_boxes[0]
                    asp = fw / max(fh, 1e-6)
                    ok_k = 0.50 <= asp <= 0.85
                    if not ok_k:
                        all_ok = False
                    entry["sfig12_K_plot_box_pt"] = [round(fw, 2), round(fh, 2)]
                    entry["sfig12_K_plot_aspect_w_over_h"] = round(asp, 4)
                    entry["sfig12_K_aspect_passed"] = ok_k
            for sp_pid in ("I", "J"):
                sp_pdf = root / "runs" / "panels" / "sfig12" / f"sfig12_{sp_pid}.pdf"
                if sp_pdf.exists():
                    doc = pymupdf.open(str(sp_pdf))
                    prims = extract_data_primitive_boxes(doc[0])
                    doc.close()
                    diams = [p["diam_pt"] for p in prims if p["kind"] == "scatter_circle"]
                    med_d = float(median(diams)) if diams else 0.0
                    rel_err = abs(med_d - ORIG_DOT_ANCHOR_PT) / ORIG_DOT_ANCHOR_PT
                    ok_d = len(diams) >= 50 and rel_err <= DOT_TOL_REL
                    if not ok_d:
                        all_ok = False
                    entry[f"sfig12_{sp_pid}_dot_count"] = len(diams)
                    entry[f"sfig12_{sp_pid}_median_diam_pt"] = round(med_d, 3)
                    entry[f"sfig12_{sp_pid}_dot_passed"] = ok_d
        out[fid] = entry
    return {"figures": out, "passed": all_ok}


def main() -> None:
    root = resolve_root()
    spec = yaml.safe_load((root / "src" / "figures" / "panel_spec.yaml").read_text(encoding="utf-8"))
    w4_spec_path = root / "src" / "figures" / "panel_spec_wave4.yaml"
    if w4_spec_path.exists():
        w4_spec = yaml.safe_load(w4_spec_path.read_text(encoding="utf-8"))
        spec.setdefault("figures", {}).update(w4_spec.get("figures", {}))
    w4b_spec_path = root / "src" / "figures" / "panel_spec_wave4b.yaml"
    if w4b_spec_path.exists():
        w4b_spec = yaml.safe_load(w4b_spec_path.read_text(encoding="utf-8"))
        spec.setdefault("figures", {}).update(w4b_spec.get("figures", {}))
    w4bf_spec_path = root / "src" / "figures" / "panel_spec_wave4b_fix.yaml"
    if w4bf_spec_path.exists():
        w4bf_spec = yaml.safe_load(w4bf_spec_path.read_text(encoding="utf-8"))
        spec.setdefault("figures", {}).update(w4bf_spec.get("figures", {}))
    w4bs11_spec_path = root / "src" / "figures" / "panel_spec_wave4b_sfig11_fix.yaml"
    if w4bs11_spec_path.exists():
        w4bs11_spec = yaml.safe_load(w4bs11_spec_path.read_text(encoding="utf-8"))
        spec.setdefault("figures", {}).update(w4bs11_spec.get("figures", {}))

    mode = "prewave4"
    if "--mode" in sys.argv:
        i = sys.argv.index("--mode")
        if i + 1 < len(sys.argv):
            mode = sys.argv[i + 1].strip().lower()

    if mode == "prewave4":
        ov_6c = check_panel_text_vs_data_overlap(root, "runs/panels/fig06/fig06_C.pdf")
        ov_6e = check_panel_text_vs_data_overlap(root, "runs/panels/fig06/fig06_E.pdf")
        leg_s6h = check_sfig06_h_single_legend(root)
        zero_st = check_strict_zero_new_stats(root, [
            "src/panels/fig06/fig06_C.R",
            "src/panels/fig06/fig06_E.R",
            "src/panels/sfig06/sfig06_H.R",
        ])
        parity = check_dot_and_gap_parity(root, spec, ["fig06", "sfig06"])
        passed = bool(ov_6c["passed"] and ov_6e["passed"] and leg_s6h["passed"] and zero_st["passed"] and parity["passed"])
        report = {
            "schema_version": 2,
            "mode": "prewave4",
            "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "passed": passed,
            "checks": {
                "text_vs_data_overlap": {
                    "fig06_C": ov_6c,
                    "fig06_E": ov_6e,
                    "total_overlaps": ov_6c["overlap_count"] + ov_6e["overlap_count"],
                    "passed": ov_6c["passed"] and ov_6e["passed"],
                },
                "sfig06_H_single_legend": leg_s6h,
                "strict_zero_new_stats": zero_st,
                "primitive_and_layout_parity": parity,
            },
        }
        out_path = root / "runs" / "visual_fidelity_gate_v2_prewave4.json"
        out_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[VISUAL_GATE_V2 prewave4] passed={passed} -> {out_path}")
        print(f"  fig06_C overlap={ov_6c['overlap_count']} (labels={ov_6c['stat_labels_checked']}, prims={ov_6c['data_primitives_checked']})")
        print(f"  fig06_E overlap={ov_6e['overlap_count']} (labels={ov_6e['stat_labels_checked']}, prims={ov_6e['data_primitives_checked']})")
        print(f"  sfig06_H single_legend: mac={leg_s6h['macrophage_legend_entries']}, tnk={leg_s6h['tnk_legend_entries']} passed={leg_s6h['passed']}")
        print(f"  strict_zero_new_stats: violations={zero_st['violation_count']} passed={zero_st['passed']}")
        print(f"  fig06_C dot={parity['figures']['fig06']['fig06_C_median_diam_pt']} pt, gap={parity['figures']['fig06']['gap_and_placeholder_area_ratio']}")
        if not passed:
            sys.exit(1)
        return

    # Generic Wave 4 mode (--mode wave4 --figs sfig08 sfig09 sfig13 [--out runs/visual_fidelity_gate_v2_wave4a.json])
    figs = ["sfig08", "sfig09", "sfig10", "sfig11", "sfig12", "sfig13"]
    if "--figs" in sys.argv:
        i = sys.argv.index("--figs")
        collected = []
        j = i + 1
        while j < len(sys.argv) and not sys.argv[j].startswith("--"):
            for tok in sys.argv[j].split(","):
                if tok.strip():
                    collected.append(tok.strip())
            j += 1
        if collected:
            figs = collected

    out_rel = "runs/visual_fidelity_gate_v2_wave4.json"
    if "--out" in sys.argv:
        k = sys.argv.index("--out")
        if k + 1 < len(sys.argv):
            out_rel = sys.argv[k + 1].strip()

    ov_results = {}
    ov_ok = True
    for fid in figs:
        if fid not in spec.get("figures", {}):
            continue
        for pid in spec["figures"][fid]["panels"].keys():
            rel = f"runs/panels/{fid}/{fid}_{pid}.pdf"
            r = check_panel_text_vs_data_overlap(root, rel)
            # Panels without stat labels are fine (0 overlaps); fail only if overlap_count > 0
            r["passed"] = (r.get("overlap_count", 1) == 0 and "error" not in r)
            if not r["passed"]:
                ov_ok = False
            ov_results[f"{fid}_{pid}"] = r

    # Check strict_zero_new_stats across target Wave 4 figures' R scripts
    w4_scripts = []
    for fid in figs:
        d = root / "src" / "panels" / fid
        if d.is_dir():
            for fp in sorted(d.glob("*.R")):
                w4_scripts.append(fp.relative_to(root).as_posix())
    zero_st = check_strict_zero_new_stats(root, w4_scripts)
    parity = check_dot_and_gap_parity(root, spec, figs)
    passed = bool(ov_ok and zero_st["passed"] and parity["passed"] and len(ov_results) > 0)
    report = {
        "schema_version": 2,
        "mode": "wave4",
        "figs": figs,
        "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "passed": passed,
        "checks": {
            "text_vs_data_overlap": {
                "panels": ov_results,
                "total_overlaps": sum(v.get("overlap_count", 0) for v in ov_results.values()),
                "passed": ov_ok,
            },
            "strict_zero_new_stats": zero_st,
            "primitive_and_layout_parity": parity,
        },
    }
    out_path = Path(out_rel) if Path(out_rel).is_absolute() else (root / out_rel)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[VISUAL_GATE_V2 wave4] passed={passed} -> {out_path}")
    if not passed:
        sys.exit(1)


if __name__ == "__main__":
    main()
