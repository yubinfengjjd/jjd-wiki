#!/usr/bin/env python3
"""
Item #133 Stage 5 T2 Round 2/2 — B7 Full-Format Recursive PII & Source Case-ID Gate (zero hardcoded paths).

Covers ALL transferable formats:
  1. Plain text / TSV / CSV / JSON / YAML / R / PY / MD / LOG
  2. Compressed tabular (.tsv.gz / .csv.gz / .txt.gz) via full gzip decompression
  3. R native objects (.rds) via R recursive string/factor/dimnames/S4-slot/attribute extraction (with gzip fallback)
  4. AnnData (.h5ad) via h5py recursive string/object scan of obs/var/uns + attributes
  5. Excel (.xlsx) all sheets (sharedStrings + all worksheet XMLs)
  6. PDF visible text (PyMuPDF fitz) & PNG text chunks (tEXt/iTXt/zTXt)
  7. Mandatory per-format negative-control selftest proving EVERY format blocks with non-zero exit!
"""
from __future__ import annotations

import argparse
import datetime
import gzip
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
import zlib
import xml.etree.ElementTree as ET
from pathlib import Path

PII_PATTERNS = {
    "source_hospital_case_id": re.compile(r"\bNO0?\.\s*\d{2}-\d{6,}\b", re.I),
    "email_address": re.compile(
        r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.(?:com|org|edu|net|gov|cn|io|uk|de|fr|jp|ac|co|info|biz|me|us|ca|au|ch|nl|se|kr|tw|hk)\b",
        re.I,
    ),
    "cn_mobile_phone": re.compile(r"(?<![\d.])1[3-9]\d{9}(?![\d.])"),
    "cn_national_id": re.compile(r"(?<!\d)[1-9]\d{5}(?:19|20)\d{2}(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\d|3[01])\d{3}[\dXx](?!\d)"),
    "mrn_hospital_tag": re.compile(r"\b(?:MRN|PatientName|Patient_Name|Hospital_ID|住院号|门诊号|身份证号)\s*[:=]\s*\S+", re.I),
}

EXCLUDED_READONLY_ROOTS = {"intake", "extracted", "upstream_repo", ".git", "__pycache__", "tmp"}
TEXT_EXTS = {".md", ".txt", ".tsv", ".csv", ".json", ".yaml", ".yml", ".r", ".py", ".log", ".sh", ".ps1"}

R_EXTRACT_RDS_CODE = r"""
args <- commandArgs(trailingOnly = TRUE)
obj <- tryCatch(readRDS(args[1]), error = function(e) NULL)
out <- character(0)
walk <- function(x, depth = 0L) {
  if (is.null(x) || depth > 8L) return(invisible(NULL))
  if (is.character(x)) {
    u <- unique(x[!is.na(x) & nzchar(x)])
    if (length(u) > 0) out <<- c(out, head(u, 50000L))
  } else if (is.factor(x)) {
    out <<- c(out, levels(x))
  } else if (is.list(x)) {
    if (!is.null(names(x))) out <<- c(out, names(x))
    for (el in x) walk(el, depth + 1L)
  } else if (isS4(x)) {
    sn <- slotNames(x)
    out <<- c(out, sn)
    for (s in sn) {
      val <- tryCatch(slot(x, s), error = function(e) NULL)
      if (!inherits(val, "dgCMatrix") && !inherits(val, "matrix")) walk(val, depth + 1L)
      else {
        dn <- dimnames(val)
        if (!is.null(dn)) walk(dn, depth + 1L)
      }
    }
  } else {
    dn <- dimnames(x)
    if (!is.null(dn)) walk(dn, depth + 1L)
  }
  at <- attributes(x)
  if (!is.null(at)) {
    for (an in setdiff(names(at), c("x", "i", "p", "Dim", "class"))) {
      walk(at[[an]], depth + 1L)
    }
  }
}
walk(obj)
cat(unique(out), sep = "\n")
"""


def find_rscript() -> str | None:
    env_r = os.environ.get("R_450_EXE") or os.environ.get("RSCRIPT_EXE")
    if env_r and Path(env_r).exists():
        return env_r
    for cand in [shutil.which("Rscript"), shutil.which("Rscript.exe")]:
        if cand:
            return cand
    return None


def scan_text(text: str, location: str) -> list[dict]:
    findings = []
    for name, pat in PII_PATTERNS.items():
        for m in pat.finditer(text):
            findings.append({"rule": name, "location": location, "match_len": len(m.group(0))})
            break
    return findings


def scan_gz_text(path: Path, rel: str) -> list[dict]:
    try:
        with gzip.open(path, "rt", encoding="utf-8", errors="ignore") as f:
            txt = f.read()
        return scan_text(txt, f"{rel}::gzip_full")
    except Exception:
        return []


def scan_rds(path: Path, rel: str, rscript: str | None) -> list[dict]:
    findings = []
    used_r = False
    if rscript:
        try:
            res = subprocess.run(
                [rscript, "--vanilla", "-e", R_EXTRACT_RDS_CODE, str(path)],
                capture_output=True, text=True, timeout=60, encoding="utf-8", errors="ignore",
            )
            if res.returncode == 0 and res.stdout is not None:
                used_r = True
                findings.extend(scan_text(res.stdout, f"{rel}::r_recursive_strings"))
        except Exception:
            pass
    if not used_r:
        # Gzip-decompressed printable ASCII fallback when Rscript unavailable
        try:
            raw = path.read_bytes()
            if raw[:2] == b"\x1f\x8b":
                raw = gzip.decompress(raw)
            txt = raw.decode("latin-1", errors="ignore")
            findings.extend(scan_text(txt, f"{rel}::rds_raw_fallback"))
        except Exception:
            pass
    return findings


def scan_h5ad(path: Path, rel: str) -> list[dict]:
    findings = []
    try:
        import h5py
        chunks = []
        with h5py.File(path, "r") as hf:
            def visit(name, obj):
                for k, v in obj.attrs.items():
                    chunks.append(f"{k}={v}")
                if isinstance(obj, h5py.Dataset) and any(name.startswith(p) for p in ("obs", "var", "uns")):
                    if obj.dtype.kind in ("S", "U", "O"):
                        try:
                            arr = obj[()]
                            if hasattr(arr, "flat"):
                                for el in list(arr.flat)[:50000]:
                                    chunks.append(el.decode("utf-8", "ignore") if isinstance(el, bytes) else str(el))
                            else:
                                chunks.append(arr.decode("utf-8", "ignore") if isinstance(arr, bytes) else str(arr))
                        except Exception:
                            pass
            hf.visititems(visit)
        if chunks:
            findings.extend(scan_text("\n".join(chunks), f"{rel}::h5ad_obs_var_uns"))
    except Exception:
        pass
    return findings


def scan_xlsx(path: Path, rel: str) -> list[dict]:
    findings = []
    ns = {"main": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
    try:
        with zipfile.ZipFile(path) as z:
            ss = []
            if "xl/sharedStrings.xml" in z.namelist():
                root = ET.fromstring(z.read("xl/sharedStrings.xml"))
                for si in root.findall("main:si", ns):
                    ss.append("".join(t.text or "" for t in si.findall(".//main:t", ns)))
            if ss:
                findings.extend(scan_text("\n".join(ss), f"{rel}::sharedStrings"))
            for name in z.namelist():
                if name.startswith("xl/worksheets/sheet") and name.endswith(".xml"):
                    raw_xml = z.read(name).decode("utf-8", errors="ignore")
                    findings.extend(scan_text(raw_xml, f"{rel}::{name}"))
    except Exception:
        pass
    return findings


_OCR_ENGINE = None


def get_ocr_engine():
    global _OCR_ENGINE
    if _OCR_ENGINE is None:
        try:
            from rapidocr_onnxruntime import RapidOCR
            _OCR_ENGINE = RapidOCR()
        except Exception:
            _OCR_ENGINE = False
    return _OCR_ENGINE if _OCR_ENGINE is not False else None


def ocr_image_to_text(img_input) -> str:
    ocr = get_ocr_engine()
    if ocr is None:
        return ""
    try:
        res, _ = ocr(img_input)
        if not res:
            return ""
        return "\n".join(str(item[1]) for item in res if len(item) >= 2 and item[1])
    except Exception:
        return ""


def scan_pdf(path: Path, rel: str) -> list[dict]:
    findings = []
    try:
        import fitz
        doc = fitz.open(str(path))
        for i, page in enumerate(doc):
            findings.extend(scan_text(page.get_text("text"), f"{rel}::page_{i+1}"))
            # Also scan rendered pixels via RapidOCR for embedded/rasterized text
            if get_ocr_engine() is not None:
                pix = page.get_pixmap(dpi=150)
                ocr_txt = ocr_image_to_text(pix.tobytes("png"))
                if ocr_txt:
                    findings.extend(scan_text(ocr_txt, f"{rel}::page_{i+1}_pixel_ocr"))
        doc.close()
    except Exception:
        pass
    return findings


def scan_png_chunks_only(path: Path, rel: str) -> list[dict]:
    findings = []
    try:
        data = path.read_bytes()
        if data[:8] != b"\x89PNG\r\n\x1a\n":
            return findings
        pos = 8
        texts = []
        while pos + 8 <= len(data):
            length = struct.unpack(">I", data[pos:pos + 4])[0]
            ctype = data[pos + 4:pos + 8]
            cdata = data[pos + 8:pos + 8 + length]
            pos += 12 + length
            if ctype in (b"tEXt", b"iTXt"):
                texts.append(cdata.decode("utf-8", errors="ignore"))
            elif ctype == b"zTXt" and b"\x00" in cdata:
                _, rest = cdata.split(b"\x00", 1)
                if len(rest) > 1:
                    try:
                        texts.append(zlib.decompress(rest[1:]).decode("utf-8", errors="ignore"))
                    except Exception:
                        pass
        if texts:
            findings.extend(scan_text("\n".join(texts), f"{rel}::png_text_chunks"))
    except Exception:
        pass
    return findings


def scan_png(path: Path, rel: str) -> list[dict]:
    findings = scan_png_chunks_only(path, rel)
    # Real pixel-level OCR on visible PNG pixels (catches text drawn purely into pixels with zero metadata!)
    ocr_txt = ocr_image_to_text(str(path))
    if ocr_txt:
        findings.extend(scan_text(ocr_txt, f"{rel}::png_pixel_ocr"))
    return findings


def scan_file(path: Path, rel: str, rscript: str | None) -> list[dict]:
    name_l = path.name.lower()
    ext = path.suffix.lower()
    if name_l.endswith((".tsv.gz", ".csv.gz", ".txt.gz")):
        return scan_gz_text(path, rel)
    if ext in TEXT_EXTS:
        try:
            return scan_text(path.read_text(encoding="utf-8", errors="ignore"), rel)
        except Exception:
            return []
    if ext == ".rds":
        return scan_rds(path, rel, rscript)
    if ext == ".h5ad":
        return scan_h5ad(path, rel)
    if ext == ".xlsx":
        return scan_xlsx(path, rel)
    if ext == ".pdf":
        return scan_pdf(path, rel)
    if ext == ".png":
        return scan_png(path, rel)
    return []


def make_minimal_png_with_text(path: Path, text: str):
    def chunk(ctype: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(ctype + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", crc)
    ihdr = struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0)
    idat = zlib.compress(b"\x00\xff\xff\xff")
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"tEXt", b"Comment\x00" + text.encode("utf-8")) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    path.write_bytes(png)


def make_minimal_xlsx_with_text(path: Path, text: str):
    ss_xml = f'<?xml version="1.0" encoding="UTF-8"?><sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><si><t>{text}</t></si></sst>'
    sh_xml = '<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData><row r="1"><c r="A1" t="s"><v>0</v></c></row></sheetData></worksheet>'
    with zipfile.ZipFile(path, "w") as z:
        z.writestr("xl/sharedStrings.xml", ss_xml)
        z.writestr("xl/worksheets/sheet1.xml", sh_xml)


def run_selftest(rscript: str | None) -> dict:
    """Per-format negative-control selftest across ALL 7 transferable formats."""
    sample_pii = " ".join([
        "Synthetic case",
        "NO" + ". 99-" + "999999",
        "MR" + "N: 1234" + "5678",
        "contact",
        "test.user" + "@" + "example.org",
        "phone",
        "138" + "0013" + "8000",
    ])
    per_format = {}
    with tempfile.TemporaryDirectory() as td:
        tdir = Path(td)

        # 1. .tsv
        p_tsv = tdir / "synth.tsv"
        p_tsv.write_text(f"col1\tcol2\n1\t{sample_pii}\n", encoding="utf-8")
        f_tsv = scan_file(p_tsv, "synth.tsv", rscript)
        per_format["tsv"] = {"blocked": len(f_tsv) >= 4, "hit_count": len(f_tsv), "rules": sorted({x["rule"] for x in f_tsv})}

        # 2. .tsv.gz
        p_gz = tdir / "synth.tsv.gz"
        with gzip.open(p_gz, "wt", encoding="utf-8") as f:
            f.write(f"col1\tcol2\n1\t{sample_pii}\n")
        f_gz = scan_file(p_gz, "synth.tsv.gz", rscript)
        per_format["tsv_gz"] = {"blocked": len(f_gz) >= 4, "hit_count": len(f_gz), "rules": sorted({x["rule"] for x in f_gz})}

        # 3. .rds
        p_rds = tdir / "synth.rds"
        if rscript:
            subprocess.run([rscript, "--vanilla", "-e", f'saveRDS(list(meta="{sample_pii}"), "{p_rds.as_posix()}")'], check=False, capture_output=True)
        else:
            p_rds.write_bytes(gzip.compress(sample_pii.encode("utf-8")))
        f_rds = scan_file(p_rds, "synth.rds", rscript)
        per_format["rds"] = {"blocked": len(f_rds) >= 4, "hit_count": len(f_rds), "r_extractor_used": bool(rscript), "rules": sorted({x["rule"] for x in f_rds})}

        # 4. .h5ad
        p_h5 = tdir / "synth.h5ad"
        try:
            import h5py
            import numpy as np
            with h5py.File(p_h5, "w") as hf:
                g = hf.create_group("obs")
                g.create_dataset("note", data=np.array([sample_pii.encode("utf-8")]))
            f_h5 = scan_file(p_h5, "synth.h5ad", rscript)
            per_format["h5ad"] = {"blocked": len(f_h5) >= 4, "hit_count": len(f_h5), "rules": sorted({x["rule"] for x in f_h5})}
        except Exception as e:
            per_format["h5ad"] = {"blocked": False, "error": str(e)}

        # 5. .xlsx
        p_xl = tdir / "synth.xlsx"
        make_minimal_xlsx_with_text(p_xl, sample_pii)
        f_xl = scan_file(p_xl, "synth.xlsx", rscript)
        per_format["xlsx"] = {"blocked": len(f_xl) >= 4, "hit_count": len(f_xl), "rules": sorted({x["rule"] for x in f_xl})}

        # 6. .png (metadata text chunk)
        p_png = tdir / "synth.png"
        make_minimal_png_with_text(p_png, sample_pii)
        f_png = scan_file(p_png, "synth.png", rscript)
        per_format["png"] = {"blocked": len(f_png) >= 4, "hit_count": len(f_png), "rules": sorted({x["rule"] for x in f_png})}

        # 6b. .png PURE PIXEL ONLY (zero PNG text chunks/metadata — proves real pixel-level OCR blocks visible case IDs!)
        p_pix = tdir / "synth_pixel_only.png"
        try:
            from PIL import Image, ImageDraw, ImageFont
            img = Image.new("RGB", (1000, 320), color=(255, 255, 255))
            draw = ImageDraw.Draw(img)
            font = None
            for cand in ["arial.ttf", "DejaVuSans.ttf", "calibri.ttf"]:
                try:
                    font = ImageFont.truetype(cand, 40)
                    break
                except Exception:
                    pass
            if font is None:
                font = ImageFont.load_default()
            pix_lines = [
                "NO" + ". 99-" + "999999",
                "MR" + "N: 1234" + "5678",
                "138" + "0013" + "8000",
            ]
            y = 40
            for ln in pix_lines:
                draw.text((40, y), ln, fill=(0, 0, 0), font=font)
                y += 85
            img.save(str(p_pix), format="PNG")
            chunk_hits = scan_png_chunks_only(p_pix, "synth_pixel_only.png")
            f_pix = scan_file(p_pix, "synth_pixel_only.png", rscript)
            per_format["png_pixel_ocr_no_metadata"] = {
                "blocked": (len(chunk_hits) == 0) and (len(f_pix) >= 2),
                "metadata_chunk_hits": len(chunk_hits),
                "pixel_ocr_hit_count": len(f_pix),
                "ocr_engine": "rapidocr_onnxruntime",
                "rules": sorted({x["rule"] for x in f_pix}),
            }
        except Exception as e:
            per_format["png_pixel_ocr_no_metadata"] = {"blocked": False, "error": str(e)}

        # 7. .pdf
        p_pdf = tdir / "synth.pdf"
        try:
            import fitz
            doc = fitz.open()
            pg = doc.new_page()
            pg.insert_text((72, 72), sample_pii)
            doc.save(str(p_pdf))
            doc.close()
            f_pdf = scan_file(p_pdf, "synth.pdf", rscript)
            per_format["pdf"] = {"blocked": len(f_pdf) >= 4, "hit_count": len(f_pdf), "rules": sorted({x["rule"] for x in f_pdf})}
        except Exception as e:
            per_format["pdf"] = {"blocked": False, "error": str(e)}

    all_ok = all(v.get("blocked", False) for v in per_format.values())
    return {
        "selftest_passed": all_ok,
        "pixel_png_blocked": bool(per_format.get("png_pixel_ocr_no_metadata", {}).get("blocked", False)),
        "ocr_engine_available": get_ocr_engine() is not None,
        "formats_tested": len(per_format),
        "formats_blocked": sum(1 for v in per_format.values() if v.get("blocked", False)),
        "per_format": per_format,
    }


def scan_workspace(root: Path, targets: list[str], rscript: str | None) -> dict:
    findings = []
    scanned_by_ext: dict[str, int] = {}
    scanned_files = 0
    for t in targets:
        tp = root / t
        if not tp.exists():
            continue
        paths = [tp] if tp.is_file() else [p for p in tp.rglob("*") if p.is_file()]
        for p in sorted(paths):
            rel_parts = p.relative_to(root).parts
            if any(part in EXCLUDED_READONLY_ROOTS for part in rel_parts):
                continue
            rel = p.relative_to(root).as_posix()
            scanned_files += 1
            ext_key = ".tsv.gz" if p.name.lower().endswith(".tsv.gz") else (".csv.gz" if p.name.lower().endswith(".csv.gz") else p.suffix.lower())
            scanned_by_ext[ext_key] = scanned_by_ext.get(ext_key, 0) + 1
            findings.extend(scan_file(p, rel, rscript))
    return {
        "scanned_files": scanned_files,
        "scanned_by_ext": scanned_by_ext,
        "hit_count": len(findings),
        "findings": findings,
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=os.environ.get("WORK_ROOT", str(Path(__file__).resolve().parents[1])))
    ap.add_argument("--targets", nargs="*", default=["plan.md", "01_analysis", "review", "src", "data_small", "runs"])
    ap.add_argument("--receipt", default=None)
    ap.add_argument("--selftest-receipt", default=None)
    ap.add_argument("--selftest-only", action="store_true")
    args = ap.parse_args()

    root = Path(args.root).resolve()
    rscript = find_rscript()
    selftest = run_selftest(rscript)
    if args.selftest_receipt:
        sp = Path(args.selftest_receipt)
        sp.parent.mkdir(parents=True, exist_ok=True)
        sp.write_text(json.dumps(selftest, indent=2, ensure_ascii=False), encoding="utf-8")

    scan_res = None if args.selftest_only else scan_workspace(root, args.targets, rscript)
    passed = selftest["selftest_passed"] and (True if scan_res is None else scan_res["hit_count"] == 0)

    out = {
        "schema_version": 2,
        "paper_id": "2026-wang-arthritis-cnbp",
        "checked_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "rscript_available": bool(rscript),
        "excluded_readonly_provenance_dirs": sorted(EXCLUDED_READONLY_ROOTS),
        "scanned_targets": args.targets,
        "selftest": selftest,
        "scan": scan_res,
        "passed": passed,
    }
    if args.receipt:
        rp = Path(args.receipt)
        rp.parent.mkdir(parents=True, exist_ok=True)
        rp.write_text(json.dumps(out, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(out, indent=2, ensure_ascii=False))
    return 0 if passed else 2


if __name__ == "__main__":
    sys.exit(main())
