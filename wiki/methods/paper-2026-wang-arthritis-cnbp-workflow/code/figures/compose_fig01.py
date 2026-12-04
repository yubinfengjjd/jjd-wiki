#!/usr/bin/env python3
"""
Lossless 1.000000 Pure-Translation Vector PDF Compositor + Clean QA Contact Sheet for fig01
Zero hardcoded local paths or font paths: resolves PAPER_ROOT via env/--file and font via RWIKI_SERIF_BOLD_FONT / matplotlib.font_manager.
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


def hex_to_rgb01(h: str) -> tuple[float, float, float]:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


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


def compose_figure(fig_id: str, contact_only: bool = False) -> None:
    root = resolve_root()
    spec = yaml.safe_load((root / "src" / "figures" / "panel_spec.yaml").read_text(encoding="utf-8"))
    fspec = spec["figures"][fig_id]

    W_pt = float(fspec["canvas_width_in"]) * 72.0
    H_pt = float(fspec["canvas_height_in"]) * 72.0

    font_path = find_serif_bold_font()
    fontname = "timesbd" if font_path else "tibo"
    panels_dir = root / "runs" / "panels" / fig_id
    out_fig_dir = root / "figures"
    out_fig_dir.mkdir(parents=True, exist_ok=True)
    out_pdf, out_png = out_fig_dir / f"{fig_id}.pdf", out_fig_dir / f"{fig_id}.png"

    if not contact_only:
        doc = pymupdf.open()
        page = doc.new_page(width=W_pt, height=H_pt)
        page.draw_rect(pymupdf.Rect(0, 0, W_pt, H_pt), fill=(1, 1, 1), color=None)

        for ban in fspec.get("banners", []):
            rx0, ry0 = float(ban["x_in"]) * 72.0, float(ban["y_in"]) * 72.0
            rw, rh   = float(ban["w_in"]) * 72.0, float(ban["h_in"]) * 72.0
            page.draw_rect(pymupdf.Rect(rx0, ry0, rx0 + rw, ry0 + rh), fill=hex_to_rgb01(ban["fill"]), color=None)
            kw = {"fontname": fontname, "fontfile": font_path} if font_path else {"fontname": "tibo"}
            page.insert_textbox(pymupdf.Rect(rx0, ry0 + 2.5, rx0 + rw, ry0 + rh), ban["label"],
                                fontsize=13.0, color=(0.07, 0.07, 0.07), align=pymupdf.TEXT_ALIGN_CENTER, **kw)

        for pid, pcfg in fspec["panels"].items():
            pdf_p = panels_dir / f"{fig_id}_{pid}.pdf"
            if not pdf_p.exists():
                raise FileNotFoundError(f"Missing panel PDF: {pdf_p}")
            src = pymupdf.open(str(pdf_p))
            sp = src[0]
            x0, y0 = float(pcfg["x_in"]) * 72.0, float(pcfg["y_in"]) * 72.0
            w_pt, h_pt = float(pcfg["width_in"]) * 72.0, float(pcfg["height_in"]) * 72.0
            assert abs(sp.rect.width - w_pt) <= 1.0 and abs(sp.rect.height - h_pt) <= 1.0, (
                f"Scale drift on {fig_id}_{pid}: src=({sp.rect.width:.2f},{sp.rect.height:.2f}) vs spec=({w_pt:.2f},{h_pt:.2f})"
            )
            page.show_pdf_page(pymupdf.Rect(x0, y0, x0 + sp.rect.width, y0 + sp.rect.height), src, 0)
            src.close()

            kw = {"fontname": fontname, "fontfile": font_path} if font_path else {"fontname": "tibo"}
            page.insert_text(pymupdf.Point(x0 + 1.5, y0 + 13.0), pid, fontsize=15.0, color=(0.05, 0.05, 0.05), **kw)

        doc.save(str(out_pdf), deflate=True)
        page.get_pixmap(dpi=300).save(str(out_png))
        doc.close()
        print(f"[COMPOSED] {out_pdf} ({W_pt/72:.2f}x{H_pt/72:.2f} in, 1.000000 scale, font={font_path})")

    orig_path = root / "intake" / "figures_official" / "Fig1.png"
    rev_dir = root / "review"
    rev_panels_dir = rev_dir / "panels"
    rev_panels_dir.mkdir(parents=True, exist_ok=True)

    im_orig = Image.open(orig_path).convert("RGB")
    if not contact_only:
        im_rep  = Image.open(out_png).convert("RGB")
        target_h = 2200
        o_w = int(im_orig.width * target_h / im_orig.height)
        r_w = int(im_rep.width * target_h / im_rep.height)
        hdr_h, gap = 64, 28
        canvas = Image.new("RGB", (o_w + r_w + gap * 3, target_h + hdr_h + gap), (255, 255, 255))
        draw = ImageDraw.Draw(canvas)
        fnt = ImageFont.truetype(font_path, 34) if font_path else ImageFont.load_default()
        draw.text((gap, 14), "Original Fig1.png (JTM 2026)", fill=(20, 20, 20), font=fnt)
        draw.text((gap * 2 + o_w, 14), "Replicated fig01 (1:1 Vector Composed)", fill=(20, 20, 20), font=fnt)
        canvas.paste(im_orig.resize((o_w, target_h), Image.Resampling.LANCZOS), (gap, hdr_h))
        canvas.paste(im_rep.resize((r_w, target_h), Image.Resampling.LANCZOS), (gap * 2 + o_w, hdr_h))
        canvas.save(str(rev_dir / f"{fig_id}_side_by_side.png"))

    # Tight neighbor-free crop boxes on official Fig1.png
    orig_boxes = {
        "B": (0.455, 0.002, 0.725, 0.148),
        "C": (0.728, 0.002, 0.996, 0.148),
        "D": (0.458, 0.175, 0.735, 0.392),
        "E": (0.738, 0.175, 0.996, 0.392),
        "F": (0.004, 0.422, 0.405, 0.672),
        "G": (0.422, 0.422, 0.728, 0.662),
        "H": (0.732, 0.422, 0.996, 0.662),
        "I": (0.004, 0.692, 0.330, 0.999),
        "J": (0.335, 0.692, 0.773, 0.996),
        "K": (0.772, 0.661, 0.998, 0.996),
    }
    pids = list(fspec["panels"].keys())
    pair_h, pair_w, cols, margin, hdr = 460, 1120, 2, 20, 38
    rows = (len(pids) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * pair_w + (cols + 1) * margin, rows * (pair_h + hdr) + (rows + 1) * margin), (245, 245, 245))
    d2 = ImageDraw.Draw(sheet)
    f2 = ImageFont.truetype(font_path, 22) if font_path else ImageFont.load_default()
    ow, oh = im_orig.size
    for idx, pid in enumerate(pids):
        r, c = divmod(idx, cols)
        x0, y0 = margin + c * (pair_w + margin), margin + r * (pair_h + hdr + margin)
        d2.rectangle([x0, y0, x0 + pair_w, y0 + hdr + pair_h], fill=(255, 255, 255), outline=(180, 180, 180), width=2)
        d2.text((x0 + 12, y0 + 6), f"Panel {pid} — Left: Original 400-DPI Crop | Right: Replicated Panel", fill=(20, 20, 20), font=f2)
        bx = orig_boxes[pid]
        crop_o = im_orig.crop((int(ow * bx[0]), int(oh * bx[1]), int(ow * bx[2]), int(oh * bx[3])))
        if pid == "K":
            # Mask only the tiny top-left corner sliver from Panel 1H above while keeping all 6 legend dots 100% intact
            cw, ch = crop_o.size
            mw = int(cw * ((0.782 - bx[0]) / (bx[2] - bx[0])))
            mh = int(ch * ((0.698 - bx[1]) / (bx[3] - bx[1])))
            ImageDraw.Draw(crop_o).rectangle([0, 0, mw, mh], fill=(255, 255, 255))
        rep_p = Image.open(panels_dir / f"{fig_id}_{pid}.png").convert("RGB")
        half_w = (pair_w - 24) // 2
        for k, im_s in enumerate([crop_o, rep_p]):
            sc = min(half_w / max(im_s.width, 1), (pair_h - 12) / max(im_s.height, 1))
            nw, nh = max(1, int(im_s.width * sc)), max(1, int(im_s.height * sc))
            px = x0 + 8 + k * (half_w + 8) + (half_w - nw) // 2
            py = y0 + hdr + 6 + (pair_h - 12 - nh) // 2
            sheet.paste(im_s.resize((nw, nh), Image.Resampling.LANCZOS), (px, py))
    sheet.save(str(rev_panels_dir / f"{fig_id}_contact_sheet.png"))
    print(f"[CONTACT] {rev_panels_dir / f'{fig_id}_contact_sheet.png'}")


if __name__ == "__main__":
    import sys
    compose_figure("fig01", contact_only="--contact-only" in sys.argv)
