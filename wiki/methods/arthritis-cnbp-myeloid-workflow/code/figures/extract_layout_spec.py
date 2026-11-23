#!/usr/bin/env python
"""Measure exact row height and column width bounding-box proportions from official Paper #4 PNGs."""
from __future__ import annotations

import json
from pathlib import Path
import numpy as np
from PIL import Image

OFFICIAL_DIR = Path("E:/research-wiki-env/sources/papers/pmc13169754/intake/figures_official")
TARGETS = ["Fig1.png", "Fig2.png", "Fig3.png", "Fig5.png", "Fig7.png", "SFig6.png", "SFig12.png"]


def find_bands_by_valleys(profile: np.ndarray, low_thresh: float, min_gap: int, min_span: int) -> list[tuple[int, int]]:
    """Split 1D density profile into content bands separated by low-density valleys."""
    n = len(profile)
    # Smooth slightly (window=5)
    kernel = np.ones(5) / 5.0
    sm = np.convolve(profile, kernel, mode="same")
    is_content = sm > low_thresh
    raw = []
    in_b = False
    s0 = 0
    for i, v in enumerate(is_content):
        if v and not in_b:
            in_b = True
            s0 = i
        elif not v and in_b:
            in_b = False
            raw.append((s0, i))
    if in_b:
        raw.append((s0, n))
    merged = []
    for s, e in raw:
        if merged and s - merged[-1][1] < min_gap:
            merged[-1] = (merged[-1][0], e)
        else:
            merged.append((s, e))
    return [(s, e) for s, e in merged if (e - s) >= min_span]


def measure_image(img_path: Path) -> dict:
    im = Image.open(img_path).convert("RGB")
    arr = np.asarray(im)
    h, w, _ = arr.shape
    ink = np.any(arr < 242, axis=2)

    # Ignore far-left 2% strip (where tall panel tags sometimes sit) when finding row gaps, then restore full width
    row_prof = ink[:, int(w * 0.03):int(w * 0.98)].mean(axis=1)
    row_bands = find_bands_by_valleys(row_prof, low_thresh=0.015, min_gap=max(6, int(h * 0.005)), min_span=max(30, int(h * 0.05)))

    rows_info = []
    for r_idx, (y0, y1) in enumerate(row_bands):
        sub = ink[y0:y1, :]
        col_prof = sub.mean(axis=0)
        col_bands = find_bands_by_valleys(col_prof, low_thresh=0.012, min_gap=max(8, int(w * 0.006)), min_span=max(30, int(w * 0.04)))
        col_widths = [x1 - x0 for x0, x1 in col_bands]
        tot_cw = max(sum(col_widths), 1)
        rows_info.append({
            "row": r_idx + 1,
            "y_range": [int(y0), int(y1)],
            "height_px": int(y1 - y0),
            "height_frac": round((y1 - y0) / h, 4),
            "col_ranges": [[int(x0), int(x1)] for x0, x1 in col_bands],
            "col_widths_px": [int(cw) for cw in col_widths],
            "col_rel_widths": [round(cw / tot_cw, 4) for cw in col_widths],
        })

    tot_rh = max(sum(r["height_px"] for r in rows_info), 1)
    for r in rows_info:
        r["row_rel_height"] = round(r["height_px"] / tot_rh, 4)

    return {
        "file": img_path.name,
        "width": w,
        "height": h,
        "aspect": round(w / h, 4),
        "rows": rows_info,
    }


def main() -> None:
    results = {}
    for name in TARGETS:
        p = OFFICIAL_DIR / name
        info = measure_image(p)
        results[name] = info
        print(f"\n=== {name} ({info['width']}x{info['height']}, AR={info['aspect']}) ===")
        for r in info["rows"]:
            print(f"  Row {r['row']}: y={r['y_range']} h={r['height_px']}px (rel_h={r['row_rel_height']}) | "
                  f"cols={r['col_ranges']} rel_w={r['col_rel_widths']}")
    out_json = OFFICIAL_DIR.parent.parent / "review" / "official_layout_spec.json"
    out_json.write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(f"\nWrote {out_json}")


if __name__ == "__main__":
    main()
