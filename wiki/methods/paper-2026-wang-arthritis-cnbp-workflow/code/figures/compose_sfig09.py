#!/usr/bin/env python3
"""
Lossless 1.000000 Pure-Translation Vector PDF Compositor + QA Contact Sheet for sfig09.
Replicates computable panel A (GSE225731 multivariable lm forest plot); S9B/S9C excluded per Gate 1 Option B.
Directly reuses pre-verified official crop review/orig_panels/sfig09/sfig09_A.png. Zero hardcoded local paths.
"""
from __future__ import annotations

import os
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


def compose_sfig09() -> None:
    root = resolve_root()
    spec = yaml.safe_load((root / "src" / "figures" / "panel_spec_wave4.yaml").read_text(encoding="utf-8"))
    fspec = spec["figures"]["sfig09"]

    W_pt = float(fspec["canvas_width_in"]) * 72.0
    H_pt = float(fspec["canvas_height_in"]) * 72.0

    doc = pymupdf.open()
    page = doc.new_page(width=W_pt, height=H_pt)
    page.draw_rect(pymupdf.Rect(0, 0, W_pt, H_pt), fill=(1, 1, 1), color=None)

    font_path = find_serif_bold_font()
    fontname = "timesbd" if font_path else "tibo"
    kw = {"fontname": fontname, "fontfile": font_path} if font_path else {"fontname": "tibo"}

    panels_dir = root / "runs" / "panels" / "sfig09"
    for pid, pcfg in fspec["panels"].items():
        pdf_p = panels_dir / f"sfig09_{pid}.pdf"
        if not pdf_p.exists():
            raise FileNotFoundError(f"Missing panel PDF: {pdf_p}")
        src = pymupdf.open(str(pdf_p))
        sp = src[0]
        x0, y0 = float(pcfg["x_in"]) * 72.0, float(pcfg["y_in"]) * 72.0
        w_pt, h_pt = float(pcfg["width_in"]) * 72.0, float(pcfg["height_in"]) * 72.0
        assert abs(sp.rect.width - w_pt) <= 1.0 and abs(sp.rect.height - h_pt) <= 1.0, (
            f"Scale drift on sfig09_{pid}: src=({sp.rect.width:.2f},{sp.rect.height:.2f}) vs spec=({w_pt:.2f},{h_pt:.2f})"
        )
        page.show_pdf_page(pymupdf.Rect(x0, y0, x0 + sp.rect.width, y0 + sp.rect.height), src, 0)
        src.close()
        page.insert_text(pymupdf.Point(8.0, y0 + 16.0), pid, fontsize=15.0, color=(0.05, 0.05, 0.05), **kw)

    out_pdf = root / "figures" / "sfig09.pdf"
    out_png = root / "figures" / "sfig09.png"
    out_pdf.parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(out_pdf), deflate=True, garbage=3)
    page.get_pixmap(dpi=300).save(str(out_png))
    doc.close()
    print(f"[COMPOSED] {out_pdf} & {out_png} (font={font_path})")

    orig_a = Image.open(root / "review" / "orig_panels" / "sfig09" / "sfig09_A.png").convert("RGB")
    rep_full = Image.open(out_png).convert("RGB")
    target_h = 900
    o_w = int(orig_a.width * target_h / orig_a.height)
    r_w = int(rep_full.width * target_h / rep_full.height)
    hdr_h, gap = 56, 24
    canvas = Image.new("RGB", (o_w + r_w + gap * 3, target_h + hdr_h + gap), (255, 255, 255))
    dr = ImageDraw.Draw(canvas)
    fnt = ImageFont.truetype(font_path, 26) if font_path else ImageFont.load_default()
    dr.text((gap, 12), "Original SFig 9A (GSE225731; B/C excluded Gate 1)", fill=(20, 20, 20), font=fnt)
    dr.text((gap * 2 + o_w, 12), "Replicated sfig09 A (GSE225731 frozen lm)", fill=(20, 20, 20), font=fnt)
    canvas.paste(orig_a.resize((o_w, target_h), Image.Resampling.LANCZOS), (gap, hdr_h))
    canvas.paste(rep_full.resize((r_w, target_h), Image.Resampling.LANCZOS), (gap * 2 + o_w, hdr_h))
    rev_dir = root / "review"
    rev_panels = rev_dir / "panels"
    rev_panels.mkdir(parents=True, exist_ok=True)
    canvas.save(str(rev_dir / "sfig09_side_by_side.png"))

    # Contact sheet pairing official sfig09_A crop directly against replicated sfig09_A
    pair_w, pair_h, margin, hdr = 1400, 740, 20, 38
    sheet = Image.new("RGB", (pair_w + 2 * margin, pair_h + hdr + 2 * margin), (242, 242, 242))
    d2 = ImageDraw.Draw(sheet)
    f2 = ImageFont.truetype(font_path, 22) if font_path else ImageFont.load_default()
    x0, y0 = margin, margin
    d2.rectangle([x0, y0, x0 + pair_w, y0 + hdr + pair_h], fill=(255, 255, 255), outline=(170, 170, 170), width=2)
    d2.text((x0 + 12, y0 + 6), "sfig09_A — Left: Official SFig9A Crop | Right: Replicated (S9B/S9C externally excluded Gate 1)", fill=(20, 20, 20), font=f2)
    rep_a = Image.open(panels_dir / "sfig09_A.png").convert("RGB")
    hw = (pair_w - 24) // 2
    for k, im_s in enumerate([orig_a, rep_a]):
        sc = min(hw / max(im_s.width, 1), (pair_h - 14) / max(im_s.height, 1))
        nw, nh = max(1, int(im_s.width * sc)), max(1, int(im_s.height * sc))
        px = x0 + 8 + k * (hw + 8) + (hw - nw) // 2
        py = y0 + hdr + 7 + (pair_h - 14 - nh) // 2
        sheet.paste(im_s.resize((nw, nh), Image.Resampling.LANCZOS), (px, py))
    cs_path = rev_panels / "sfig09_contact_sheet.png"
    sheet.save(str(cs_path))
    print(f"[CONTACT] {cs_path}")


if __name__ == "__main__":
    compose_sfig09()
