#!/usr/bin/env python3
"""
Fetch BioStudies 4 processed scRNA cohorts (E-MTAB-10948, E-MTAB-8207, E-MTAB-11791, E-MTAB-8322)
via EBI Fire HTTPS directory listing (skipping raw FASTQ/BAM), audit E-MTAB-11791 donor pairing,
and preserve Broad SCP469 HTTP 401 probe receipt.
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import json
import os
import re
import subprocess
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))
DATA_DIR = WORK_ROOT / "data"
OUT_DIR = WORK_ROOT / "transfer_wave1"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def curl_text(url: str, timeout: int = 45) -> tuple[int, str]:
    cmd = ["curl.exe", "-sSL", "--ssl-no-revoke", "--max-time", str(timeout), url]
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return p.returncode, p.stdout


def curl_download(url: str, dest: Path, timeout: int = 300) -> dict:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        return {"file": dest.name, "status": "cached", "bytes": dest.stat().st_size, "url": url}
    tmp = dest.with_suffix(dest.suffix + ".part")
    for attempt in range(3):
        cmd = [
            "curl.exe", "-fSL", "--ssl-no-revoke", "-C", "-",
            "--speed-limit", "4096", "--speed-time", "45",
            "--connect-timeout", "30", "--max-time", str(timeout),
            "-o", str(tmp), url,
        ]
        p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        if p.returncode == 0 and tmp.exists() and tmp.stat().st_size > 0:
            tmp.replace(dest)
            return {"file": dest.name, "status": "downloaded", "bytes": dest.stat().st_size, "url": url}
        time.sleep(2)
    return {"file": dest.name, "status": f"failed_rc_{p.returncode}", "stderr": p.stderr[:200], "url": url}


def list_fire_dir(base_url: str, depth: int = 0) -> list[tuple[str, str]]:
    """Return list of (rel_name, full_url) from EBI Fire Apache HTML directory listing."""
    if not base_url.endswith("/"):
        base_url += "/"
    rc, html = curl_text(base_url, timeout=45)
    if rc != 0:
        return []
    hrefs = re.findall(r'href="([^"]+)"', html)
    files = []
    for h in hrefs:
        if h.startswith(("?", "/", "http://", "https://", "..")):
            continue
        if h.endswith("/"):
            if depth < 1:
                sub = list_fire_dir(base_url + h, depth + 1)
                for rn, fu in sub:
                    files.append((h.rstrip("/") + "__" + rn, fu))
        else:
            files.append((h, base_url + h))
    return files


def main():
    accs = ["E-MTAB-10948", "E-MTAB-8207", "E-MTAB-11791", "E-MTAB-8322"]
    prev_path = OUT_DIR / "bigram_biostudies_scp_receipt.json"
    prev = json.loads(prev_path.read_text(encoding="utf-8")) if prev_path.exists() else {}
    receipt = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "biostudies": {},
        "scp469": prev.get("scp469", {}),
    }

    jobs = []
    for acc in accs:
        rc, txt = curl_text("/".join(["https://www.ebi.ac.uk/biostudies/api/v1/studies", acc, "info"]), timeout=45)
        info = json.loads(txt) if rc == 0 and txt.strip().startswith("{") else {}
        http_link = info.get("httpLink", "")
        listed = list_fire_dir("/".join([http_link.rstrip("/"), "Files", ""])) if http_link else []
        selected = []
        skipped_raw = 0
        for name, url in listed:
            low = name.lower()
            if low.endswith((".fastq.gz", ".fq.gz", ".bam", ".bai", ".cram", ".sra", ".fastq")):
                skipped_raw += 1
                continue
            selected.append((name, url))
        receipt["biostudies"][acc] = {
            "httpLink": http_link,
            "total_listed_files": len(listed),
            "skipped_raw_sequencing_files": skipped_raw,
            "selected_processed_count": len(selected),
            "selected_files": [x[0] for x in selected],
            "downloads": [],
        }
        print(f"  [{acc}] listed={len(listed)}, skipped_raw={skipped_raw}, selected={len(selected)}")
        for name, url in selected:
            dest = DATA_DIR / acc / name
            jobs.append((acc, url, dest))

    with ThreadPoolExecutor(max_workers=4) as ex:
        futs = {ex.submit(curl_download, url, dest, 600): (acc, url, dest) for acc, url, dest in jobs}
        for fut in as_completed(futs):
            acc, url, dest = futs[fut]
            res = fut.result()
            receipt["biostudies"][acc]["downloads"].append(res)
            print(f"  [{acc}] {res['file']}: {res['status']} ({res.get('bytes', 0)})")

    # Quick audit of E-MTAB-11791 SDRF for 098a/b, 077a/b donor pairing
    sdrf_candidates = list((DATA_DIR / "E-MTAB-11791").glob("*sdrf*"))
    if sdrf_candidates:
        lines = sdrf_candidates[0].read_text(encoding="utf-8", errors="replace").splitlines()
        matched = [l for l in lines if ("098" in l or "077" in l)]
        receipt["e_mtab_11791_repeat_audit"] = {
            "sdrf_file": sdrf_candidates[0].name,
            "total_rows": max(0, len(lines) - 1),
            "header": lines[0].split("\t")[:15] if lines else [],
            "matched_098_077_count": len(matched),
            "matched_098_077_preview": [m[:220] for m in matched[:8]],
        }

    out = OUT_DIR / "bigram_biostudies_scp_receipt.json"
    out.write_text(json.dumps(receipt, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[DONE] Wrote {out.name}")


if __name__ == "__main__":
    main()
