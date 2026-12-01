"""Step 0 16 GB RAM Peak RSS Probe (hard circuit breaker at > 12.0 GB).

Measures true Windows OS PeakWorkingSetSize (and PeakPagefileUsage) directly on
isolated single-threaded Rterm.exe (x64) processes loading the 3 Zenodo 19562098
scRNA .qs objects and a representative Zenodo 19562239 Visium .qs object,
writing runs/step0_ram_probe.json.
"""
from __future__ import annotations

import ctypes
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

PAPER_ROOT = Path(os.environ.get("PAPER_ROOT") or Path(__file__).resolve().parent.parent)
RUNS_DIR = PAPER_ROOT / "runs"
DATA_RAW = PAPER_ROOT / "data_raw"
RTERM = os.environ.get("RTERM_EXE") or shutil.which("Rterm") or shutil.which("Rterm.exe")
if not RTERM:
    sys.exit("Cannot resolve Rterm executable; set RTERM_EXE env var.")
LIMIT_GB = 12.0


class PROCESS_MEMORY_COUNTERS(ctypes.Structure):
    _fields_ = [
        ("cb", ctypes.c_ulong),
        ("PageFaultCount", ctypes.c_ulong),
        ("PeakWorkingSetSize", ctypes.c_size_t),
        ("WorkingSetSize", ctypes.c_size_t),
        ("QuotaPeakPagedPoolUsage", ctypes.c_size_t),
        ("QuotaPagedPoolUsage", ctypes.c_size_t),
        ("QuotaPeakNonPagedPoolUsage", ctypes.c_size_t),
        ("QuotaNonPagedPoolUsage", ctypes.c_size_t),
        ("PagefileUsage", ctypes.c_size_t),
        ("PeakPagefileUsage", ctypes.c_size_t),
    ]


_psapi = ctypes.WinDLL("psapi")
_GetProcessMemoryInfo = _psapi.GetProcessMemoryInfo
_GetProcessMemoryInfo.argtypes = [ctypes.c_void_p, ctypes.POINTER(PROCESS_MEMORY_COUNTERS), ctypes.c_ulong]
_GetProcessMemoryInfo.restype = ctypes.c_int


def get_peak_mem_bytes(handle: int) -> tuple[int, int]:
    pmc = PROCESS_MEMORY_COUNTERS()
    pmc.cb = ctypes.sizeof(PROCESS_MEMORY_COUNTERS)
    ok = _GetProcessMemoryInfo(ctypes.c_void_p(handle), ctypes.byref(pmc), pmc.cb)
    if not ok:
        return (0, 0)
    return (int(pmc.PeakWorkingSetSize), int(pmc.PeakPagefileUsage))


def probe_r_script(label: str, r_code: str) -> dict:
    env = os.environ.copy()
    env.update({
        "PAPER_ROOT": str(PAPER_ROOT),
        "OPENBLAS_NUM_THREADS": "1",
        "OMP_NUM_THREADS": "1",
        "MKL_NUM_THREADS": "1",
        "VECLIB_MAXIMUM_THREADS": "1",
        "NUMEXPR_NUM_THREADS": "1",
    })
    with tempfile.NamedTemporaryFile("w", suffix=".R", delete=False, encoding="utf-8") as tf:
        tf.write(r_code)
        script_path = tf.name
    try:
        t0 = time.time()
        proc = subprocess.Popen(
            [RTERM, "--vanilla", "--slave", "-f", script_path],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            env=env,
        )
        peak_ws = 0
        peak_pf = 0
        while proc.poll() is None:
            ws, pf = get_peak_mem_bytes(int(proc._handle))
            peak_ws = max(peak_ws, ws)
            peak_pf = max(peak_pf, pf)
            time.sleep(0.2)
        ws, pf = get_peak_mem_bytes(int(proc._handle))
        peak_ws = max(peak_ws, ws)
        peak_pf = max(peak_pf, pf)
        out, err = proc.communicate()
        dt = round(time.time() - t0, 2)
        peak_rss_gb = round(peak_ws / (1024 ** 3), 3)
        peak_commit_gb = round(peak_pf / (1024 ** 3), 3)
        rec = {
            "label": label,
            "exit_code": proc.returncode,
            "elapsed_sec": dt,
            "peak_rss_gb": peak_rss_gb,
            "peak_commit_gb": peak_commit_gb,
            "exceeds_12gb_breaker": peak_rss_gb > LIMIT_GB,
            "stdout": out.strip(),
            "stderr": err.strip()[:600],
        }
        print(f"[PROBE] {label}: rc={proc.returncode} peak_rss={peak_rss_gb:.3f} GB peak_commit={peak_commit_gb:.3f} GB ({dt}s)", flush=True)
        return rec
    finally:
        Path(script_path).unlink(missing_ok=True)


def main() -> int:
    common_r = str((PAPER_ROOT / "src" / "00_common.R").as_posix())
    probes = [
        ("zenodo_CAF_qs", DATA_RAW / "zenodo_19562098" / "sub_CAF_re_analysis.qs"),
        ("zenodo_Endo_qs", DATA_RAW / "zenodo_19562098" / "sub_Endo_re_analysis.qs"),
        ("zenodo_PVL_qs", DATA_RAW / "zenodo_19562098" / "sub_PVL_re_analysis.qs"),
        ("zenodo_ST_CAA_qs", DATA_RAW / "zenodo_19562239" / "CAA_ST-umap.qs"),
    ]
    results = []
    for label, path in probes:
        if not path.exists():
            results.append({"label": label, "error": f"missing file: {path.name}", "exceeds_12gb_breaker": False})
            continue
        p_posix = path.as_posix()
        r_code = f"""source('{common_r}')
suppressPackageStartupMessages({{library(qs); library(Seurat)}})
obj <- qread('{p_posix}', nthreads = 1L)
if (!(obj@active.assay %in% names(obj@assays))) DefaultAssay(obj) <- names(obj@assays)[1]
gc_info <- gc(verbose = FALSE)
r_max_mb <- sum(gc_info[, 6])
cat(sprintf('class=%s assays=%s active=%s dim=%dx%d reductions=%s r_gc_max_mb=%.1f\\n',
  paste(class(obj), collapse='/'),
  paste(names(obj@assays), collapse=','),
  obj@active.assay,
  nrow(obj), ncol(obj),
  paste(names(obj@reductions), collapse=','),
  r_max_mb))
cat('meta_cols=', paste(colnames(obj@meta.data), collapse=','), '\\n', sep='')
if ('subclusters' %in% colnames(obj@meta.data)) {{
  cat('n_subclusters=', length(unique(obj@meta.data$subclusters)), ' ', paste(head(sort(unique(as.character(obj@meta.data$subclusters))), 20), collapse=','), '\\n', sep='')
}}
rm(obj); invisible(gc())
"""
        results.append(probe_r_script(label, r_code))

    max_rss = max((r.get("peak_rss_gb", 0.0) for r in results), default=0.0)
    breaker = any(r.get("exceeds_12gb_breaker", False) for r in results)
    summary = {
        "checked_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "limit_gb": LIMIT_GB,
        "max_peak_rss_gb": max_rss,
        "circuit_breaker_triggered": breaker,
        "all_rc_zero": all(r.get("exit_code") == 0 for r in results),
        "probes": results,
    }
    RUNS_DIR.mkdir(parents=True, exist_ok=True)
    out_path = RUNS_DIR / "step0_ram_probe.json"
    out_path.write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"\nSaved {out_path} | max_peak_rss_gb={max_rss:.3f} | breaker={breaker}", flush=True)
    return 2 if breaker else (0 if summary["all_rc_zero"] else 1)


if __name__ == "__main__":
    sys.exit(main())
