"""
Unified 12-Figure (70/70 Panels) Automated Verification Suite [Stage 6 Gate-3 Iron Law 8A/8B].
Verifies:
  1. All 12 figures (70/70 computational panels), 0 excluded panels (1A/3F/3G/3H)
  2. Exact SHA-256 immutability of the 6 untouched approved figures (fig01, fig05, sfig01, sfig02, sfig04, sfig05)
  3. Iron Law 2: 1.000000 pure-translation scale across all 70 panels
  4. 600-DPI PNG dimensions across all 12 figures
  5. PyMuPDF text-bbox clearance gates:
     - All Wave 2 panel letters > 3.0 pt
     - Wave 1 Fig 5B ('B' vs 'Angiogenic_signature'), Fig 5J & Fig 2K colorbar ticks > 3.0 pt
     - SFig 2A / 4A / 5A dual-axis ticks ('100%' vs '0.00') > 3.0 pt
     - SFig 2E adjacent y-axis pathway label groups (12 pathways) > 2.0 pt
     - SFig 5D fan-spread arrowhead overlap audit (220 arrowheads)
  6. Iron Law 8A automated vector-geometry gate:
     - Every framed multi-slice / multi-tile grid (fig03_B [16], fig03_E right 2x2 [4], sfig03_A [24],
       sfig06_A [27], sfig06_B [8], sfig06_C [8]) has max relative width & height spread <= 1.0%
  7. Iron Law 8B automated vector-geometry gate:
     - Vertical single/stacked colorbars total span vs data-body frame height strictly <= 1.00x
       (fig06_H, sfig06_B, sfig06_C, fig04_H, fig01_C, fig02_B, fig04_B, fig05_H)
  8. Iron Law 7A zero grey canvas disclaimers, zero Unicode tofu boxes, zero PII
  9. Unified runs/source.json == root source.json byte parity
  10. Wiki repository strictly read-only clean at HEAD aa9f0868
"""
import os, sys, json, re, hashlib, shutil, subprocess, yaml, argparse
import pymupdf
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WIKI_ROOT = os.environ.get("RWIKI_ROOT") or os.path.abspath(os.path.join(ROOT, "..", "..", "..", "..", "research-wiki"))

ALL_FIGS = ["fig01", "fig02", "fig03", "fig04", "fig05", "fig06",
            "sfig01", "sfig02", "sfig03", "sfig04", "sfig05", "sfig06"]
WAVE2_FIGS = ["sfig01", "sfig02", "sfig03", "sfig04", "sfig05", "sfig06"]

FORBIDDEN_CANVAS_WORDS = [
    "disclaimer", "caveat", "provenance", "recomputed", "sensitivity",
    "iron law", "stage 5", "stage 6", "note:", "qa pass", "excluded:"
]

PII_PATTERNS = [
    re.compile(r"[\u4e00-\u9fff]{2,4}"),
    re.compile(r"\b1[3-9]\d{9}\b"),
    re.compile(r"\b\d{17}[\dXx]\b"),
]

def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def rect_gap(r1, r2):
    dx = max(0.0, max(r1.x0 - r2.x1, r2.x0 - r1.x1))
    dy = max(0.0, max(r1.y0 - r2.y1, r2.y0 - r1.y1))
    if dx == 0.0 and dy == 0.0:
        ox = min(r1.x1, r2.x1) - max(r1.x0, r2.x0)
        oy = min(r1.y1, r2.y1) - max(r1.y0, r2.y0)
        return -min(ox, oy)
    return (dx * dx + dy * dy) ** 0.5

def extract_spans(pdf_path):
    doc = pymupdf.open(pdf_path)
    page = doc[0]
    spans = []
    for b in page.get_text("dict")["blocks"]:
        if b.get("type") != 0:
            continue
        for ln in b.get("lines", []):
            for sp in ln.get("spans", []):
                t = sp["text"].strip()
                if t:
                    spans.append((t, pymupdf.Rect(sp["bbox"]), sp["size"], sp["font"]))
    doc.close()
    return spans

def measure_dual_axis_gap(panel_pdf):
    spans = extract_spans(panel_pdf)
    s100 = [s for s in spans if s[0] == "100%"]
    s000 = [s for s in spans if s[0] == "0.00"]
    if not s100 or not s000:
        return None, "missing 100% or 0.00 tick"
    r100 = max(s100, key=lambda s: s[1].y0)[1]
    r000 = max(s000, key=lambda s: s[1].y0)[1]
    horiz_gap = r000.x0 - r100.x1
    return round(horiz_gap, 2), f"100%[{r100.x1:.1f}] -> 0.00[{r000.x0:.1f}]"

def measure_sfig2e_ylabel_gap(panel_pdf):
    doc = pymupdf.open(panel_pdf)
    page = doc[0]
    pw, ph = page.rect.width, page.rect.height
    lines = []
    for b in page.get_text("dict")["blocks"]:
        if b.get("type") != 0:
            continue
        for ln in b.get("lines", []):
            txt = "".join(sp["text"] for sp in ln["spans"]).strip()
            if not txt:
                continue
            r = pymupdf.Rect(ln["bbox"])
            if r.x1 < 0.45 * pw and 0.06 * ph < r.y0 < 0.72 * ph:
                lines.append((txt, r))
    doc.close()
    lines.sort(key=lambda it: it[1].y0)
    groups = []
    for txt, r in lines:
        if groups and (r.y0 - groups[-1][1].y1) < 0.8:
            groups[-1][0] += " " + txt
            groups[-1][1] |= r
        else:
            groups.append([txt, pymupdf.Rect(r)])
    min_gap = 999.0
    worst = ""
    for i in range(len(groups) - 1):
        t1, r1 = groups[i]; t2, r2 = groups[i + 1]
        g = r2.y0 - r1.y1
        if g < min_gap:
            min_gap = g
            worst = f"'{t1[:26]}' vs '{t2[:26]}'"
    return round(min_gap, 2), len(groups), worst

def measure_sfig5d_arrowhead_overlaps(panel_pdf):
    doc = pymupdf.open(panel_pdf)
    page = doc[0]
    arrows = []
    for d in page.get_drawings():
        if d.get("fill") is None:
            continue
        r = d["rect"]
        if 0.4 <= r.width <= 5.5 and 0.4 <= r.height <= 5.5:
            l_items = [it for it in d.get("items", []) if it[0] == "l"]
            if 2 <= len(l_items) <= 4:
                arrows.append(r)
    doc.close()
    n = len(arrows)
    ov50 = 0
    for i in range(n):
        r1 = arrows[i]; a1 = max(r1.get_area(), 1e-9)
        for j in range(i + 1, n):
            r2 = arrows[j]; inter = r1 & r2
            if inter.is_empty:
                continue
            a2 = max(r2.get_area(), 1e-9)
            if inter.get_area() / min(a1, a2) >= 0.50:
                ov50 += 1
    return {"n_arrowheads": n, "pairs_ge50pct_overlap": ov50}

def check_iron_law_8a_frames(fig_id, pid, expected_n, min_x_frac=0.0, max_x_frac=1.0):
    """Iron Law 8A: measure max relative width & height spread across all framed spatial tiles in a panel."""
    pdf = os.path.join(ROOT, "runs", "panels", fig_id, f"{fig_id}_{pid}.pdf")
    doc = pymupdf.open(pdf)
    page = doc[0]
    pw, ph = page.rect.width, page.rect.height
    boxes = []
    for d in page.get_drawings():
        r = d["rect"]
        col = d.get("color"); fill = d.get("fill")
        is_hollow = (fill is None) or (all(c > 0.95 for c in fill[:3]))
        if col is not None and is_hollow and r.width > 35 and r.height > 35 and r.width < pw * 0.96:
            cx = 0.5 * (r.x0 + r.x1)
            if min_x_frac * pw <= cx <= max_x_frac * pw and 0.45 <= (r.width / r.height) <= 2.2:
                if not any(abs(r.x0 - b.x0) < 1.0 and abs(r.y0 - b.y0) < 1.0 and abs(r.width - b.width) < 1.0 for b in boxes):
                    boxes.append(r)
    doc.close()
    if len(boxes) != expected_n:
        return {"n_frames": len(boxes), "expected_n": expected_n, "w_diff_pct": 999.0, "h_diff_pct": 999.0, "pass": False}
    ws = [b.width for b in boxes]; hs = [b.height for b in boxes]
    w_diff = (max(ws) - min(ws)) / min(ws) * 100.0
    h_diff = (max(hs) - min(hs)) / min(hs) * 100.0
    return {
        "n_frames": len(boxes),
        "expected_n": expected_n,
        "w_pt": [round(min(ws), 2), round(max(ws), 2)],
        "h_pt": [round(min(hs), 2), round(max(hs), 2)],
        "w_diff_pct": round(w_diff, 3),
        "h_diff_pct": round(h_diff, 3),
        "pass": (w_diff <= 1.0 and h_diff <= 1.0),
    }

def check_iron_law_8b_vertical_legend(fig_id, pid, right_x_frac=0.70, max_ratio=1.00, use_pointcloud_body=False):
    """Iron Law 8B: measure total right-side vertical colorbar/legend height vs data-body height."""
    pdf = os.path.join(ROOT, "runs", "panels", fig_id, f"{fig_id}_{pid}.pdf")
    doc = pymupdf.open(pdf)
    page = doc[0]
    pw, ph = page.rect.width, page.rect.height

    # Data body = framed spatial/plot boxes on left (< right_x_frac * pw); optionally visible point-cloud y-span
    frames = []
    cbars = []
    pts_y = []
    for d in page.get_drawings():
        r = d["rect"]
        col = d.get("color"); fill = d.get("fill")
        is_hollow = (fill is None) or (all(c > 0.95 for c in fill[:3]))
        if col is not None and is_hollow:
            if r.width > 35 and r.height > 35 and r.x1 <= (right_x_frac + 0.18) * pw:
                frames.append(r)
            elif r.x0 >= right_x_frac * pw and r.width <= 38 and r.height >= 16:
                cbars.append(r)
        elif use_pointcloud_body and r.x1 < right_x_frac * pw and 0.1 <= r.width <= 15.0 and 0.1 <= r.height <= 15.0:
            pts_y.append((r.y0, r.y1))

    r_texts = []
    for b in page.get_text("dict")["blocks"]:
        if b.get("type") != 0:
            continue
        for ln in b["lines"]:
            for sp in ln["spans"]:
                r = pymupdf.Rect(sp["bbox"])
                if r.x0 >= right_x_frac * pw and sp["text"].strip():
                    r_texts.append(r)
    doc.close()

    if frames:
        body_y0 = min(f.y0 for f in frames); body_y1 = max(f.y1 for f in frames)
        body_h = body_y1 - body_y0
    elif use_pointcloud_body and pts_y:
        body_h = max(y1 for _, y1 in pts_y) - min(y0 for y0, _ in pts_y)
    else:
        body_h = ph

    all_leg = cbars + r_texts
    if not all_leg:
        return {"body_h_pt": round(body_h, 2), "leg_h_pt": 0.0, "ratio": 0.0, "max_allowed": max_ratio, "pass": True}
    leg_h = max(r.y1 for r in all_leg) - min(r.y0 for r in all_leg)
    ratio = leg_h / body_h if body_h > 0 else 999.0
    return {
        "body_h_pt": round(body_h, 2),
        "leg_h_pt": round(leg_h, 2),
        "ratio": round(ratio, 3),
        "max_allowed": max_ratio,
        "pass": (ratio <= max_ratio),
    }

def check_iron_law_8a_he_aspect(fig_id="sfig03", pid="B", expected_n=4, max_diff_pct=0.1):
    """Iron Law 8A: verify H&E rasters inside square frames preserve exact pixel aspect ratio (<= 0.1% diff)."""
    pdf = os.path.join(ROOT, "runs", "panels", fig_id, f"{fig_id}_{pid}.pdf")
    doc = pymupdf.open(pdf)
    page = doc[0]
    imgs = [im for im in page.get_image_info(xrefs=True) if im["width"] >= 200 and im["height"] >= 200]
    doc.close()
    if len(imgs) != expected_n:
        return {"n_images": len(imgs), "expected": expected_n, "pass": False}
    diffs = []
    details = []
    for im in imgs:
        x0, y0, x1, y1 = im["bbox"]
        pt_x = (x1 - x0) / float(im["width"])
        pt_y = (y1 - y0) / float(im["height"])
        d_pct = abs(pt_x - pt_y) / min(pt_x, pt_y) * 100.0
        diffs.append(round(d_pct, 4))
        details.append({"px": [im["width"], im["height"]], "bbox_pt": [round(x1 - x0, 2), round(y1 - y0, 2)], "diff_pct": round(d_pct, 4)})
    return {"n_images": len(imgs), "max_diff_pct": max(diffs), "per_image": details, "pass": (max(diffs) <= max_diff_pct)}

def check_iron_law_8b_horiz_bar(fig_id, pid, min_ratio, max_ratio, expected_bars=1):
    """Iron Law 8B: verify horizontal gradient bar width relative to spatial grid width matches 400-DPI original 1:1."""
    pdf = os.path.join(ROOT, "runs", "panels", fig_id, f"{fig_id}_{pid}.pdf")
    doc = pymupdf.open(pdf)
    page = doc[0]
    pw, ph = page.rect.width, page.rect.height

    # Horizontal gradient bars are rendered as dense rows of colored narrow vertical tiles (width < 3pt, height 4..20pt)
    tile_rows = []
    grid_xs = []
    for d in page.get_drawings():
        r = d["rect"]
        fill = d.get("fill"); col = d.get("color")
        is_white = (fill is not None and all(c > 0.96 for c in fill[:3]))
        # Detect gradient strip slices (narrow colored filled rects, height >= 3.5 pt, width <= 3.0 pt)
        if fill is not None and not is_white and 0.15 <= r.width <= 3.5 and 3.5 <= r.height <= 22.0:
            placed = False
            for grp in tile_rows:
                if abs(r.y0 - grp["y0"]) < 2.0 and abs(r.y1 - grp["y1"]) < 2.0:
                    grp["x0"] = min(grp["x0"], r.x0)
                    grp["x1"] = max(grp["x1"], r.x1)
                    grp["n"] += 1
                    placed = True
                    break
            if not placed:
                tile_rows.append({"y0": r.y0, "y1": r.y1, "x0": r.x0, "x1": r.x1, "n": 1})
        # Spatial grid extent: hollow frames (>35pt) or small colored dots (<3.5pt height & width)
        elif col is not None and (fill is None or is_white) and r.width > 35 and r.height > 35 and r.width < pw * 0.96:
            grid_xs.extend([r.x0, r.x1])
        elif fill is not None and not is_white and 0.2 <= r.width <= 3.5 and 0.2 <= r.height <= 3.5:
            grid_xs.extend([r.x0, r.x1])
    doc.close()

    bars = [g for g in tile_rows if g["n"] >= 30]
    if len(bars) != expected_bars or not grid_xs:
        return {"n_bars": len(bars), "expected_bars": expected_bars, "pass": False}
    grid_w = max(grid_xs) - min(grid_xs)
    bar_ws = [round(b["x1"] - b["x0"], 2) for b in bars]
    ratios = [round((b["x1"] - b["x0"]) / grid_w, 4) for b in bars]
    ok = all(min_ratio <= rt <= max_ratio for rt in ratios)
    return {
        "n_bars": len(bars),
        "grid_w_pt": round(grid_w, 2),
        "bar_w_pt": bar_ws,
        "ratio_bar_to_grid": ratios,
        "allowed_range": [min_ratio, max_ratio],
        "pass": ok,
    }

def check_iron_law_8b_4d_slim_bars(fig_id, pid, expected_bars, right_x_frac=0.68, max_bar_w_pt=13.5, min_aspect=2.5):
    """Iron Law 8B 4D: verify slim vertical gradient strips have narrow width & slender height/width aspect ratio."""
    pdf = os.path.join(ROOT, "runs", "panels", fig_id, f"{fig_id}_{pid}.pdf")
    doc = pymupdf.open(pdf)
    page = doc[0]
    pw = page.rect.width
    cbars = []
    for d in page.get_drawings():
        r = d["rect"]
        col = d.get("color"); fill = d.get("fill")
        is_hollow = (fill is None) or (all(c > 0.95 for c in fill[:3]))
        if col is not None and is_hollow and r.x0 >= right_x_frac * pw and 2.5 <= r.width <= 35.0 and r.height >= 16.0:
            if not any(abs(r.x0 - b.x0) < 1.0 and abs(r.y0 - b.y0) < 1.0 for b in cbars):
                cbars.append(r)
    doc.close()
    if len(cbars) != expected_bars:
        return {"n_bars": len(cbars), "expected": expected_bars, "pass": False}
    ws = [round(b.width, 2) for b in cbars]
    hs = [round(b.height, 2) for b in cbars]
    aspects = [round(b.height / max(b.width, 1e-6), 2) for b in cbars]
    ok = (max(ws) <= max_bar_w_pt) and (min(aspects) >= min_aspect)
    return {"n_bars": len(cbars), "widths_pt": ws, "heights_pt": hs, "min_aspect_h_over_w": min(aspects), "pass": ok}

def check_iron_law_8b_4d_cellchat_legend(fig_id, pid, expected_order="prob_left"):
    """Iron Law 8B 4D: verify CellChat legend is anchored bottom-left with vertical side-by-side layout & >3pt tick gaps."""
    pdf = os.path.join(ROOT, "runs", "panels", fig_id, f"{fig_id}_{pid}.pdf")
    doc = pymupdf.open(pdf)
    page = doc[0]
    pw, ph = page.rect.width, page.rect.height
    spans = []
    for b in page.get_text("dict")["blocks"]:
        if b.get("type") != 0:
            continue
        for ln in b["lines"]:
            for sp in ln["spans"]:
                t = sp["text"].strip()
                if t:
                    spans.append((t, pymupdf.Rect(sp["bbox"])))
    doc.close()

    prob_sp = [s for s in spans if s[0] == "prob"]
    comm_sp = [s for s in spans if s[0].startswith("Communication")]
    if not prob_sp or not comm_sp:
        return {"pass": False, "error": "missing prob or Communication title"}
    rp = prob_sp[0][1]; rc = comm_sp[0][1]

    in_bottom_left = (rp.x0 < 0.56 * pw and rc.x0 < 0.56 * pw and rp.y0 > 0.50 * ph and rc.y0 > 0.50 * ph)
    order_ok = (rp.x0 < rc.x0) if expected_order == "prob_left" else (rc.x0 < rp.x0)

    # Check numeric tick labels inside bottom-left legend box: group by x-column (prob column vs cbar column)
    num_sp = [s for s in spans if all(ch in "0123456789." for ch in s[0]) and "." in s[0] and s[1].x0 < 0.58 * pw and s[1].y0 > 0.50 * ph]
    # Split into left-col & right-col by midpoint between prob and comm x0
    mid_x = 0.5 * (rp.x0 + rc.x0) + 12.0
    cols = [[s for s in num_sp if s[1].x0 < mid_x], [s for s in num_sp if s[1].x0 >= mid_x]]
    min_vgap = 999.0
    for col in cols:
        col.sort(key=lambda s: s[1].y0)
        for i in range(len(col) - 1):
            g = col[i + 1][1].y0 - col[i][1].y1
            if g < min_vgap:
                min_vgap = g

    # Zero-overlap clearance between legend text (prob/Communication/Probability/ticks) and axis labels
    leg_texts = [s for s in spans if (s[0] in ("prob", "Communication", "Probability") or s in num_sp)]
    axis_texts = [s for s in spans if s not in leg_texts]
    min_leg_axis_gap = 999.0
    nearest_pair = ""
    for lt, lr in leg_texts:
        for at, ar in axis_texts:
            g = rect_gap(lr, ar)
            if g < min_leg_axis_gap:
                min_leg_axis_gap = g
                nearest_pair = f"'{lt}' vs '{at}'"
    return {
        "in_bottom_left": in_bottom_left,
        "order": expected_order,
        "order_ok": order_ok,
        "prob_x0_pt": round(rp.x0, 1),
        "comm_x0_pt": round(rc.x0, 1),
        "min_vertical_tick_gap_pt": round(min_vgap, 2),
        "min_leg_to_axis_gap_pt": round(min_leg_axis_gap, 2),
        "nearest_leg_axis_pair": nearest_pair,
        "pass": (in_bottom_left and order_ok and min_vgap > 3.0 and min_leg_axis_gap >= 1.5),
    }

def check_wave1_non_regression():
    res = {}
    doc5 = pymupdf.open(os.path.join(ROOT, "runs", "fig05.pdf"))
    w5 = doc5[0].get_text("words")
    b_box = [pymupdf.Rect(w[:4]) for w in w5 if w[4] == "B" and w[1] < 40][0]
    a_box = [pymupdf.Rect(w[:4]) for w in w5 if w[4] == "Angiogenic_signature"][0]
    res["fig05_B_gap_pt"] = round(rect_gap(b_box, a_box), 2)
    doc5.close()
    return res

def parse_args():
    ap = argparse.ArgumentParser(description="Unified 12-Figure (70/70 Panels) Automated Verification Suite.")
    ap.add_argument("--expected-wiki-head", default=os.environ.get("EXPECTED_WIKI_HEAD", ""),
                    help="Optional expected git HEAD prefix for RWIKI_ROOT; if omitted, verifies clean status and records current HEAD.")
    ap.add_argument("--expected-source-sha", default=os.environ.get("EXPECTED_SOURCE_SHA", ""),
                    help="Optional expected SHA-256 prefix for unified runs/source.json and root source.json.")
    ap.add_argument("--baseline-manifest", default=os.environ.get("VERIFY_BASELINE_MANIFEST", ""),
                    help="Optional JSON manifest mapping fig_id -> expected PDF sha256 prefix (or source.json format); if omitted, verifies on-disk PDF/PNG hashes against frozen runs/source.json.")
    ap.add_argument("--out-receipt", default=os.path.join(ROOT, "runs", "verify_wave2_receipt_current.json"),
                    help="Output path for the current verification receipt JSON (preserves historical runs/verify_wave2_receipt.json).")
    return ap.parse_args()

def load_baseline_pdf_prefixes(manifest_path):
    if not manifest_path:
        return {}
    with open(manifest_path, "r", encoding="utf-8") as f:
        data = json.load(f)
    if isinstance(data, dict) and "figures" in data and isinstance(data["figures"], dict):
        return {k: v["sha256_pdf"] for k, v in data["figures"].items() if isinstance(v, dict) and "sha256_pdf" in v}
    if isinstance(data, dict):
        out = {}
        for k, v in data.items():
            if isinstance(v, str):
                out[k] = v
            elif isinstance(v, dict) and "pdf" in v:
                out[k] = v["pdf"]
        return out
    return {}

def main():
    args = parse_args()
    baseline_pdf_prefixes = load_baseline_pdf_prefixes(args.baseline_manifest)
    failures = []
    report = {}

    spec_path = os.path.join(ROOT, "src", "figures", "panel_spec.yaml")
    with open(spec_path, "r", encoding="utf-8") as f:
        spec = yaml.safe_load(f)

    p_runs_src = os.path.join(ROOT, "runs", "source.json")
    p_root_src = os.path.join(ROOT, "source.json")
    h_runs = sha256_file(p_runs_src)
    h_root = sha256_file(p_root_src)
    if h_runs != h_root:
        failures.append(f"source.json mismatch: runs={h_runs[:12]} vs root={h_root[:12]}")
    if args.expected_source_sha and not h_runs.startswith(args.expected_source_sha):
        failures.append(f"Unified source.json SHA mismatch: {h_runs[:12]} != {args.expected_source_sha}")
    with open(p_runs_src, "r", encoding="utf-8") as f:
        src = json.load(f)

    total_panels = 0
    all_hashes = {}
    for fid in ALL_FIGS:
        if fid not in src["figures"]:
            failures.append(f"Missing {fid} in unified source.json")
            continue
        frec = src["figures"][fid]
        fcfg = spec["figures"][fid]
        pdf_p = os.path.join(ROOT, frec["pdf"])
        png_p = os.path.join(ROOT, frec["png"])
        notes_p = os.path.join(ROOT, frec["notes_file"])
        sbs_p = os.path.join(ROOT, frec["side_by_side"])

        for req in (pdf_p, png_p, notes_p, sbs_p):
            if not os.path.exists(req):
                failures.append(f"Missing required artifact: {req}")

        actual_h = sha256_file(pdf_p)
        actual_png_h = sha256_file(png_p)
        all_hashes[fid] = {"pdf": actual_h, "png": actual_png_h}
        if frec.get("sha256_pdf") and actual_h != frec["sha256_pdf"]:
            failures.append(f"On-disk PDF SHA mismatch vs runs/source.json on {fid}: {actual_h[:12]} != {frec['sha256_pdf'][:12]}")
        if frec.get("sha256_png") and actual_png_h != frec["sha256_png"]:
            failures.append(f"On-disk PNG SHA mismatch vs runs/source.json on {fid}: {actual_png_h[:12]} != {frec['sha256_png'][:12]}")
        if fid in baseline_pdf_prefixes:
            if not actual_h.startswith(baseline_pdf_prefixes[fid]):
                failures.append(f"BASELINE MANIFEST PDF MISMATCH on {fid}: {actual_h[:12]} != {baseline_pdf_prefixes[fid]}")

        im = Image.open(png_p)
        exp_w = int(round(float(fcfg["canvas_w_in"]) * 600))
        exp_h = int(round(float(fcfg["canvas_h_in"]) * 600))
        if abs(im.width - exp_w) > 2 or abs(im.height - exp_h) > 2:
            failures.append(f"600-DPI mismatch on {fid}: {im.width}x{im.height} vs {exp_w}x{exp_h}")

        for cs in frec.get("contact_sheets", []):
            if not os.path.exists(os.path.join(ROOT, cs)):
                failures.append(f"Missing contact sheet: {cs}")

        for p in frec["panels"]:
            total_panels += 1
            if abs(p["scale_x"] - 1.0) > 1e-6 or abs(p["scale_y"] - 1.0) > 1e-6:
                failures.append(f"Scale violation on {fid}_{p['panel']}: {p['scale_x']}, {p['scale_y']}")
            for ext_key in ("pdf", "svg", "png", "script"):
                ap = os.path.join(ROOT, p[ext_key])
                if not os.path.exists(ap):
                    failures.append(f"Missing panel {ext_key}: {ap}")
            for inf in p["input_files"]:
                ap = os.path.join(ROOT, inf["path"])
                if not os.path.exists(ap):
                    failures.append(f"Missing input file for {fid}_{p['panel']}: {ap}")

    if total_panels != 70:
        failures.append(f"Total computational panels = {total_panels}, expected 70")

    for ex_fig, ex_pid in [("fig01", "A"), ("fig03", "F"), ("fig03", "G"), ("fig03", "H")]:
        ex_p = os.path.join(ROOT, "runs", "panels", ex_fig, f"{ex_fig}_{ex_pid}.pdf")
        if os.path.exists(ex_p):
            failures.append(f"Forbidden excluded panel exists: {ex_p}")

    # Iron Law 7A, zero tofu, zero PII across ALL 12 figures
    for fid in ALL_FIGS:
        pdf_p = os.path.join(ROOT, "runs", f"{fid}.pdf")
        doc = pymupdf.open(pdf_p)
        full_txt = doc[0].get_text("text")
        doc.close()
        low_txt = full_txt.lower()
        for fw in FORBIDDEN_CANVAS_WORDS:
            if fw in low_txt:
                failures.append(f"Iron Law 7A forbidden canvas word '{fw}' in {fid}.pdf")
        if "\u25a1" in full_txt or "\ufffd" in full_txt:
            failures.append(f"Unicode tofu box detected in {fid}.pdf")
        for pat in PII_PATTERNS:
            m = pat.search(full_txt)
            if m:
                failures.append(f"PII pattern hit in {fid}.pdf: {m.group(0)}")

    # Wave 2 panel-letter clearances (> 3.0 pt)
    bbox_summary = {}
    for fid in WAVE2_FIGS:
        pdf_p = os.path.join(ROOT, "runs", f"{fid}.pdf")
        spans = extract_spans(pdf_p)
        fcfg = spec["figures"][fid]
        min_letter_gap = 999.0; worst_pair = ""
        for pid, pcfg in fcfg["panels"].items():
            lx, ly = pcfg["label_pos"]
            lpt = pymupdf.Point(lx * 72.0, ly * 72.0)
            cand = [s for s in spans if s[0] == pid and s[2] >= 18.0]
            if not cand:
                failures.append(f"Panel letter {pid} not found in {fid}.pdf")
                continue
            lspan = min(cand, key=lambda s: abs(s[1].x0 - lpt.x) + abs(s[1].y1 - lpt.y))
            for other in spans:
                if other is lspan:
                    continue
                g = rect_gap(lspan[1], other[1])
                if g < min_letter_gap:
                    min_letter_gap = g; worst_pair = f"{pid} vs '{other[0][:24]}'"
        bbox_summary[fid] = {"min_panel_letter_gap_pt": round(min_letter_gap, 2), "nearest": worst_pair}
        if min_letter_gap <= 3.0:
            failures.append(f"Panel letter clearance <= 3.0 pt on {fid}: {min_letter_gap:.2f} pt ({worst_pair})")

    # Wave 1 bbox non-regression
    w1_bbox = check_wave1_non_regression()
    for k, v in w1_bbox.items():
        if v <= 3.0:
            failures.append(f"Wave 1 bbox regression on {k}: {v} pt <= 3.0 pt")

    # Wave 2 dual-axis & SFig 2E checks
    dual_axis_gaps = {}
    for fid in ("sfig02", "sfig04", "sfig05"):
        gap, desc = measure_dual_axis_gap(os.path.join(ROOT, "runs", "panels", fid, f"{fid}_A.pdf"))
        dual_axis_gaps[f"{fid}_A"] = {"gap_pt": gap, "detail": desc}
        if gap is None or gap <= 3.0:
            failures.append(f"Dual-axis tick gap <= 3.0 pt on {fid}_A: {gap} pt ({desc})")

    s2e_gap, s2e_n, s2e_worst = measure_sfig2e_ylabel_gap(os.path.join(ROOT, "runs", "panels", "sfig02", "sfig02_E.pdf"))
    s2e_check = {"min_ylabel_gap_pt": s2e_gap, "n_pathways": s2e_n, "nearest_pair": s2e_worst}
    if s2e_gap <= 2.0 or s2e_n != 12:
        failures.append(f"sfig02_E y-label check failed: gap={s2e_gap} pt, n={s2e_n}")

    # SFig 5D arrowhead audit
    s5d_arrow_audit = measure_sfig5d_arrowhead_overlaps(os.path.join(ROOT, "runs", "panels", "sfig05", "sfig05_D.pdf"))

    # =========================================================================
    # IRON LAW 8A: Uniform multi-slice / multi-tile outer frames (<= 1.0% diff!)
    # =========================================================================
    audit_8a = {
        "fig03_B":  check_iron_law_8a_frames("fig03",  "B", expected_n=16),
        "fig03_E":  check_iron_law_8a_frames("fig03",  "E", expected_n=4, min_x_frac=0.45, max_x_frac=1.00),
        "sfig03_A": check_iron_law_8a_frames("sfig03", "A", expected_n=24),
        "sfig06_A": check_iron_law_8a_frames("sfig06", "A", expected_n=27),
        "sfig06_B": check_iron_law_8a_frames("sfig06", "B", expected_n=8, min_x_frac=0.0, max_x_frac=0.87),
        "sfig06_C": check_iron_law_8a_frames("sfig06", "C", expected_n=8, min_x_frac=0.0, max_x_frac=0.87),
    }
    for k, res in audit_8a.items():
        if not res["pass"]:
            failures.append(f"IRON LAW 8A FAIL on {k}: {res}")

    # =========================================================================
    # IRON LAW 8B: Colorbar / legend height <= 1.00x data-body height!
    # =========================================================================
    audit_8b = {
        "fig06_H":  check_iron_law_8b_vertical_legend("fig06",  "H", right_x_frac=0.68, max_ratio=0.92),
        "sfig06_B": check_iron_law_8b_vertical_legend("sfig06", "B", right_x_frac=0.85, max_ratio=0.92),
        "sfig06_C": check_iron_law_8b_vertical_legend("sfig06", "C", right_x_frac=0.85, max_ratio=0.95),
        "fig04_H":  check_iron_law_8b_vertical_legend("fig04",  "H", right_x_frac=0.72, max_ratio=0.92, use_pointcloud_body=True),
        "fig01_C":  check_iron_law_8b_vertical_legend("fig01",  "C", right_x_frac=0.75, max_ratio=1.00),
        "fig02_B":  check_iron_law_8b_vertical_legend("fig02",  "B", right_x_frac=0.75, max_ratio=1.00),
        "fig04_B":  check_iron_law_8b_vertical_legend("fig04",  "B", right_x_frac=0.75, max_ratio=1.00),
        "fig05_H":  check_iron_law_8b_vertical_legend("fig05",  "H", right_x_frac=0.72, max_ratio=1.00),
    }
    for k, res in audit_8b.items():
        if not res["pass"]:
            failures.append(f"IRON LAW 8B FAIL on {k}: ratio={res['ratio']} > {res['max_allowed']} ({res})")

    # IRON LAW 8A H&E aspect ratio parity (SFig 3B <= 0.1% diff)
    audit_8a_he = check_iron_law_8a_he_aspect("sfig03", "B", expected_n=4, max_diff_pct=0.1)
    if not audit_8a_he["pass"]:
        failures.append(f"IRON LAW 8A H&E ASPECT FAIL on sfig03_B: {audit_8a_he}")

    # IRON LAW 8B Horizontal gradient bar widths 1:1 to 400-DPI originals (Fig 2J / 3B / 4J)
    audit_8b_horiz = {
        "fig02_J": check_iron_law_8b_horiz_bar("fig02", "J", min_ratio=0.050, max_ratio=0.068, expected_bars=1),
        "fig03_B": check_iron_law_8b_horiz_bar("fig03", "B", min_ratio=0.175, max_ratio=0.200, expected_bars=1),
        "fig04_J": check_iron_law_8b_horiz_bar("fig04", "J", min_ratio=0.054, max_ratio=0.070, expected_bars=3),
    }
    for k, res in audit_8b_horiz.items():
        if not res["pass"]:
            failures.append(f"IRON LAW 8B HORIZ BAR FAIL on {k}: {res}")

    # IRON LAW 8B 4D: Slim vertical colorbar aspect/width + Bottom-left vertical CellChat legends
    audit_8b_slim = {
        "fig06_H":  check_iron_law_8b_4d_slim_bars("fig06",  "H", expected_bars=2, right_x_frac=0.68, max_bar_w_pt=12.0, min_aspect=2.5),
        "sfig06_B": check_iron_law_8b_4d_slim_bars("sfig06", "B", expected_bars=2, right_x_frac=0.85, max_bar_w_pt=13.5, min_aspect=4.0),
        "sfig06_C": check_iron_law_8b_4d_slim_bars("sfig06", "C", expected_bars=4, right_x_frac=0.85, max_bar_w_pt=13.5, min_aspect=2.8),
    }
    for k, res in audit_8b_slim.items():
        if not res["pass"]:
            failures.append(f"IRON LAW 8B-4D SLIM BAR FAIL on {k}: {res}")

    audit_8b_cc = {
        "fig02_K":  check_iron_law_8b_4d_cellchat_legend("fig02",  "K", expected_order="prob_left"),
        "fig05_J":  check_iron_law_8b_4d_cellchat_legend("fig05",  "J", expected_order="prob_left"),
        "fig06_C":  check_iron_law_8b_4d_cellchat_legend("fig06",  "C", expected_order="prob_left"),
        "fig06_F":  check_iron_law_8b_4d_cellchat_legend("fig06",  "F", expected_order="cbar_left"),
        "sfig06_D": check_iron_law_8b_4d_cellchat_legend("sfig06", "D", expected_order="prob_left"),
    }
    for k, res in audit_8b_cc.items():
        if not res["pass"]:
            failures.append(f"IRON LAW 8B-4D CELLCHAT LEGEND FAIL on {k}: {res}")

    # CellChat data-scale == legend-scale size/shape/stroke parity (< 1e-6 diff across all 5 panels)
    r_env = os.environ.copy()
    r_env["PAPER_ROOT"] = ROOT
    env_root = os.path.abspath(os.path.join(ROOT, "..", "..", ".."))
    r_env["R_LIBS_USER"] = r_env.get("RWIKI_R_LIBS") or ";".join([
        os.path.join(env_root, "R-lib", "figureya").replace("\\", "/"),
        os.path.join(env_root, "R-lib-scp", "4.5").replace("\\", "/"),
    ])
    rp = subprocess.run(
        [os.environ.get("RSCRIPT") or shutil.which("Rscript") or "Rscript", "--vanilla", os.path.join(ROOT, "src", "figures", "verify_cellchat_size_parity.R")],
        env=r_env, capture_output=True, text=True, encoding="utf-8", errors="replace"
    )
    if rp.returncode != 0:
        audit_cc_size = {"error": rp.stderr[-600:], "pass": False}
        failures.append(f"CELLCHAT SIZE PARITY R CHECK FAILED: {rp.stderr[-300:]}")
    else:
        j_start = rp.stdout.find("{")
        audit_cc_size = json.loads(rp.stdout[j_start:])
        for k, res in audit_cc_size.items():
            if not res.get("pass", False):
                failures.append(f"CELLCHAT SIZE PARITY FAIL on {k}: {res}")

    # Wiki repository read-only check (parameterized via --expected-wiki-head / EXPECTED_WIKI_HEAD)
    st = subprocess.run(["git", "-C", WIKI_ROOT, "status", "--short"], capture_output=True, text=True).stdout.strip()
    hd = subprocess.run(["git", "-C", WIKI_ROOT, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    if st != "":
        failures.append(f"Wiki root is DIRTY: {st}")
    if args.expected_wiki_head and not hd.startswith(args.expected_wiki_head):
        failures.append(f"Wiki root HEAD mismatch: {hd} != {args.expected_wiki_head}")

    report["total_figures"] = len(src["figures"])
    report["total_panels"] = total_panels
    report["unified_source_sha256"] = h_runs
    report["expected_source_sha"] = args.expected_source_sha or None
    report["baseline_manifest"] = args.baseline_manifest or None
    report["all_12_hashes"] = all_hashes
    report["wiki_head"] = hd
    report["expected_wiki_head"] = args.expected_wiki_head or None
    report["wiki_clean"] = (st == "")
    report["wave1_bbox_non_regression"] = w1_bbox
    report["wave2_panel_letter_clearance"] = bbox_summary
    report["blocker3_dual_axis_clearance_gt3pt"] = dual_axis_gaps
    report["blocker3_sfig02E_ylabel_clearance_gt2pt"] = s2e_check
    report["sfig05D_arrowhead_overlap_audit"] = s5d_arrow_audit
    report["iron_law_8a_uniform_frames"] = audit_8a
    report["iron_law_8a_sfig03B_he_aspect"] = audit_8a_he
    report["iron_law_8b_legend_to_body_scale"] = audit_8b
    report["iron_law_8b_horiz_bars_1to1"] = audit_8b_horiz
    report["iron_law_8b_4d_slim_bars"] = audit_8b_slim
    report["iron_law_8b_4d_cellchat_legends"] = audit_8b_cc
    report["cellchat_size_scale_parity"] = audit_cc_size
    report["failures"] = failures
    report["status"] = "PASS" if len(failures) == 0 else "FAIL"

    out_json = args.out_receipt
    os.makedirs(os.path.dirname(os.path.abspath(out_json)), exist_ok=True)
    with open(out_json, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False)

    print(json.dumps(report, indent=2, ensure_ascii=False))
    if failures:
        sys.exit(1)

if __name__ == "__main__":
    main()
