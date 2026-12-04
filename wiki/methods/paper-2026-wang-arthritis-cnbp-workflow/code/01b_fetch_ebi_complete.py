#!/usr/bin/env python3
"""
Resumable EBI BioStudies HTTPS downloader for E-MTAB-10948, E-MTAB-8207, E-MTAB-8322, E-MTAB-11791.
Verifies exact byte size against BioStudies API metadata and writes runs/ebi_complete_fetch_receipt.json.
Zero hardcoded paths: uses WORK_ROOT env var or script parent directory.
"""
import json
import os
import subprocess
import time
import urllib.request
from pathlib import Path

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))
DATA_DIR = WORK_ROOT / "data"
OUT_DIR = WORK_ROOT / "transfer_wave2"
OUT_DIR.mkdir(parents=True, exist_ok=True)

COHORTS = {
    "E-MTAB-10948": {
        "subdir": "948",
        "keep": lambda p: True,  # all 14 files (~297 MB)
    },
    "E-MTAB-8207": {
        "subdir": "207",
        "keep": lambda p: not p.endswith(".fastq.gz"),  # 18 processed matrix/tsv/sdrf files (~305 MB)
    },
    "E-MTAB-8322": {
        "subdir": "322",
        "keep": lambda p: (not p.endswith(".fastq.gz")) and (p != "Merged.matrix.csv"),  # 83 sparse mtx+tsv+sdrf
    },
    "E-MTAB-11791": {
        "subdir": "791",
        "keep": lambda p: p in {
            "count_matrix_filtered.mtx",
            "barcodes_filtered.txt",
            "genes_filtered.txt",
            "E-MTAB-11791.idf.txt",
            "E-MTAB-11791.sdrf.txt",
        },
    },
}


def list_study_files(acc: str):
    url = f"https://www.ebi.ac.uk/biostudies/api/v1/studies/{acc}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=30) as r:
        d = json.loads(r.read().decode("utf-8"))
    files = []

    def walk(obj):
        if isinstance(obj, dict):
            if "path" in obj and "size" in obj:
                files.append((obj["path"], int(obj.get("size", 0))))
            for v in obj.values():
                walk(v)
        elif isinstance(obj, list):
            for v in obj:
                walk(v)

    walk(d)
    # deduplicate preserving order
    seen = {}
    for p, sz in files:
        seen[p] = sz
    return list(seen.items())


def download_file(url: str, dest: Path, expected_size: int, max_attempts: int = 5):
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and expected_size > 0 and dest.stat().st_size == expected_size:
        return {"status": "already_complete", "bytes": dest.stat().st_size, "attempts": 0}
    last_err = ""
    for attempt in range(1, max_attempts + 1):
        cmd = [
            "curl.exe", "-fL", "-C", "-", "--connect-timeout", "20",
            "--max-time", "900", "--retry", "3", "--retry-delay", "5",
            "-sS", "-o", str(dest), url,
        ]
        res = subprocess.run(cmd, capture_output=True, text=True)
        cur = dest.stat().st_size if dest.exists() else 0
        if res.returncode == 0 and (expected_size == 0 or cur == expected_size):
            return {"status": "downloaded_ok", "bytes": cur, "attempts": attempt}
        last_err = f"rc={res.returncode} cur={cur}/{expected_size} err={res.stderr.strip()[:200]}"
        time.sleep(3)
    return {"status": "failed", "bytes": dest.stat().st_size if dest.exists() else 0, "expected": expected_size, "error": last_err}


def main():
    receipt = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "cohorts": {},
    }
    for acc, cfg in COHORTS.items():
        print(f"=== Fetching {acc} ===", flush=True)
        all_files = list_study_files(acc)
        targets = [(p, sz) for p, sz in all_files if cfg["keep"](p)]
        # Sort smallest first so metadata & smaller matrices finish rapidly
        targets.sort(key=lambda x: x[1])
        cdir = DATA_DIR / acc
        ok_n = 0
        fail_list = []
        total_bytes = 0
        for p, sz in targets:
            url = "/".join(["https://ftp.ebi.ac.uk/biostudies/fire/E-MTAB-", cfg["subdir"], acc, "Files", p])
            dest = cdir / p
            r = download_file(url, dest, sz)
            total_bytes += r.get("bytes", 0)
            if r["status"] in ("already_complete", "downloaded_ok"):
                ok_n += 1
            else:
                fail_list.append({"file": p, **r})
                print(f"  [FAIL] {acc}/{p}: {r.get('error')}", flush=True)
        print(f"  [{acc}] {ok_n}/{len(targets)} complete ({total_bytes/1e6:.1f} MB), failed={len(fail_list)}", flush=True)
        receipt["cohorts"][acc] = {
            "total_api_files": len(all_files),
            "target_matrix_files": len(targets),
            "complete_files": ok_n,
            "failed_files": fail_list,
            "total_bytes": total_bytes,
            "all_complete": (ok_n == len(targets) and len(fail_list) == 0),
        }
    out_p = OUT_DIR / "ebi_complete_fetch_receipt.json"
    out_p.write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print("[EBI_COMPLETE_FETCH_DONE]", flush=True)


if __name__ == "__main__":
    main()
