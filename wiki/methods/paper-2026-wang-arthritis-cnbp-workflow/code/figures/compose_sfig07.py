#!/usr/bin/env python3
"""Lossless 1.000000 Vector PDF Compositor + Clean QA Contact Sheet for sfig07 (A-H, 8 panels)."""
from __future__ import annotations

import os
import sys
from pathlib import Path
import yaml
import pymupdf
from PIL import Image, ImageDraw, ImageFont


def resolve_root() -> Path:
    env = os.environ.get("PAPER_ROOT", "").strip()
    if env and Path(env).is_dir():
        return Path(env).resolve()
    return Path(__file__).resolve().parents[2]


def find_serif_bold_font() -> str | None:
    env_font = os.environ.get("RWIKI_SERIF_BOLD_FONT", "").strip()
    if env_font and Path(env_font).is_file():
        return env_font
    try:
        from matplotlib import font_manager
        for q in ("Times New Roman:weight=bold", "Liberation Serif:weight=bold", "DejaVu Serif:weight=bold"):
            try:
                p = font_manager.findfont(q, fallback_to_default=False)
                if p and Path(p).is_file():
                    return str(Path(p))
            except Exception:
                continue
    except Exception:
        pass
    return None


def compose_sfig07(contact_only: bool = False) -> None:
    root = resolve_root()
    spec = yaml.safe_load((root / "src" / "figures" / "panel_spec.yaml").read_text(encoding="utf-8"))
    fspec = spec["figures"]["sfig07"]
    W_pt, H_pt = float(fspec["canvas_width_in"]) * 72.0, float(fspec["canvas_height_in"]) * 72.0

    font_path = find_serif_bold_font()
    fontname = "timesbd" if font_path else "tibo"
    kw = {"fontname": fontname, "fontfile": font_path} if font_path else {"fontname": "tibo"}
    panels_dir = root / "runs" / "panels" / "sfig07"
    out_pdf, out_png = root / "figures" / "sfig07.pdf", root / "figures" / "sfig07.png"

    if not contact_only:
        doc = pymupdf.open()
        page = doc.new_page(width=W_pt, height=H_pt)
        page.draw_rect(pymupdf.Rect(0, 0, W_pt, H_pt), fill=(1, 1, 1), color=None)
        for pid, pcfg in fspec["panels"].items():
            src = pymupdf.open(str(panels_dir / f"sfig07_{pid}.pdf"))
            sp = src[0]
            x0, y0 = float(pcfg["x_in"]) * 72.0, float(pcfg["y_in"]) * 72.0
            w_pt, h_pt = float(pcfg["width_in"]) * 72.0, float(pcfg["height_in"]) * 72.0
            assert abs(sp.rect.width - w_pt) <= 1.0 and abs(sp.rect.height - h_pt) <= 1.0
            page.show_pdf_page(pymupdf.Rect(x0, y0, x0 + sp.rect.width, y0 + sp.rect.height), src, 0)
            src.close()
            page.insert_text(pymupdf.Point(x0 + 1.5, y0 + 13.0), pid, fontsize=14.0, color=(0.05, 0.05, 0.05), **kw)
        out_pdf.parent.mkdir(parents=True, exist_ok=True)
        doc.save(str(out_pdf), deflate=True, garbage=3)
        page.get_pixmap(dpi=300).save(str(out_png))
        doc.close()
        print(f"[COMPOSED] {out_pdf} & {out_png}")

    orig_path = root / "intake" / "figures_official" / "SFig7.png"
    rev_dir = root / "review"
    rev_panels_dir = rev_dir / "panels"
    rev_panels_dir.mkdir(parents=True, exist_ok=True)
    im_orig = Image.open(orig_path).convert("RGB")
    if not contact_only:
        im_rep = Image.open(out_png).convert("RGB")
        target_h = 2000
        o_w, r_w = int(im_orig.width * target_h / im_orig.height), int(im_rep.width * target_h / im_rep.height)
        hdr_h, gap = 60, 26
        canvas = Image.new("RGB", (o_w + r_w + gap * 3, target_h + hdr_h + gap), (255, 255, 255))
        draw = ImageDraw.Draw(canvas)
        fnt = ImageFont.truetype(font_path, 32) if font_path else ImageFont.load_default()
        draw.text((gap, 12), "Original SFig7.png (JTM 2026)", fill=(20, 20, 20), font=fnt)
        draw.text((gap * 2 + o_w, 12), "Replicated sfig07 (1:1 Vector Composed)", fill=(20, 20, 20), font=fnt)
        canvas.paste(im_orig.resize((o_w, target_h), Image.Resampling.LANCZOS), (gap, hdr_h))
        canvas.paste(im_rep.resize((r_w, target_h), Image.Resampling.LANCZOS), (gap * 2 + o_w, hdr_h))
        canvas.save(str(rev_dir / "sfig07_side_by_side.png"))

    orig_boxes = {
        "A": (0.002, 0.002, 0.998, 0.184),
        "B": (0.002, 0.187, 0.362, 0.448),
        "C": (0.362, 0.187, 0.655, 0.436),
        "D": (0.642, 0.186, 0.998, 0.448),
        "E": (0.002, 0.440, 0.210, 0.660),
        "F": (0.206, 0.438, 0.650, 0.658),
        "G": (0.600, 0.442, 0.998, 0.998),
        "H": (0.002, 0.660, 0.592, 0.998),
    }
    orig_masks = {
        "B": [(0.08, 0.00, 1.00, 0.022)],
        "C": [(0.12, 0.00, 1.00, 0.020), (0.92, 0.85, 1.00, 1.00)],
        "G": [(0.00, 0.00, 0.14, 0.48)],
        "H": [(0.08, 0.00, 0.24, 0.042)],
    }
    pids = list(fspec["panels"].keys())
    pair_h, pair_w, cols, margin, hdr = 400, 1100, 2, 18, 34
    rows = (len(pids) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * pair_w + (cols + 1) * margin, rows * (pair_h + hdr) + (rows + 1) * margin), (245, 245, 245))
    d2 = ImageDraw.Draw(sheet)
    f2 = ImageFont.truetype(font_path, 20) if font_path else ImageFont.load_default()
    ow, oh = im_orig.size
    for idx, pid in enumerate(pids):
        r, c = divmod(idx, cols)
        x0, y0 = margin + c * (pair_w + margin), margin + r * (pair_h + hdr + margin)
        d2.rectangle([x0, y0, x0 + pair_w, y0 + hdr + pair_h], fill=(255, 255, 255), outline=(180, 180, 180), width=2)
        d2.text((x0 + 10, y0 + 6), f"Panel {pid} — Left: Original | Right: Replicated", fill=(20, 20, 20), font=f2)
        bx = orig_boxes[pid]
        crop_o = im_orig.crop((int(ow * bx[0]), int(oh * bx[1]), int(ow * bx[2]), int(oh * bx[3])))
        if pid in orig_masks:
            md = ImageDraw.Draw(crop_o)
            cw, ch = crop_o.size
            for mx0, my0, mx1, my1 in orig_masks[pid]:
                md.rectangle([int(cw * mx0), int(ch * my0), int(cw * mx1), int(ch * my1)], fill=(255, 255, 255))
        rep_p = Image.open(panels_dir / f"sfig07_{pid}.png").convert("RGB")
        half_w = (pair_w - 24) // 2
        for k, im_s in enumerate([crop_o, rep_p]):
            sc = min(half_w / max(im_s.width, 1), (pair_h - 10) / max(im_s.height, 1))
            nw, nh = max(1, int(im_s.width * sc)), max(1, int(im_s.height * sc))
            px = x0 + 8 + k * (half_w + 8) + (half_w - nw) // 2
            py = y0 + hdr + 5 + (pair_h - 10 - nh) // 2
            sheet.paste(im_s.resize((nw, nh), Image.Resampling.LANCZOS), (px, py))
    sheet.save(str(rev_panels_dir / "sfig07_contact_sheet.png"))
    print(f"[CONTACT] {rev_panels_dir / 'sfig07_contact_sheet.png'}")


if __name__ == "__main__":
    compose_sfig07(contact_only="--contact-only" in sys.argv)
