#!/usr/bin/env python3
"""Parallel HTTP Range downloader for official Figshare DepMap 21Q1 large CSVs with exact size check."""
from __future__ import annotations

import argparse
import concurrent.futures
import time
from pathlib import Path

import requests


def fetch_range(url: str, start: int, end: int, part_file: Path) -> int:
    expected = end - start + 1
    if part_file.exists() and part_file.stat().st_size == expected:
        return expected
    for attempt in range(1, 8):
        try:
            r = requests.get(url, headers={"Range": f"bytes={start}-{end}"}, stream=True, timeout=(20, 45))
            if r.status_code != 206:
                raise RuntimeError(f"HTTP {r.status_code}")
            buf = bytearray()
            for chunk in r.iter_content(chunk_size=262144):
                if chunk:
                    buf.extend(chunk)
            if len(buf) == expected:
                part_file.write_bytes(bytes(buf))
                return expected
            raise RuntimeError(f"Short read {len(buf)} != {expected}")
        except Exception as exc:
            time.sleep(min(2 * attempt, 10))
            if attempt == 7:
                raise RuntimeError(f"Failed range {start}-{end}: {exc}") from exc
    return 0


def download_parallel(url: str, dest: Path, chunk_mb: int = 8, workers: int = 12) -> None:
    if dest.exists() and dest.stat().st_size > 1000:
        print(f"Already exists: {dest.name} ({dest.stat().st_size:,} bytes)", flush=True)
        return
    probe = requests.get(url, headers={"Range": "bytes=0-0"}, timeout=30)
    if probe.status_code != 206:
        raise RuntimeError(f"Range not supported: {probe.status_code}")
    total = int(probe.headers["Content-Range"].split("/")[-1])
    chunk_size = chunk_mb * 1024 * 1024
    work_dir = dest.parent / f".{dest.name}.chunks"
    work_dir.mkdir(parents=True, exist_ok=True)

    ranges = []
    pos = 0
    idx = 0
    while pos < total:
        end = min(pos + chunk_size - 1, total - 1)
        ranges.append((idx, pos, end, work_dir / f"part_{idx:04d}.bin"))
        pos = end + 1
        idx += 1

    print(f"Downloading {dest.name}: {total:,} bytes in {len(ranges)} chunks ({workers} workers)...", flush=True)
    done_bytes = 0
    t0 = time.perf_counter()
    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as ex:
        futs = {ex.submit(fetch_range, url, s, e, pf): (i, s, e, pf) for i, s, e, pf in ranges}
        for fut in concurrent.futures.as_completed(futs):
            n = fut.result()
            done_bytes += n
            elapsed = max(time.perf_counter() - t0, 0.1)
            mb_s = (done_bytes / (1024 * 1024)) / elapsed
            if done_bytes == total or int(done_bytes / chunk_size) % 6 == 0:
                print(f"  {dest.name}: {done_bytes / (1024*1024):.1f}/{total / (1024*1024):.1f} MB ({mb_s:.2f} MB/s)", flush=True)

    tmp = dest.with_suffix(dest.suffix + ".assembled")
    with tmp.open("wb") as out_fh:
        for _, _, _, pf in ranges:
            out_fh.write(pf.read_bytes())
    if tmp.stat().st_size != total:
        raise RuntimeError(f"Assembled size mismatch: {tmp.stat().st_size} != {total}")
    tmp.replace(dest)
    for _, _, _, pf in ranges:
        pf.unlink(missing_ok=True)
    work_dir.rmdir()
    print(f"DONE {dest.name}: {total:,} bytes in {time.perf_counter() - t0:.1f}s", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--url", required=True)
    parser.add_argument("--dest", required=True, type=Path)
    parser.add_argument("--workers", type=int, default=12)
    args = parser.parse_args()
    download_parallel(args.url, args.dest, workers=args.workers)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
