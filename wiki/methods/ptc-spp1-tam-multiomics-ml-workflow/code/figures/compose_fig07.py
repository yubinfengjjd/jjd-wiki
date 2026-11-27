#!/usr/bin/env python3
"""Lossless 1.000000 Pure-Translation PyMuPDF Vector Compositor for Fig. 7 (pmc13788201).

Panels A-P (16 atomic panels). Zero hardcoded local paths.
Reads geometry from src/figures/panel_spec.yaml, places each atomic single-page PDF
with exact source MediaBox width/height (pure translation CTM [1 0 0 1 tx ty]),
stamps bold sans-serif tags A-P, and outputs:
  - runs/fig07.pdf & runs/fig07.png (300 DPI)
  - review/fig07_side_by_side.png
  - review/panels/fig07_contact_sheet_{1,2,3}.png (A-E, F-J, K-P)
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

import pymupdf
import yaml
from PIL import Image, ImageDraw, ImageFont

PT_PER_IN = 72.0
FIG_SLUG = "fig07"
PANEL_ORDER = list("ABCDEFGHIJKLMNOP")
CONTACT_GROUPS = [
    ("fig07_contact_sheet_1.png", list("ABCDE")),
    ("fig07_contact_sheet_2.png", list("FGHIJ")),
    ("fig07_contact_sheet_3.png", list("KLMNP") if False else list("KLMNOP")),
]


def resolve_paper_root() -> Path:
    env_root = os.environ.get("PAPER_ROOT", "").strip()
    if env_root and Path(env_root).is_dir():
        return Path(env_root).resolve()
    here = Path(__file__).resolve()
    for p in [here.parent] + list(here.parents):
        if (p / "data_small").is_dir() and (p / "src").is_dir():
            return p
    return Path.cwd().resolve()


def load_font(size: int) -> ImageFont.ImageFont:
    for cand in ("arialbd.ttf", "DejaVuSans-Bold.ttf", "arial.ttf"):
        try:
            return ImageFont.truetype(cand, size)
        except OSError:
            continue
    return ImageFont.load_default()


def build_side_by_side(orig_img: Image.Image, rep_img: Image.Image, title_l: str, title_r: str, out_path: Path) -> None:
    target_h = 2400
    def resize_h(im: Image.Image, h: int) -> Image.Image:
        w = max(1, int(round(im.width * (h / im.height))))
        return im.convert("RGB").resize((w, h), Image.Resampling.LANCZOS)

    im_l = resize_h(orig_img, target_h)
    im_r = resize_h(rep_img, target_h)
    hdr, gap, pad = 56, 28, 24
    canvas = Image.new("RGB", (im_l.width + im_r.width + gap + 2 * pad, target_h + hdr + 2 * pad), "white")
    draw = ImageDraw.Draw(canvas)
    fnt = load_font(28)
    draw.text((pad, pad + 8), title_l, fill="#111111", font=fnt)
    draw.text((pad + im_l.width + gap, pad + 8), title_r, fill="#96090D", font=fnt)
    canvas.paste(im_l, (pad, pad + hdr))
    canvas.paste(im_r, (pad + im_l.width + gap, pad + hdr))
    x_div = pad + im_l.width + gap // 2
    draw.line([(x_div, pad + hdr), (x_div, pad + hdr + target_h)], fill="#CCCCCC", width=2)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, dpi=(300, 300))


def build_contact_sheet(root: Path, panels: list[str], out_path: Path) -> None:
    pad, gap, hdr = 20, 24, 38
    rows = []
    max_w_l = max_w_r = 0
    for p in panels:
        row_h = 1100 if p == "B" else 620
        im_o = Image.open(root / "review" / "panels" / f"orig_{FIG_SLUG}_{p}.png").convert("RGB")
        im_r = Image.open(root / "runs" / "panels" / FIG_SLUG / f"{FIG_SLUG}_{p}.png").convert("RGB")
        def fit_row(im: Image.Image, rh: int) -> Image.Image:
            s = min(rh / im.height, 1450.0 / im.width)
            return im.resize((max(1, int(round(im.width * s))), max(1, int(round(im.height * s)))), Image.Resampling.LANCZOS)
        ro, rr = fit_row(im_o, row_h), fit_row(im_r, row_h)
        max_w_l, max_w_r = max(max_w_l, ro.width), max(max_w_r, rr.width)
        rows.append((p, ro, rr))

    total_w = 2 * pad + max_w_l + gap + max_w_r
    total_h = pad + sum(hdr + max(ro.height, rr.height) + pad for _, ro, rr in rows)
    canvas = Image.new("RGB", (total_w, total_h), "white")
    draw = ImageDraw.Draw(canvas)
    fnt = load_font(24)
    y = pad
    for p, ro, rr in rows:
        draw.rectangle([pad - 4, y, total_w - pad + 4, y + hdr - 4], fill="#F3F4F6")
        draw.text((pad + 6, y + 6), f"ORIG Fig 7 {p}", fill="#111111", font=fnt)
        draw.text((pad + max_w_l + gap + 6, y + 6), f"REPLICA Fig 7 {p} (1:1 Atomic Panel)", fill="#96090D", font=fnt)
        y_img = y + hdr
        canvas.paste(ro, (pad, y_img))
        canvas.paste(rr, (pad + max_w_l + gap, y_img))
        draw.rectangle([pad, y_img, pad + ro.width, y_img + ro.height], outline="#CBD5E1", width=1)
        draw.rectangle([pad + max_w_l + gap, y_img, pad + max_w_l + gap + rr.width, y_img + rr.height], outline="#CBD5E1", width=1)
        y = y_img + max(ro.height, rr.height) + pad
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, dpi=(300, 300))


def main() -> int:
    root = resolve_paper_root()
    spec = yaml.safe_load((root / "src" / "figures" / "panel_spec.yaml").read_text(encoding="utf-8"))
    fspec = spec["figures"][FIG_SLUG]
    cw_in, ch_in = float(fspec["canvas_in"][0]), float(fspec["canvas_in"][1])
    tag_pt = float(fspec.get("panel_tag_pt", 17.0))
    layout = fspec["panels_layout"]

    out_pdf = root / "runs" / f"{FIG_SLUG}.pdf"
    out_png = root / "runs" / f"{FIG_SLUG}.png"
    out_pdf.parent.mkdir(parents=True, exist_ok=True)

    doc = pymupdf.open()
    page = doc.new_page(width=cw_in * PT_PER_IN, height=ch_in * PT_PER_IN)
    page.draw_rect(page.rect, color=None, fill=(1, 1, 1))

    for p in PANEL_ORDER:
        box = layout[p]
        panel_pdf = root / "runs" / "panels" / FIG_SLUG / f"{FIG_SLUG}_{p}.pdf"
        if not panel_pdf.is_file():
            raise FileNotFoundError(f"Missing atomic panel PDF: {panel_pdf}")
        src = pymupdf.open(panel_pdf)
        if src.page_count != 1 or src.is_repaired:
            raise RuntimeError(f"Panel {p} failed PDF health: pages={src.page_count}, repaired={src.is_repaired}")
        sw, sh = src[0].rect.width, src[0].rect.height
        tw, th = float(box["w"]) * PT_PER_IN, float(box["h"]) * PT_PER_IN
        if abs(sw - tw) > 1.5 or abs(sh - th) > 1.5:
            raise RuntimeError(f"Panel {p} violates 1:1 physical parity: pdf=({sw:.1f}x{sh:.1f}pt) vs spec=({tw:.1f}x{th:.1f}pt)")
        x0 = float(box["x"]) * PT_PER_IN + (tw - sw) * 0.5
        y0 = float(box["y"]) * PT_PER_IN + (th - sh) * 0.5
        rect = pymupdf.Rect(x0, y0, x0 + sw, y0 + sh)
        page.show_pdf_page(rect, src, 0, keep_proportion=True, overlay=True)
        src.close()

        tx = (float(box["x"]) + float(box.get("tag_dx", 0.06))) * PT_PER_IN
        ty = (float(box["y"]) + float(box.get("tag_dy", 0.22))) * PT_PER_IN
        page.insert_text(pymupdf.Point(tx, ty), p, fontname="hebo", fontsize=tag_pt, color=(0.067, 0.067, 0.067))

    doc.save(out_pdf, deflate=True, garbage=3)
    page.get_pixmap(dpi=300, alpha=False).save(out_png)
    doc.close()

    chk = pymupdf.open(out_pdf)
    assert chk.page_count == 1 and not chk.is_repaired
    xobjs = [x for x in chk[0].get_xobjects() if x[1].startswith("fzFrm")]
    assert len(xobjs) == len(PANEL_ORDER), f"Expected {len(PANEL_ORDER)}, got {len(xobjs)}"
    for xref, name, _, _ in xobjs:
        m = re.search(r"/Matrix\s*\[\s*([0-9eE.+\-]+)\s+[0-9eE.+\-]+\s+[0-9eE.+\-]+\s+([0-9eE.+\-]+)", chk.xref_object(xref))
        assert m and abs(float(m.group(1)) - 1.0) < 1e-9 and abs(float(m.group(2)) - 1.0) < 1e-9, f"{name} not 1.000000"
    rep_ratio = chk[0].rect.width / chk[0].rect.height
    chk.close()

    orig_doc = pymupdf.open(root / fspec["orig_pdf"])
    op = orig_doc[int(fspec["orig_page_index"])]
    c = fspec["orig_crop_norm"]
    clip = pymupdf.Rect(op.rect.width * c[0], op.rect.height * c[1], op.rect.width * c[2], op.rect.height * c[3])
    orig_ratio = clip.width / clip.height
    aspect_diff_pct = abs(rep_ratio - orig_ratio) / orig_ratio * 100.0
    opix = op.get_pixmap(dpi=300, clip=clip, alpha=False)
    orig_img = Image.frombytes("RGB", [opix.width, opix.height], opix.samples)
    orig_doc.close()

    build_side_by_side(
        orig_img,
        Image.open(out_png).convert("RGB"),
        f"ORIGINAL Fig. 7 A-P (W/H={orig_ratio:.4f})",
        f"REPLICA Fig. 7 A-P — 16 Atomic Panels 1.000000 Vector (W/H={rep_ratio:.4f}, diff={aspect_diff_pct:.2f}%)",
        root / "review" / f"{FIG_SLUG}_side_by_side.png",
    )
    for fname, grp in CONTACT_GROUPS:
        build_contact_sheet(root, grp, root / "review" / "panels" / fname)

    print(
        f"[COMPOSE OK] {FIG_SLUG}.pdf ({cw_in:.2f}x{ch_in:.2f} in, pages=1, repaired=False, all {len(xobjs)} XObjects CTM=1.000000) | "
        f"aspect W/H={rep_ratio:.4f} vs orig {orig_ratio:.4f} (diff={aspect_diff_pct:.2f}%)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
