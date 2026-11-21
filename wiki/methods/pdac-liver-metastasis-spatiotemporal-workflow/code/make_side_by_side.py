#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Create 1:1 side-by-side visual QC composites (Original Paper Figure | Our Replication)
for Coordinator D1-D6 inspection and Gallery archive.
"""

import os
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(os.environ.get("PAPER_ROOT", "."))
ORIG_MAIN = ROOT / "intake" / "orig_figs"
ORIG_SUPP = ROOT / "extracted" / "supp_figs"
REPL_DIR = ROOT / "review" / "figures"
COMP_DIR = ROOT / "review" / "compare"
COMP_DIR.mkdir(parents=True, exist_ok=True)


def make_compare(orig_path: Path, repl_path: Path, out_path: Path, title_left: str, title_right: str, target_h: int = 1200):
    im_l = Image.open(orig_path).convert("RGB")
    im_r = Image.open(repl_path).convert("RGB")
    wl = int(im_l.width * (target_h / im_l.height))
    wr = int(im_r.width * (target_h / im_r.height))
    im_l = im_l.resize((wl, target_h), Image.Resampling.LANCZOS)
    im_r = im_r.resize((wr, target_h), Image.Resampling.LANCZOS)

    hdr_h = 44
    gap = 18
    canvas = Image.new("RGB", (wl + wr + gap, target_h + hdr_h), (248, 249, 250))
    draw = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype("arialbd.ttf", 22)
    except Exception:
        font = ImageFont.load_default()
    draw.text((16, 10), title_left, fill=(20, 20, 20), font=font)
    draw.text((wl + gap + 16, 10), title_right, fill=(20, 20, 20), font=font)
    canvas.paste(im_l, (0, hdr_h))
    canvas.paste(im_r, (wl + gap, hdr_h))
    canvas.save(out_path, optimize=True)
    print(f"  [compare] {out_path.name} ({canvas.size[0]}x{canvas.size[1]})")


def main():
    targets = sys.argv[1:] if len(sys.argv) > 1 else [
        "Fig1", "Fig2", "Fig3", "Fig4", "Fig5", "Fig6", "Fig7", "Fig8",
        "FigS1", "FigS2", "FigS3", "FigS4", "FigS5", "FigS6", "FigS7", "FigS8",
    ]
    for t in targets:
        orig = (ORIG_SUPP / f"{t}.png") if t.startswith("FigS") else (ORIG_MAIN / f"{t}.png")
        repl = REPL_DIR / f"{t}_replica.png"
        if orig.exists() and repl.exists():
            make_compare(orig, repl, COMP_DIR / f"{t}_side_by_side.png",
                         f"Original {t} (Li et al., JTM 2026)", f"Replication {t} (Real PDAC Subset)")
        else:
            print(f"  [skip] {t}: orig={orig.exists()}, repl={repl.exists()}")


if __name__ == "__main__":
    main()
