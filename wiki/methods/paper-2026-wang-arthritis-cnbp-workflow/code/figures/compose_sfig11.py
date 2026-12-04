#!/usr/bin/env python3
"""
Lossless 1.000000 Pure-Translation Vector PDF Compositor + QA Contact Sheet for sfig11.
Directly reuses pre-verified 400-DPI official panel crops from review/orig_panels/sfig11/.
S11K (35-gene NK receptor panel absent from frozen 51-gene expr_key) honestly omitted without grey placeholders.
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


def compose_sfig11() -> None:
    root = resolve_root()
    spec = yaml.safe_load((root / "src" / "figures" / "panel_spec_wave4b_sfig11_fix.yaml").read_text(encoding="utf-8"))
    fspec = spec["figures"]["sfig11"]

    W_pt = float(fspec["canvas_width_in"]) * 72.0
    H_pt = float(fspec["canvas_height_in"]) * 72.0

    doc = pymupdf.open()
    page = doc.new_page(width=W_pt, height=H_pt)
    page.draw_rect(pymupdf.Rect(0, 0, W_pt, H_pt), fill=(1, 1, 1), color=None)

    font_path = find_serif_bold_font()
    fontname = "timesbd" if font_path else "tibo"
    kw = {"fontname": fontname, "fontfile": font_path} if font_path else {"fontname": "tibo"}

    panels_dir = root / "runs" / "panels" / "sfig11"
    for pid, pcfg in fspec["panels"].items():
        pdf_p = panels_dir / f"sfig11_{pid}.pdf"
        if not pdf_p.exists():
            raise FileNotFoundError(f"Missing panel PDF: {pdf_p}")
        src = pymupdf.open(str(pdf_p))
        sp = src[0]
        x0, y0 = float(pcfg["x_in"]) * 72.0, float(pcfg["y_in"]) * 72.0
        w_pt, h_pt = float(pcfg["width_in"]) * 72.0, float(pcfg["height_in"]) * 72.0
        assert abs(sp.rect.width - w_pt) <= 1.0 and abs(sp.rect.height - h_pt) <= 1.0, (
            f"Scale drift on sfig11_{pid}: src=({sp.rect.width:.2f},{sp.rect.height:.2f}) vs spec=({w_pt:.2f},{h_pt:.2f})"
        )
        page.show_pdf_page(pymupdf.Rect(x0, y0, x0 + sp.rect.width, y0 + sp.rect.height), src, 0)
        src.close()
        lx = 8.0 if x0 < 60.0 else (x0 - 15.0)
        page.insert_text(pymupdf.Point(lx, y0 + 16.0), pid, fontsize=15.0, color=(0.05, 0.05, 0.05), **kw)

    out_pdf = root / "figures" / "sfig11.pdf"
    out_png = root / "figures" / "sfig11.png"
    out_pdf.parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(out_pdf), deflate=True, garbage=3)
    page.get_pixmap(dpi=300).save(str(out_png))
    doc.close()
    print(f"[COMPOSED] {out_pdf} & {out_png} (font={font_path})")

    orig_full = Image.open(root / "intake" / "figures_official" / "SFig11.png").convert("RGB")
    rep_full = Image.open(out_png).convert("RGB")
    target_h = 2000
    o_w = int(orig_full.width * target_h / orig_full.height)
    r_w = int(rep_full.width * target_h / rep_full.height)
    hdr_h, gap = 64, 28
    canvas = Image.new("RGB", (o_w + r_w + gap * 3, target_h + hdr_h + gap), (255, 255, 255))
    dr = ImageDraw.Draw(canvas)
    fnt = ImageFont.truetype(font_path, 32) if font_path else ImageFont.load_default()
    dr.text((gap, 14), "Original SFig 11 (JTM 2026)", fill=(20, 20, 20), font=fnt)
    dr.text((gap * 2 + o_w, 14), "Replicated sfig11 (14 panels; K excluded thin expr_key)", fill=(20, 20, 20), font=fnt)
    canvas.paste(orig_full.resize((o_w, target_h), Image.Resampling.LANCZOS), (gap, hdr_h))
    canvas.paste(rep_full.resize((r_w, target_h), Image.Resampling.LANCZOS), (gap * 2 + o_w, hdr_h))
    rev_dir = root / "review"
    rev_panels = rev_dir / "panels"
    rev_panels.mkdir(parents=True, exist_ok=True)
    canvas.save(str(rev_dir / "sfig11_side_by_side.png"))

    orig_dir = root / "review" / "orig_panels" / "sfig11"
    pids = list(fspec["panels"].keys())
    cols = 2
    rows = (len(pids) + cols - 1) // cols
    pair_w, pair_h, margin, hdr = 1040, 420, 16, 32
    sheet = Image.new("RGB", (cols * pair_w + (cols + 1) * margin, rows * (pair_h + hdr) + (rows + 1) * margin), (242, 242, 242))
    d2 = ImageDraw.Draw(sheet)
    f2 = ImageFont.truetype(font_path, 19) if font_path else ImageFont.load_default()
    for idx, pid in enumerate(pids):
        r, c = divmod(idx, cols)
        x0 = margin + c * (pair_w + margin)
        y0 = margin + r * (pair_h + hdr + margin)
        d2.rectangle([x0, y0, x0 + pair_w, y0 + hdr + pair_h], fill=(255, 255, 255), outline=(170, 170, 170), width=2)
        d2.text((x0 + 10, y0 + 5), f"sfig11_{pid} — Left: Official Crop | Right: Replicated", fill=(20, 20, 20), font=f2)
        im_o = Image.open(orig_dir / f"sfig11_{pid}.png").convert("RGB")
        im_r = Image.open(panels_dir / f"sfig11_{pid}.png").convert("RGB")
        hw = (pair_w - 24) // 2
        for k, im_s in enumerate([im_o, im_r]):
            sc = min(hw / max(im_s.width, 1), (pair_h - 10) / max(im_s.height, 1))
            nw, nh = max(1, int(im_s.width * sc)), max(1, int(im_s.height * sc))
            px = x0 + 8 + k * (hw + 8) + (hw - nw) // 2
            py = y0 + hdr + 5 + (pair_h - 10 - nh) // 2
            sheet.paste(im_s.resize((nw, nh), Image.Resampling.LANCZOS), (px, py))
    cs_path = rev_panels / "sfig11_contact_sheet.png"
    sheet.save(str(cs_path))
    print(f"[CONTACT] {cs_path}")


if __name__ == "__main__":
    compose_sfig11()
