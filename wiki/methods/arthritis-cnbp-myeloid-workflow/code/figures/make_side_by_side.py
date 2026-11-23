#!/usr/bin/env python
"""Generate side-by-side comparison PNG (official left, replica right, height <= 1400px, < 5MB)."""
import argparse
import os
from PIL import Image, ImageDraw, ImageFont


def make_side_by_side(official_path: str, replica_path: str, out_path: str,
                      max_height: int = 1380, gap: int = 24, header_h: int = 40):
    im_orig = Image.open(official_path).convert("RGB")
    im_rep = Image.open(replica_path).convert("RGB")

    # Normalize both to identical target height <= max_height - header_h
    target_h = min(max_height - header_h, max(im_orig.height, im_rep.height))
    orig_w = max(1, int(round(im_orig.width * (target_h / im_orig.height))))
    rep_w = max(1, int(round(im_rep.width * (target_h / im_rep.height))))

    im_orig_r = im_orig.resize((orig_w, target_h), Image.Resampling.LANCZOS)
    im_rep_r = im_rep.resize((rep_w, target_h), Image.Resampling.LANCZOS)

    total_w = orig_w + gap + rep_w
    total_h = target_h + header_h
    canvas = Image.new("RGB", (total_w, total_h), (255, 255, 255))
    draw = ImageDraw.Draw(canvas)

    try:
        font = ImageFont.truetype("arialbd.ttf", 22)
    except Exception:
        font = ImageFont.load_default()

    # Header bar
    draw.rectangle([0, 0, orig_w, header_h - 2], fill=(235, 240, 248))
    draw.rectangle([orig_w + gap, 0, total_w, header_h - 2], fill=(235, 248, 240))
    draw.text((12, 8), f"Official ({im_orig.width}x{im_orig.height}, AR={im_orig.width/im_orig.height:.3f})", fill=(20, 40, 70), font=font)
    draw.text((orig_w + gap + 12, 8), f"Replica ({im_rep.width}x{im_rep.height}, AR={im_rep.width/im_rep.height:.3f})", fill=(20, 70, 40), font=font)

    canvas.paste(im_orig_r, (0, header_h))
    canvas.paste(im_rep_r, (orig_w + gap, header_h))
    # Subtle divider line
    draw.rectangle([orig_w + gap // 2 - 1, header_h, orig_w + gap // 2 + 1, total_h], fill=(200, 200, 200))

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    canvas.save(out_path, optimize=True, compress_level=9)
    size_mb = os.path.getsize(out_path) / (1024 * 1024)
    # If > 4.5 MB, scale down slightly
    if size_mb > 4.5:
        scale = 0.85
        canvas = canvas.resize((int(total_w * scale), int(total_h * scale)), Image.Resampling.LANCZOS)
        canvas.save(out_path, optimize=True, compress_level=9)
        size_mb = os.path.getsize(out_path) / (1024 * 1024)

    ar_orig = im_orig.width / im_orig.height
    ar_rep = im_rep.width / im_rep.height
    ar_delta_pct = (ar_rep - ar_orig) / ar_orig * 100.0
    print(f"Saved {out_path}: {canvas.width}x{canvas.height} px, {size_mb:.2f} MB | "
          f"Orig={im_orig.width}x{im_orig.height} (AR={ar_orig:.4f}), "
          f"Rep={im_rep.width}x{im_rep.height} (AR={ar_rep:.4f}), delta={ar_delta_pct:+.2f}%")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--official", required=True)
    ap.add_argument("--replica", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--max-height", type=int, default=1380)
    args = ap.parse_args()
    make_side_by_side(args.official, args.replica, args.out, args.max_height)
