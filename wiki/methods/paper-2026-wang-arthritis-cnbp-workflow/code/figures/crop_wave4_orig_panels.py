#!/usr/bin/env python3
"""
Pre-cut and catalog all 50 official 400-DPI Wave 4 (SFig8-SFig13) original panels
into review/orig_panels/sfig08..sfig13/ with preview verification grids and
review/orig_panels/wave4_crop_manifest.json.
Zero hardcoded local paths.
"""
from __future__ import annotations

import hashlib
import json
import os
from datetime import datetime, timezone
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont


def resolve_root() -> Path:
    env = os.environ.get("PAPER_ROOT", "").strip()
    if env and Path(env).is_dir():
        return Path(env).resolve()
    return Path(__file__).resolve().parents[2]


def find_serif_bold_font() -> str | None:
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


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()


# Exact normalized (x0, y0, x1, y1) crop boxes & optional neighbor masks on SFig8..SFig13
WAVE4_SPECS = {
    "sfig08": {
        "orig": "intake/figures_official/SFig8.png",
        "boxes": {
            "A": (0.002, 0.002, 0.998, 0.650),
            "B": (0.002, 0.650, 0.998, 0.867),
            "C": (0.002, 0.869, 0.345, 0.998),
            "D": (0.375, 0.871, 0.998, 0.998),
        },
        "masks": {},
    },
    "sfig09": {
        "orig": "intake/figures_official/SFig9.png",
        "boxes": {
            "A": (0.002, 0.002, 0.352, 0.998),
            "B": (0.336, 0.002, 0.658, 0.998),
            "C": (0.594, 0.002, 0.998, 0.998),
        },
        "masks": {
            "A": [(0.935, 0.00, 1.00, 0.78)],
            "B": [(0.00, 0.76, 0.12, 1.00), (0.80, 0.35, 1.00, 0.50)],
            "C": [(0.00, 0.00, 0.14, 0.30), (0.00, 0.57, 0.14, 1.00)],
        },
    },
    "sfig10": {
        "orig": "intake/figures_official/SFig10.png",
        "boxes": {
            "A": (0.002, 0.002, 0.160, 0.252),
            "B": (0.160, 0.002, 0.658, 0.256),
            "C": (0.652, 0.002, 0.785, 0.252),
            "D": (0.788, 0.002, 0.998, 0.252),
            "E": (0.002, 0.254, 0.242, 0.478),
            "F": (0.285, 0.254, 0.590, 0.482),
            "G": (0.630, 0.254, 0.815, 0.478),
            "H": (0.838, 0.254, 0.998, 0.486),
            "I": (0.002, 0.482, 0.332, 0.734),
            "J": (0.334, 0.482, 0.562, 0.720),
            "K": (0.565, 0.482, 0.760, 0.720),
            "L": (0.760, 0.482, 0.998, 0.720),
            "M": (0.002, 0.733, 0.155, 0.998),
            "N": (0.190, 0.733, 0.735, 0.998),
        },
        "masks": {
            "B": [(0.985, 0.00, 1.00, 0.14)],
            "C": [(0.00, 0.40, 0.05, 0.85)],
        },
    },
    "sfig11": {
        "orig": "intake/figures_official/SFig11.png",
        "boxes": {
            "A": (0.002, 0.002, 0.242, 0.195),
            "B": (0.252, 0.002, 0.495, 0.195),
            "C": (0.495, 0.002, 0.998, 0.205),
            "D": (0.002, 0.206, 0.305, 0.375),
            "E": (0.312, 0.206, 0.560, 0.382),
            "F": (0.585, 0.206, 0.998, 0.382),
            "G": (0.002, 0.398, 0.232, 0.578),
            "H": (0.242, 0.398, 0.455, 0.578),
            "I": (0.468, 0.398, 0.650, 0.578),
            "J": (0.665, 0.398, 0.998, 0.592),
            "K": (0.002, 0.592, 0.998, 0.735),
            "L": (0.002, 0.738, 0.232, 0.922),
            "M": (0.236, 0.738, 0.560, 0.916),
            "N": (0.570, 0.738, 0.998, 0.916),
            "O": (0.002, 0.918, 0.570, 0.998),
        },
        "masks": {
            "L": [(0.00, 0.955, 0.14, 1.00)],
        },
    },
    "sfig12": {
        "orig": "intake/figures_official/SFig12.png",
        "boxes": {
            "A": (0.002, 0.002, 0.325, 0.228),
            "B": (0.365, 0.002, 0.998, 0.228),
            "C": (0.002, 0.226, 0.640, 0.432),
            "D": (0.642, 0.226, 0.998, 0.432),
            "E": (0.002, 0.433, 0.365, 0.706),
            "F": (0.405, 0.433, 0.720, 0.726),
            "G": (0.785, 0.433, 0.998, 0.718),
            "H": (0.002, 0.722, 0.198, 0.998),
            "I": (0.204, 0.722, 0.495, 0.998),
            "J": (0.498, 0.727, 0.788, 0.998),
            "K": (0.805, 0.722, 0.998, 0.998),
        },
        "masks": {
            "C": [(0.65, 0.00, 0.85, 0.045)],
            "D": [(0.00, 0.90, 0.18, 1.00)],
        },
    },
    "sfig13": {
        "orig": "intake/figures_official/SFig13.png",
        "boxes": {
            "A": (0.002, 0.002, 0.998, 0.495),
            "B": (0.002, 0.495, 0.998, 0.835),
            "C": (0.002, 0.835, 0.998, 0.998),
        },
        "masks": {},
    },
}


def main() -> None:
    root = resolve_root()
    out_root = root / "review" / "orig_panels"
    out_root.mkdir(parents=True, exist_ok=True)
    font_path = find_serif_bold_font()
    fnt = ImageFont.truetype(font_path, 18) if font_path else ImageFont.load_default()

    manifest = {
        "schema_version": 1,
        "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "figures": {},
        "total_figures": len(WAVE4_SPECS),
        "total_panels": 0,
    }

    for fid, cfg in WAVE4_SPECS.items():
        orig_p = root / cfg["orig"]
        im = Image.open(orig_p).convert("RGB")
        ow, oh = im.size
        fdir = out_root / fid
        fdir.mkdir(parents=True, exist_ok=True)

        panels_meta = {}
        crops = []
        for pid, bx in cfg["boxes"].items():
            px0, py0, px1, py1 = int(ow * bx[0]), int(oh * bx[1]), int(ow * bx[2]), int(oh * bx[3])
            crop = im.crop((px0, py0, px1, py1))
            if pid in cfg.get("masks", {}):
                md = ImageDraw.Draw(crop)
                cw, ch = crop.size
                for mx0, my0, mx1, my1 in cfg["masks"][pid]:
                    md.rectangle([int(cw * mx0), int(ch * my0), int(cw * mx1), int(ch * my1)], fill=(255, 255, 255))
            out_p = fdir / f"{fid}_{pid}.png"
            crop.save(str(out_p))
            panels_meta[pid] = {
                "path": out_p.relative_to(root).as_posix(),
                "norm_box": list(bx),
                "pixel_box": [px0, py0, px1, py1],
                "size_px": [crop.width, crop.height],
                "sha256": sha256_file(out_p),
            }
            crops.append((pid, crop))

        # Build visual preview sheet for QA inspection of every single crop
        cols = min(3, len(crops))
        rows = (len(crops) + cols - 1) // cols
        cell_w, cell_h, hdr, pad = 420, 310, 28, 12
        sheet = Image.new("RGB", (cols * cell_w + (cols + 1) * pad, rows * (cell_h + hdr) + (rows + 1) * pad), (240, 240, 240))
        dr = ImageDraw.Draw(sheet)
        for idx, (pid, crop) in enumerate(crops):
            r, c = divmod(idx, cols)
            x0 = pad + c * (cell_w + pad)
            y0 = pad + r * (cell_h + hdr + pad)
            dr.rectangle([x0, y0, x0 + cell_w, y0 + hdr + cell_h], fill=(255, 255, 255), outline=(140, 140, 140), width=2)
            dr.text((x0 + 8, y0 + 4), f"{fid}_{pid} ({crop.width}x{crop.height}px)", fill=(20, 20, 20), font=fnt)
            sc = min((cell_w - 12) / max(crop.width, 1), (cell_h - 10) / max(crop.height, 1))
            nw, nh = max(1, int(crop.width * sc)), max(1, int(crop.height * sc))
            px = x0 + (cell_w - nw) // 2
            py = y0 + hdr + (cell_h - nh) // 2
            sheet.paste(crop.resize((nw, nh), Image.Resampling.LANCZOS), (px, py))
        prev_p = out_root / f"{fid}_orig_preview.png"
        sheet.save(str(prev_p))

        manifest["figures"][fid] = {
            "orig_image": cfg["orig"],
            "orig_size_px": [ow, oh],
            "preview_grid": prev_p.relative_to(root).as_posix(),
            "panel_count": len(panels_meta),
            "panels": panels_meta,
        }
        manifest["total_panels"] += len(panels_meta)
        print(f"[CROPPED] {fid}: {len(panels_meta)} panels -> {fdir} (preview: {prev_p.name})")

    man_p = out_root / "wave4_crop_manifest.json"
    man_p.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[MANIFEST] {man_p} ({manifest['total_figures']} figures, {manifest['total_panels']} panels)")


if __name__ == "__main__":
    main()
