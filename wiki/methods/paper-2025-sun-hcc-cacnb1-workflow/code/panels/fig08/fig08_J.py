"""Lossless [1, 0, 0, 1] pure-translation wrapper for DrugDesign-Lead's frozen Fig 8J composite.

Embeds 01_analysis/cadd/figures/fig08j/fig08j_composite.pdf (10.70 x 8.10 in) at exact
1.000000 scale shifted down by 14.4 pt (0.20 in) into a 10.70 x 8.30 in panel PDF so the
composed panel letter 'J' sits cleanly in pure white header clearance above the dashed border.
"""
from pathlib import Path
import pymupdf

PAPER_ROOT = Path(__file__).resolve().parents[3]
SRC_PDF = PAPER_ROOT / "01_analysis" / "cadd" / "figures" / "fig08j" / "fig08j_composite.pdf"
OUT_PDF = PAPER_ROOT / "runs" / "panels" / "fig08" / "fig08_J.pdf"
OUT_PNG = PAPER_ROOT / "runs" / "panels" / "fig08" / "fig08_J.png"


def main() -> None:
    OUT_PDF.parent.mkdir(parents=True, exist_ok=True)
    with pymupdf.open(str(SRC_PDF)) as src:
        srect = src[0].rect
        top_pad_pt = 14.4  # 0.20 in pure white header above outer dashed frame
        doc = pymupdf.open()
        page = doc.new_page(width=srect.width, height=srect.height + top_pad_pt)
        # STRICT 1.000000 pure translation — linear transform matrix = [1, 0, 0, 1]
        target = pymupdf.Rect(0.0, top_pad_pt, srect.width, top_pad_pt + srect.height)
        page.show_pdf_page(target, src, 0)
        doc.save(str(OUT_PDF))
        pix = page.get_pixmap(matrix=pymupdf.Matrix(300 / 72.0, 300 / 72.0), alpha=False)
        pix.save(str(OUT_PNG))
        doc.close()
    print(f"Wrapped Fig 8J at exact [1,0,0,1]: {OUT_PDF} ({srect.width/72:.2f}x{(srect.height+top_pad_pt)/72:.2f} in)")


if __name__ == "__main__":
    main()
