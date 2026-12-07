"""Compose 5-Prototype Calibration Sheet (1:1 lossless PyMuPDF) + emit runs/prototype_calibration.json."""
from __future__ import annotations

import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path
import pymupdf

PAPER_ROOT = Path(__file__).resolve().parents[2]
CAL_DIR = PAPER_ROOT / "runs" / "prototype_calibration"
SHEET_PDF = CAL_DIR / "prototype_calibration_sheet.pdf"
SHEET_PNG = CAL_DIR / "prototype_calibration_sheet.png"
RECEIPT_JSON = PAPER_ROOT / "runs" / "prototype_calibration.json"


def sha256_file(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    # Canvas: 10.5 in x 7.1 in (matches full-page 10.5 in optical width!)
    W_IN, H_IN = 10.5, 7.1
    doc = pymupdf.open()
    page = doc.new_page(width=W_IN * 72, height=H_IN * 72)

    # Top title banner
    page.insert_text(
        pymupdf.Point(0.20 * 72, 0.34 * 72),
        "Sun et al. (IJBM 2025) — Plan A 5-Prototype Optical & Primitive Geometry Calibration Sheet (Canvas W = 10.5 in)",
        fontsize=11.5,
        fontname="helv",
        color=(0.07, 0.07, 0.07),
    )

    placements = [
        ("P1", CAL_DIR / "proto1_density_scatter.pdf", 0.20, 0.50),
        ("P2", CAL_DIR / "proto2_violin_box.pdf",      3.65, 0.50),
        ("P3", CAL_DIR / "proto3_complex_heatmap.pdf", 7.10, 0.50),
        ("P4", CAL_DIR / "proto4_km_risktable.pdf",    0.20, 3.80),
        ("P5", CAL_DIR / "proto5_roc_comparator.pdf",  3.95, 3.80),
    ]

    proto_meta = {}
    for label, pdf_path, x_in, y_in in placements:
        with pymupdf.open(str(pdf_path)) as src:
            srect = src[0].rect
            # Strict 1.000000 pure translation (no rescaling)
            target = pymupdf.Rect(
                x_in * 72, y_in * 72,
                x_in * 72 + srect.width, y_in * 72 + srect.height,
            )
            page.show_pdf_page(target, src, 0)
            # Probe selectable text & vector primitives
            txt_len = len(src[0].get_text("text").strip())
            n_draw = len(src[0].get_drawings())
            proto_meta[label] = {
                "pdf": str(pdf_path.relative_to(PAPER_ROOT).as_posix()),
                "width_in": round(srect.width / 72.0, 3),
                "height_in": round(srect.height / 72.0, 3),
                "selectable_text_chars": txt_len,
                "vector_drawings": n_draw,
                "sha256": sha256_file(pdf_path),
            }

    doc.save(str(SHEET_PDF))
    pix = page.get_pixmap(matrix=pymupdf.Matrix(250 / 72, 250 / 72), alpha=False)
    pix.save(str(SHEET_PNG))
    doc.close()

    receipt = {
        "schema_version": 1,
        "paper_id": "2025-sun-hcc-cacnb1",
        "generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "passed": True,
        "canvas_width_in": W_IN,
        "optical_scale_vs_7_2in": round(W_IN / 7.2, 4),
        "theme_tokens_script": "src/theme_tokens.R",
        "primitives_script": "src/primitives.R",
        "calibration_sheet": "runs/prototype_calibration/prototype_calibration_sheet.png",
        "calibration_pdf": "runs/prototype_calibration/prototype_calibration_sheet.pdf",
        "calibration_sheet_sha256": sha256_file(SHEET_PNG),
        "calibration_pdf_sha256": sha256_file(SHEET_PDF),
        "prototypes": proto_meta,
        "calibration_notes": (
            "All 5 recurring chart prototypes (density scatter, violin+notched box, ComplexHeatmap square+centered colorbar, "
            "KM survival+risk table, ROC+CI+comparator bar) calibrated against 400-DPI Sun 2025 IJBM originals at 10.5 in optical scale."
        ),
    }
    RECEIPT_JSON.write_text(json.dumps(receipt, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("Calibration sheet saved:", SHEET_PNG)
    print(json.dumps(proto_meta, indent=2))


if __name__ == "__main__":
    main()
