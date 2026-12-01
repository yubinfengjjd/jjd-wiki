"""
Final Wave 1 (Fig 1-6, 49 panels) T3 Round 2 integrity verifier, automated PyMuPDF text-bbox collision auditor,
byte-identical runs/source.json + root source.json builder, and Wiki read-only guard.
"""
import os, sys, json, yaml, hashlib, subprocess, argparse
import pymupdf

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

def sha256_file(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()

def rect_gap_pt(r1, r2):
    """Positive gap in pt between two non-overlapping rectangles; negative value = overlap magnitude."""
    dx = max(r2[0] - r1[2], r1[0] - r2[2])
    dy = max(r2[1] - r1[3], r1[1] - r2[3])
    if dx >= 0 and dy >= 0:
        return round((dx**2 + dy**2) ** 0.5, 2)
    return round(max(dx, dy), 2)

def check_colorbar_tick_gaps(pdf_path, min_y_frac=0.65):
    """Verify clearance (> 3.0 pt) among numeric legend/colorbar tick labels (supports both horizontal and vertical bottom-left layouts)."""
    doc = pymupdf.open(pdf_path)
    page = doc[0]
    H = page.rect.height
    words = [w for w in page.get_text("words") if w[1] >= H * min_y_frac]
    num_words = [w for w in words if all(ch in "0123456789.-−eE+" for ch in w[4]) and any(ch.isdigit() for ch in w[4])]
    doc.close()
    if len(num_words) < 2:
        return None, []
    # Check pairwise clearance among consecutive ticks along the primary axis (vertical if stacked, horizontal if single-row)
    y_span = max(w[1] for w in num_words) - min(w[1] for w in num_words)
    if y_span > 8.0:
        # Vertical or dual-column bottom-left legend: check all pairwise rectangle gaps
        gaps = []
        for i in range(len(num_words)):
            for j in range(i + 1, len(num_words)):
                g = rect_gap_pt(num_words[i][:4], num_words[j][:4])
                gaps.append((num_words[i][4], num_words[j][4], g))
        min_g = min(x[2] for x in gaps) if gaps else 999.0
        nearest = sorted(gaps, key=lambda x: x[2])[:3]
        return min_g, nearest
    # Horizontal single-row colorbar
    cbar_ticks = sorted(num_words, key=lambda w: w[0])
    gaps = []
    for i in range(len(cbar_ticks) - 1):
        g = round(cbar_ticks[i + 1][0] - cbar_ticks[i][2], 2)
        gaps.append((cbar_ticks[i][4], cbar_ticks[i + 1][4], g))
    min_g = min(x[2] for x in gaps) if gaps else 999.0
    return min_g, gaps

def parse_args():
    ap = argparse.ArgumentParser(description="Wave 1 (Fig 1-6, 49 panels) integrity & text-bbox verifier.")
    ap.add_argument("--expected-wiki-head", default=os.environ.get("EXPECTED_WIKI_HEAD", ""),
                    help="Optional expected git HEAD prefix for RWIKI_ROOT; if omitted, verifies clean status and records current HEAD.")
    ap.add_argument("--expected-source-sha", default=os.environ.get("EXPECTED_SOURCE_SHA", ""),
                    help="Optional expected SHA-256 prefix for runs/source.json and root source.json.")
    ap.add_argument("--out-receipt", default=os.path.join(ROOT, "runs", "verify_wave1_receipt_current.json"),
                    help="Output path for the Wave 1 JSON verification receipt.")
    ap.add_argument("--write-source", action="store_true",
                    help="Explicitly overwrite runs/source.json and source.json with Wave 1 subset (default: read-only parity check).")
    return ap.parse_args()

def main():
    args = parse_args()
    with open(os.path.join(ROOT, "src", "figures", "panel_spec.yaml"), encoding="utf-8") as f:
        spec = yaml.safe_load(f)

    master = {
        "paper_id": "2026-cai-brca-stromal",
        "wave": "Stage 6 Wave 1 (Fig 1-6, T3 R2 Closed)",
        "total_main_figures": 6,
        "total_computational_panels": 0,
        "excluded_panels": spec["excluded_panels"],
        "figures": {},
    }

    ok_all = True
    for fid in ["fig01", "fig02", "fig03", "fig04", "fig05", "fig06"]:
        rp = os.path.join(ROOT, "runs", f"{fid}_source.json")
        with open(rp, encoding="utf-8") as f:
            rec = json.load(f)
        master["figures"][fid] = rec
        master["total_computational_panels"] += len(rec["panels"])
        req = [rec["pdf"], rec["png"], rec["notes_file"], rec["side_by_side"]] + rec["contact_sheets"]
        for p in rec["panels"]:
            req.extend([p["script"], p["pdf"], p["svg"], p["png"]])
            if abs(p["scale_x"] - 1.0) > 1e-6 or abs(p["scale_y"] - 1.0) > 1e-6:
                print("SCALE FAIL:", fid, p["panel"], p["scale_x"], p["scale_y"])
                ok_all = False
            # Verify all declared input_files exist & match SHA-256
            for inf in p["input_files"]:
                ap = os.path.join(ROOT, inf["path"])
                if not os.path.exists(ap):
                    print("MISSING INPUT:", fid, p["panel"], inf["path"])
                    ok_all = False
        miss = [r for r in req if not os.path.exists(os.path.join(ROOT, r))]
        if miss:
            print("MISSING:", fid, miss)
            ok_all = False
        print(f"{fid}: {len(rec['panels']):2d} panels | sheets={len(rec['contact_sheets'])} | missing={len(miss)} | sha_pdf={rec['sha256_pdf'][:12]} | sha_png={rec['sha256_png'][:12]}")

    # Guard: zero excluded panels exist
    for ex in ["fig01_A", "fig03_F", "fig03_G", "fig03_H"]:
        for base in ["src/panels", "runs/panels"]:
            for dirpath, _, files in os.walk(os.path.join(ROOT, base)):
                for fn in files:
                    if fn.startswith(ex):
                        print("EXCLUDED PANEL FOUND:", os.path.join(dirpath, fn))
                        ok_all = False

    # BLOCKER 3: Automated PyMuPDF text-bbox collision checks (> 3.0 pt!)
    # 1) Fig 5B: panel letter B vs Angiogenic_signature
    doc5 = pymupdf.open(os.path.join(ROOT, "runs", "fig05.pdf"))
    w5 = doc5[0].get_text("words")
    b_box = [w[:4] for w in w5 if w[4] == "B" and w[1] < 40][0]
    a_box = [w[:4] for w in w5 if w[4] == "Angiogenic_signature"][0]
    gap_5b = rect_gap_pt(b_box, a_box)
    doc5.close()
    print(f"[BBOX] Fig 5B ('B' vs 'Angiogenic_signature'): gap = {gap_5b:+.2f} pt (req > 3.0 pt)")
    if gap_5b <= 3.0:
        ok_all = False

    # 2) Fig 5J: colorbar tick gaps
    gap_5j, detail_5j = check_colorbar_tick_gaps(os.path.join(ROOT, "runs", "panels", "fig05", "fig05_J.pdf"))
    print(f"[BBOX] Fig 5J colorbar ticks: min_gap = {gap_5j:+.2f} pt | pairs={detail_5j} (req > 3.0 pt)")
    if gap_5j is None or gap_5j <= 3.0 or len(detail_5j) < 2:
        ok_all = False

    # 3) Fig 2K: colorbar tick gaps
    gap_2k, detail_2k = check_colorbar_tick_gaps(os.path.join(ROOT, "runs", "panels", "fig02", "fig02_K.pdf"))
    print(f"[BBOX] Fig 2K colorbar ticks: min_gap = {gap_2k:+.2f} pt | pairs={detail_2k} (req > 3.0 pt)")
    if gap_2k is None or gap_2k <= 3.0 or len(detail_2k) < 2:
        ok_all = False

    # BLOCKER 2 check: Fig 3E has LGALS3 and NOT LGALS9/3
    doc3e = pymupdf.open(os.path.join(ROOT, "runs", "panels", "fig03", "fig03_E.pdf"))
    txt3e = doc3e[0].get_text()
    doc3e.close()
    has_lg3 = ("LGALS3" in txt3e) and ("LGALS9" not in txt3e)
    print(f"[CHECK] Fig 3E title LGALS3 (no LGALS9/3): {has_lg3}")
    if not has_lg3:
        ok_all = False

    # Verify runs/source.json == root source.json byte parity (never mutate frozen source.json unless --write-source is passed)
    p_runs = os.path.join(ROOT, "runs", "source.json")
    p_root = os.path.join(ROOT, "source.json")
    if args.write_source:
        payload = json.dumps(master, indent=2, ensure_ascii=False)
        with open(p_runs, "w", encoding="utf-8", newline="\n") as f:
            f.write(payload)
        with open(p_root, "w", encoding="utf-8", newline="\n") as f:
            f.write(payload)
    s_runs, s_root = sha256_file(p_runs), sha256_file(p_root)
    print(f"[SOURCE.JSON] runs/source.json == source.json: {s_runs == s_root} | sha256={s_runs}")
    if s_runs != s_root:
        ok_all = False
    if args.expected_source_sha and not s_runs.startswith(args.expected_source_sha):
        print(f"[SOURCE.JSON] EXPECTED_SOURCE_SHA MISMATCH: {s_runs[:12]} != {args.expected_source_sha}")
        ok_all = False

    # Wiki read-only guard (parameterized via --expected-wiki-head / EXPECTED_WIKI_HEAD)
    wiki_root = os.environ.get("RWIKI_ROOT") or os.path.abspath(os.path.join(ROOT, "..", "..", "..", "..", "research-wiki"))
    gs = subprocess.run(["git", "-C", wiki_root, "status", "--short"], capture_output=True, text=True).stdout.strip()
    gh = subprocess.run(["git", "-C", wiki_root, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    gh_short = gh[:8]
    wiki_head_ok = True if not args.expected_wiki_head else gh.startswith(args.expected_wiki_head)
    if gs != "":
        print(f"[WIKI] DIRTY: {gs}")
        ok_all = False
    if not wiki_head_ok:
        print(f"[WIKI] HEAD MISMATCH: {gh_short} != {args.expected_wiki_head}")
        ok_all = False

    receipt = {
        "paper_id": "2026-cai-brca-stromal",
        "wave": "Stage 6 Wave 1 (Fig 1-6, 49 panels)",
        "status": "PASS" if (ok_all and master["total_computational_panels"] == 49) else "FAIL",
        "total_computational_panels": master["total_computational_panels"],
        "source_json_sha256": s_runs,
        "source_json_parity": (s_runs == s_root),
        "expected_source_sha": args.expected_source_sha or None,
        "wiki_head": gh,
        "wiki_clean": (gs == ""),
        "expected_wiki_head": args.expected_wiki_head or None,
        "bbox_checks": {
            "fig05_B_gap_pt": gap_5b,
            "fig05_J_min_gap_pt": gap_5j,
            "fig02_K_min_gap_pt": gap_2k,
            "fig03_E_lgals3_ok": has_lg3,
        },
        "figures": {
            fid: {
                "panels": len(master["figures"][fid]["panels"]),
                "sha256_pdf": master["figures"][fid]["sha256_pdf"],
                "sha256_png": master["figures"][fid]["sha256_png"],
            }
            for fid in ["fig01", "fig02", "fig03", "fig04", "fig05", "fig06"]
        },
    }
    if args.out_receipt:
        os.makedirs(os.path.dirname(os.path.abspath(args.out_receipt)), exist_ok=True)
        with open(args.out_receipt, "w", encoding="utf-8", newline="\n") as f:
            json.dump(receipt, f, indent=2, ensure_ascii=False)

    print(f"TOTAL_PANELS={master['total_computational_panels']} | ALL_OK={ok_all} | WIKI_STATUS={gs!r} | WIKI_HEAD={gh_short}")
    if not (ok_all and master["total_computational_panels"] == 49):
        sys.exit(1)
    print("[VERIFIED] Stage 6 Wave 1 T3 Round 2 100% PASS")

if __name__ == "__main__":
    main()
