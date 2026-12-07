"""Lossless 1.000000 PyMuPDF figure compositor + side-by-side + 1:1 cropped contact sheets.

Reads src/figures/panel_spec.yaml, places every atomic panel PDF strictly at 1:1
(pure translation, zero rescaling), stamps bold panel letters, renders 300-DPI PNG,
builds review/<fig>_side_by_side.png, and builds 4-6 pair cropped contact sheets
under review/panels/<fig>_contact_sheet_*.png.
"""
from __future__ import annotations

import argparse
import math
import os
from pathlib import Path
import pymupdf
import yaml
from PIL import Image, ImageDraw, ImageFont

PAPER_ROOT = Path(__file__).resolve().parents[2]
SPEC_PATH = PAPER_ROOT / "src" / "figures" / "panel_spec.yaml"


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates: list[str] = []
    env_font = os.environ.get("RWIKI_FONT_PATH", "").strip()
    if env_font:
        candidates.append(env_font)
    font_names = ("arialbd.ttf", "arial.ttf", "DejaVuSans-Bold.ttf", "DejaVuSans.ttf")
    windir = os.environ.get("WINDIR", "").strip()
    if windir:
        font_dir = Path(windir) / "Fonts"
        candidates.extend(str(font_dir / nm) for nm in font_names)
    candidates.extend(font_names)
    for cand in candidates:
        try:
            return ImageFont.truetype(cand, size=size)
        except OSError:
            continue
    return ImageFont.load_default()


def compose_one(fig_id: str) -> None:
    spec = yaml.safe_load(SPEC_PATH.read_text(encoding="utf-8"))
    fcfg = spec["figures"][fig_id]
    W_in = float(fcfg["canvas_width_in"])
    H_in = float(fcfg["canvas_height_in"])

    doc = pymupdf.open()
    page = doc.new_page(width=W_in * 72.0, height=H_in * 72.0)

    panels = fcfg["panels"]
    for pid, pcfg in panels.items():
        pdf_path = PAPER_ROOT / pcfg["pdf"]
        if not pdf_path.is_file():
            raise FileNotFoundError(f"Missing atomic panel PDF: {pdf_path}")
        x_pt = float(pcfg["x_in"]) * 72.0
        y_pt = float(pcfg["y_in"]) * 72.0
        with pymupdf.open(str(pdf_path)) as src:
            srect = src[0].rect
            # STRICT 1.000000 pure translation — zero rescaling!
            target = pymupdf.Rect(x_pt, y_pt, x_pt + srect.width, y_pt + srect.height)
            page.show_pdf_page(target, src, 0)

        # Stamp crisp bold panel letter at top-left corner of panel slot (tight to top-left margin for zero tick collision)
        page.insert_text(
            pymupdf.Point(x_pt + 1.0, y_pt + 12.0),
            pid,
            fontsize=15.0,
            fontname="hebo",
            color=(0.06, 0.06, 0.06),
        )

    # Optional bottom/shared banners (e.g. Fig 3 bottom comparison bracket)
    for b in fcfg.get("banners") or []:
        bx = float(b["x_in"]) * 72.0
        by = float(b["y_in"]) * 72.0
        bw = float(b["width_in"]) * 72.0
        bh = float(b["height_in"]) * 72.0
        txt = str(b["text"])
        # Draw thin top rule matching original Fig 3 bottom bracket
        line_y = by + 3.0
        page.draw_line(
            pymupdf.Point(bx + 12.0, line_y),
            pymupdf.Point(bx + bw - 12.0, line_y),
            color=(0.07, 0.07, 0.07),
            width=0.9,
        )
        tw = pymupdf.get_text_length(txt, fontname="helv", fontsize=11.0)
        page.insert_text(
            pymupdf.Point(bx + (bw - tw) / 2.0, by + bh - 5.0),
            txt,
            fontsize=11.0,
            fontname="helv",
            color=(0.07, 0.07, 0.07),
        )

    out_pdf = PAPER_ROOT / "runs" / f"{fig_id}.pdf"
    out_png = PAPER_ROOT / "runs" / f"{fig_id}.png"
    out_pdf.parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(out_pdf))
    pix = page.get_pixmap(matrix=pymupdf.Matrix(300 / 72.0, 300 / 72.0), alpha=False)
    pix.save(str(out_png))
    doc.close()
    print(f"Composed {fig_id}: {out_pdf} ({W_in}x{H_in} in, {pix.width}x{pix.height} px)")

    # Side-by-side comparison vs 400-DPI original
    orig_img_path = PAPER_ROOT / fcfg["orig_source_image"]
    if orig_img_path.is_file():
        orig = Image.open(orig_img_path).convert("RGB")
        repl = Image.open(out_png).convert("RGB")
        target_h = 2200
        o_w = int(round(orig.width * target_h / orig.height))
        r_w = int(round(repl.width * target_h / repl.height))
        orig_r = orig.resize((o_w, target_h), Image.Resampling.LANCZOS)
        repl_r = repl.resize((r_w, target_h), Image.Resampling.LANCZOS)
        pad = 40
        header = 70
        canvas = Image.new("RGB", (o_w + r_w + 3 * pad, target_h + header + pad), (255, 255, 255))
        draw = ImageDraw.Draw(canvas)
        fnt = load_font(34)
        draw.text((pad, 18), f"Original {fig_id.upper()} (Sun et al., IJBM 2025)", fill=(20, 20, 20), font=fnt)
        draw.text((o_w + 2 * pad, 18), f"Replicated {fig_id.upper()} (Plan A Lossless 1:1)", fill=(20, 20, 20), font=fnt)
        canvas.paste(orig_r, (pad, header))
        canvas.paste(repl_r, (o_w + 2 * pad, header))
        sbs_path = PAPER_ROOT / "review" / f"{fig_id}_side_by_side.png"
        sbs_path.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(sbs_path)
        print(f"Saved side-by-side: {sbs_path}")

    # Cropped 1:1 panel-to-panel contact sheets (4-6 pairs per sheet)
    orig_dir = PAPER_ROOT / "review" / "orig_panels" / fig_id
    rep_dir = PAPER_ROOT / "runs" / "panels" / fig_id
    cs_dir = PAPER_ROOT / "review" / "panels"
    cs_dir.mkdir(parents=True, exist_ok=True)

    panel_ids = list(panels.keys())
    per_sheet = 5
    n_sheets = math.ceil(len(panel_ids) / per_sheet)
    fnt_lbl = load_font(26)
    for si in range(n_sheets):
        chunk = panel_ids[si * per_sheet : (si + 1) * per_sheet]
        row_h = 460
        col_w = 560
        gap = 24
        head = 56
        sheet_w = 2 * col_w + 3 * gap + 80
        sheet_h = head + len(chunk) * (row_h + gap) + gap
        sheet = Image.new("RGB", (sheet_w, sheet_h), (252, 252, 252))
        dr = ImageDraw.Draw(sheet)
        dr.text((80 + gap, 12), f"{fig_id.upper()} Original (400-DPI crop)", fill=(20, 20, 20), font=fnt_lbl)
        dr.text((80 + 2 * gap + col_w, 12), f"{fig_id.upper()} Replicated (Atomic PDF)", fill=(20, 20, 20), font=fnt_lbl)

        for r_i, pid in enumerate(chunk):
            y0 = head + r_i * (row_h + gap)
            dr.text((18, y0 + row_h // 2 - 16), pid, fill=(17, 17, 17), font=load_font(36))
            for c_i, img_p in enumerate([orig_dir / f"{pid}.png", rep_dir / f"{fig_id}_{pid}.png"]):
                x0 = 80 + gap + c_i * (col_w + gap)
                dr.rectangle([x0 - 1, y0 - 1, x0 + col_w + 1, y0 + row_h + 1], outline=(210, 210, 210), width=1)
                if img_p.is_file():
                    im = Image.open(img_p).convert("RGB")
                    scale = min(col_w / im.width, row_h / im.height)
                    nw, nh = max(1, int(im.width * scale)), max(1, int(im.height * scale))
                    im_r = im.resize((nw, nh), Image.Resampling.LANCZOS)
                    sheet.paste(im_r, (x0 + (col_w - nw) // 2, y0 + (row_h - nh) // 2))
        suffix = f"_{si + 1}" if n_sheets > 1 else ""
        cs_path = cs_dir / f"{fig_id}_contact_sheet{suffix}.png"
        sheet.save(cs_path)
        print(f"Saved contact sheet: {cs_path}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("figures", nargs="+")
    args = ap.parse_args()
    for f in args.figures:
        compose_one(f)
