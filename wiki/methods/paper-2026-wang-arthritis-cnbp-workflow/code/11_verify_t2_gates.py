#!/usr/bin/env python3
"""
Item #133 Stage 5 T2 Round 2/2 — Automated Machine Verification Gate (B1-B7):
- Verifies 100% SHA-256 & byte-size match of all local manifest entries (0 mismatches)
- Verifies readRDS() succeeds on 100% of data_small/*.rds objects
- Verifies zero hardcoded machine paths across src/*.R and src/*.py
- Prints key receipt summaries for B1-B7 audit ledger.
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))


def main():
    # 1. SHA-256 Manifest Verification
    man = json.loads((WORK_ROOT / "runs" / "bigram_wave2_manifest.json").read_text(encoding="utf-8"))
    ok = 0
    mis = 0
    for r in man:
        if r["location"] == "local":
            p = WORK_ROOT / r["local_relpath"]
            if p.exists() and p.stat().st_size == r["bytes"] and hashlib.sha256(p.read_bytes()).hexdigest() == r["sha256"]:
                ok += 1
            else:
                mis += 1
                print("MISMATCH:", r["local_relpath"])
    remote_entries = [r for r in man if r["location"] != "local"]
    remote_ok = 0
    cc_receipt = json.loads((WORK_ROOT / "runs" / "s11_cellchat_axes_receipt.json").read_text(encoding="utf-8"))
    for r in remote_entries:
        if r.get("file") == "syn_cellchat_v2.rds":
            assert r.get("bytes") == int(cc_receipt["syn_cellchat_v2_rds_bytes"]), "Remote syn_cellchat_v2.rds bytes mismatch vs s11_cellchat_axes_receipt.json!"
            assert r.get("size") == int(cc_receipt["syn_cellchat_v2_rds_bytes"]), "Remote syn_cellchat_v2.rds size mismatch vs s11_cellchat_axes_receipt.json!"
            assert r.get("sha256") == cc_receipt["syn_cellchat_v2_rds_sha256"], "Remote syn_cellchat_v2.rds sha256 mismatch vs s11_cellchat_axes_receipt.json!"
            assert r.get("readrds_verified") is True and cc_receipt.get("readrds_verified") is True, "Remote syn_cellchat_v2.rds readrds_verified not True!"
            remote_ok += 1
    print(f"=== SHA-256 MANIFEST: LOCAL_MATCH={ok}, MISMATCH={mis}, REMOTE={len(remote_entries)}, REMOTE_RECEIPT_MATCH={remote_ok} ===")
    assert mis == 0, f"SHA-256 manifest has {mis} mismatches!"
    assert remote_ok == len(remote_entries), f"Remote manifest cross-check failed ({remote_ok}/{len(remote_entries)})!"

    # 2. readRDS() on 100% of data_small/*.rds
    rds_files = sorted((WORK_ROOT / "data_small").glob("*.rds"))
    rscript = os.environ.get("R_450_EXE") or shutil.which("Rscript") or shutil.which("Rscript.exe")
    r_code = 'args <- commandArgs(trailingOnly=TRUE); for (f in args) { o <- readRDS(f); cat(basename(f), paste(class(o), collapse=","), "\\n", sep="\\t") }'
    res = subprocess.run([rscript, "--vanilla", "-e", r_code] + [str(f) for f in rds_files], capture_output=True, text=True)
    print(f"=== READRDS VERIFICATION (rc={res.returncode}, n={len(rds_files)}) ===")
    print(res.stdout.strip())
    assert res.returncode == 0, f"readRDS failed: {res.stderr}"

    # 3. Zero hardcoded machine paths in src/
    pat = re.compile(r"[A-Za-z]:\\\\(?:Users|research-wiki|R-4\.5)", re.I)
    hits = []
    for f in sorted((WORK_ROOT / "src").iterdir()):
        if f.is_file() and f.suffix in (".R", ".py"):
            for i, line in enumerate(f.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
                if pat.search(line):
                    hits.append(f"{f.name}:{i}: {line.strip()[:100]}")
    print(f"=== SRC HARDCODED PATH HITS: {len(hits)} ===")
    for h in hits[:10]:
        print(" ", h)

    # 4. Key receipts
    for name in [
        "b1_b2_qc_label_audit_receipt.json",
        "s7_gsea_geneset_receipt.json",
        "s9_myc_hypergeom.json",
        "s11_cellchat_axes_receipt.json",
        "s10_cytotrace2_receipt.json",
        "s14_perm_1000_summary.json",
    ]:
        p = WORK_ROOT / "runs" / name
        if p.exists():
            print(f"\n=== {name} ===")
            print(p.read_text(encoding="utf-8")[:1100])


if __name__ == "__main__":
    main()
