#!/usr/bin/env python3
"""
Item #133 Stage 5 Wave 1:
1) 4D joint deduplication audit of GSE216883 vs GSE216884 (GSM SOFT + barcodes + features + RNA count matrix values)
2) Donor/repeat/pairing metadata audit for GSE277596, GSE207633, GSE200815, GSE194315, GSE211783
3) BioStudies API discovery & processed-matrix fetch (E-MTAB-10948, E-MTAB-8207, E-MTAB-11791, E-MTAB-8322) + Broad SCP469 probe
Zero hardcoded machine paths: uses WORK_ROOT env var or script parent directory.
"""
import gzip
import hashlib
import io
import json
import os
import re
import subprocess
import tarfile
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

import numpy as np
import pandas as pd
import scipy.io
import scipy.sparse

WORK_ROOT = Path(os.environ.get("WORK_ROOT", Path(__file__).resolve().parents[1]))
DATA_DIR = WORK_ROOT / "data"
OUT_DIR = WORK_ROOT / "transfer_wave1"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def curl_text(url: str, timeout: int = 45) -> tuple[int, str]:
    cmd = ["curl.exe", "-sSL", "--ssl-no-revoke", "--max-time", str(timeout), url]
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return p.returncode, p.stdout


def curl_http_status(url: str, timeout: int = 30) -> dict:
    cmd = [
        "curl.exe", "-sSL", "--ssl-no-revoke", "--max-time", str(timeout),
        "-o", os.devnull, "-w", "%{http_code}|%{url_effective}|%{size_download}", url,
    ]
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    parts = p.stdout.strip().split("|")
    return {
        "url": url,
        "returncode": p.returncode,
        "http_code": parts[0] if len(parts) > 0 else "",
        "effective_url": parts[1] if len(parts) > 1 else "",
        "size_download": parts[2] if len(parts) > 2 else "",
    }


def curl_download(url: str, dest: Path, timeout: int = 600) -> dict:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        return {"file": dest.name, "status": "cached", "bytes": dest.stat().st_size, "url": url}
    tmp = dest.with_suffix(dest.suffix + ".part")
    cmd = ["curl.exe", "-fSL", "--ssl-no-revoke", "--retry", "2", "--max-time", str(timeout), "-o", str(tmp), url]
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if p.returncode == 0 and tmp.exists() and tmp.stat().st_size > 0:
        tmp.replace(dest)
        return {"file": dest.name, "status": "downloaded", "bytes": dest.stat().st_size, "url": url}
    if tmp.exists():
        tmp.unlink(missing_ok=True)
    return {"file": dest.name, "status": f"failed_rc_{p.returncode}", "stderr": p.stderr[:300], "url": url}


def parse_soft_samples(gse: str) -> list[dict]:
    url = f"https://www.ncbi.nlm.nih.gov/geo/query/acc.cgi?acc={gse}&targ=gsm&form=text&view=quick"
    rc, txt = curl_text(url, timeout=60)
    samples = []
    cur = None
    for line in txt.splitlines():
        if line.startswith("^SAMPLE = "):
            if cur:
                samples.append(cur)
            cur = {"gsm": line.split("=", 1)[1].strip(), "title": "", "characteristics": [], "relations": [], "source": "", "library_strategy": ""}
        elif cur is not None:
            if line.startswith("!Sample_title = "):
                cur["title"] = line.split("=", 1)[1].strip()
            elif line.startswith("!Sample_source_name_ch1 = "):
                cur["source"] = line.split("=", 1)[1].strip()
            elif line.startswith("!Sample_characteristics_ch1 = "):
                cur["characteristics"].append(line.split("=", 1)[1].strip())
            elif line.startswith("!Sample_relation = "):
                cur["relations"].append(line.split("=", 1)[1].strip())
            elif line.startswith("!Sample_library_strategy = "):
                cur["library_strategy"] = line.split("=", 1)[1].strip()
    if cur:
        samples.append(cur)
    return samples


def inspect_tar_10x(tar_path: Path) -> dict:
    """Group 10x files (barcodes/features/matrix or .h5) inside a GEO RAW.tar by sample prefix."""
    groups = {}
    with tarfile.open(tar_path, "r:*") as tf:
        members = [m for m in tf.getmembers() if m.isfile()]
        for m in members:
            name = Path(m.name).name
            m_gsm = re.match(r"^(GSM\d+)", name)
            key = m_gsm.group(1) if m_gsm else name.split("_")[0]
            groups.setdefault(key, {"files": [], "barcodes": None, "features": None, "matrix_meta": None})
            groups[key]["files"].append({"name": name, "size": m.size})
            low = name.lower()
            if "barcodes" in low and low.endswith(".gz"):
                raw = tf.extractfile(m).read()
                bcs = [x.strip() for x in gzip.decompress(raw).decode("utf-8", errors="replace").splitlines() if x.strip()]
                groups[key]["barcodes"] = bcs
            elif ("features" in low or "genes" in low) and low.endswith(".gz"):
                raw = tf.extractfile(m).read()
                feats = [x.strip() for x in gzip.decompress(raw).decode("utf-8", errors="replace").splitlines() if x.strip()]
                groups[key]["features"] = feats
            elif "matrix.mtx" in low and low.endswith(".gz"):
                raw = tf.extractfile(m).read()
                decomp = gzip.decompress(raw)
                sha = hashlib.sha256(decomp).hexdigest()
                # Also parse mtx header + scipy sparse summary
                mat = scipy.io.mmread(io.BytesIO(decomp)).tocsc()
                groups[key]["matrix_meta"] = {
                    "shape": list(mat.shape),
                    "nnz": int(mat.nnz),
                    "sum": float(mat.sum()),
                    "decomp_sha256": sha,
                    "col_sums_sha256": hashlib.sha256(np.asarray(mat.sum(axis=0)).ravel().astype(np.float64).tobytes()).hexdigest(),
                    "row_sums_sha256": hashlib.sha256(np.asarray(mat.sum(axis=1)).ravel().astype(np.float64).tobytes()).hexdigest(),
                }
            elif low.endswith(".h5"):
                raw = tf.extractfile(m).read()
                groups[key]["h5_sha256"] = hashlib.sha256(raw).hexdigest()
                groups[key]["h5_size"] = len(raw)
    return groups


def run_dedup_gse216885():
    print("[1/3] Running 4D joint deduplication audit: GSE216883 vs GSE216884...")
    t83 = DATA_DIR / "GSE216883" / "GSE216883_RAW.tar"
    t84 = DATA_DIR / "GSE216884" / "GSE216884_RAW.tar"
    soft83 = parse_soft_samples("GSE216883")
    soft84 = parse_soft_samples("GSE216884")
    g83 = inspect_tar_10x(t83) if t83.exists() else {}
    g84 = inspect_tar_10x(t84) if t84.exists() else {}

    # Align by sorted GSM order (3 samples each: PB, SF1, SF2)
    keys83 = sorted(g83.keys())
    keys84 = sorted(g84.keys())
    pair_audits = []
    exact_matrix_matches = 0
    exact_barcode_matches = 0
    for idx in range(min(len(keys83), len(keys84))):
        k83, k84 = keys83[idx], keys84[idx]
        d83, d84 = g83[k83], g84[k84]
        b83 = set(d83.get("barcodes") or [])
        b84 = set(d84.get("barcodes") or [])
        inter = len(b83 & b84)
        union = len(b83 | b84)
        jacc = round(inter / union, 6) if union else None
        if jacc == 1.0:
            exact_barcode_matches += 1
        f83 = d83.get("features") or []
        f84 = d84.get("features") or []
        feat_exact = (f83 == f84) and len(f83) > 0
        m83 = d83.get("matrix_meta") or {}
        m84 = d84.get("matrix_meta") or {}
        mat_sha_match = bool(m83.get("decomp_sha256") and m83.get("decomp_sha256") == m84.get("decomp_sha256"))
        col_sum_match = bool(m83.get("col_sums_sha256") and m83.get("col_sums_sha256") == m84.get("col_sums_sha256"))
        row_sum_match = bool(m83.get("row_sums_sha256") and m83.get("row_sums_sha256") == m84.get("row_sums_sha256"))
        if mat_sha_match or (col_sum_match and row_sum_match):
            exact_matrix_matches += 1
        pair_audits.append({
            "pair_index": idx,
            "gse216883_gsm": k83,
            "gse216884_gsm": k84,
            "gse216883_files": d83["files"],
            "gse216884_files": d84["files"],
            "n_barcodes_83": len(b83),
            "n_barcodes_84": len(b84),
            "barcode_intersection": inter,
            "barcode_jaccard": jacc,
            "n_features_83": len(f83),
            "n_features_84": len(f84),
            "features_exact_equal": feat_exact,
            "matrix_83": m83,
            "matrix_84": m84,
            "matrix_decomp_sha256_equal": mat_sha_match,
            "matrix_col_sums_equal": col_sum_match,
            "matrix_row_sums_equal": row_sum_match,
        })

    if len(pair_audits) > 0 and exact_matrix_matches == len(pair_audits) and exact_barcode_matches == len(pair_audits):
        verdict = "DUPLICATE_RNA_MATRIX_DROP_GSE216884"
        action = "Keep GSE216883 (3 GSMs); drop GSE216884 from discovery scRNA merge to prevent 100% duplicate cell inflation."
    elif len(pair_audits) > 0 and exact_barcode_matches == 0 and exact_matrix_matches == 0:
        verdict = "DISTINCT_MATRICES_AND_BARCODES_KEEP_BOTH"
        action = "Keep both GSE216883 and GSE216884 as distinct datasets (distinct BioSamples, barcodes, and count matrices)."
    else:
        verdict = "PARTIAL_OVERLAP_MANUAL_REVIEW"
        action = "Inspect pair_audits for partial overlap."

    receipt = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "super_series": "GSE216885",
        "sub_series": ["GSE216883", "GSE216884"],
        "soft_metadata": {"GSE216883": soft83, "GSE216884": soft84},
        "pair_audits": pair_audits,
        "summary": {
            "n_pairs_checked": len(pair_audits),
            "exact_barcode_matches": exact_barcode_matches,
            "exact_matrix_matches": exact_matrix_matches,
            "verdict": verdict,
            "recommended_action": action,
        },
    }
    out = OUT_DIR / "dedup_gse216885_receipt.json"
    out.write_text(json.dumps(receipt, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"  [DEDUP VERDICT] {verdict} (pairs={len(pair_audits)}, bc_match={exact_barcode_matches}, mat_match={exact_matrix_matches})")
    return receipt


def run_cohort_metadata_audit():
    print("[2/3] Running donor/repeat/pairing metadata audits...")
    audit = {"timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "cohorts": {}}

    # GSE277596
    p_i = DATA_DIR / "GSE277596" / "GSE277596_metadata_i.txt.gz"
    p_q = DATA_DIR / "GSE277596" / "GSE277596_metadata_q.txt.gz"
    g27 = {}
    for label, p in [("metadata_i", p_i), ("metadata_q", p_q)]:
        if p.exists():
            df = pd.read_csv(p, sep=None, engine="python")
            col_summary = {}
            for c in df.columns:
                if df[c].nunique(dropna=False) <= 30:
                    col_summary[c] = {str(k): int(v) for k, v in df[c].value_counts(dropna=False).items()}
                else:
                    col_summary[c] = {"nunique": int(df[c].nunique(dropna=False)), "sample_vals": [str(x) for x in df[c].dropna().unique()[:5]]}
            g27[label] = {"nrows": int(len(df)), "columns": list(df.columns), "summary": col_summary}
    audit["cohorts"]["GSE277596"] = g27

    # GSE207633
    p_c = DATA_DIR / "GSE207633" / "GSE207633_Patient_Clinical-MetaData.xlsx"
    p_s = DATA_DIR / "GSE207633" / "GSE207633_ScRNASeq-MetaData.xlsx"
    g207 = {}
    if p_c.exists():
        df_c = pd.read_excel(p_c)
        g207["clinical_rows"] = int(len(df_c))
        g207["clinical_cols"] = list(df_c.columns)
        g207["clinical_preview"] = df_c.head(25).astype(str).to_dict(orient="records")
    if p_s.exists():
        df_s = pd.read_excel(p_s)
        g207["sc_rows"] = int(len(df_s))
        g207["sc_cols"] = list(df_s.columns)
        for c in df_s.columns:
            if df_s[c].nunique(dropna=False) <= 30:
                g207.setdefault("sc_value_counts", {})[c] = {str(k): int(v) for k, v in df_s[c].value_counts(dropna=False).items()}
    audit["cohorts"]["GSE207633"] = g207

    # GSE200815
    p_200 = DATA_DIR / "GSE200815" / "GSE200815_Inventory_and_clinical_data.xlsx"
    if p_200.exists():
        xl = pd.ExcelFile(p_200)
        g200 = {"sheets": xl.sheet_names}
        for sh in xl.sheet_names:
            df = xl.parse(sh)
            g200[sh] = {"nrows": int(len(df)), "cols": list(df.columns), "preview": df.head(25).astype(str).to_dict(orient="records")}
        audit["cohorts"]["GSE200815"] = g200

    # GSE194315
    p_194s = DATA_DIR / "GSE194315" / "GSE194315_StudyInfo_20220124.xlsx"
    p_194c = DATA_DIR / "GSE194315" / "GSE194315_CellMetadata-PSA_TotalCiteseq_20220103.tsv.gz"
    g194 = {}
    if p_194s.exists():
        xl = pd.ExcelFile(p_194s)
        g194["study_sheets"] = xl.sheet_names
        for sh in xl.sheet_names:
            df = xl.parse(sh)
            g194[f"sheet_{sh}"] = {"nrows": int(len(df)), "cols": list(df.columns), "preview": df.head(15).astype(str).to_dict(orient="records")}
    if p_194c.exists():
        df = pd.read_csv(p_194c, sep="\t", nrows=500000)
        g194["cell_meta_rows"] = int(len(df))
        g194["cell_meta_cols"] = list(df.columns)
        for c in df.columns:
            if df[c].nunique(dropna=False) <= 40:
                g194.setdefault("cell_meta_counts", {})[c] = {str(k): int(v) for k, v in df[c].value_counts(dropna=False).items()}
    audit["cohorts"]["GSE194315"] = g194

    # GSE211783 SOFT + tar members
    soft211 = parse_soft_samples("GSE211783")
    t211 = DATA_DIR / "GSE211783" / "GSE211783_RAW.tar"
    members211 = []
    if t211.exists():
        with tarfile.open(t211, "r:*") as tf:
            members211 = [{"name": m.name, "size": m.size} for m in tf.getmembers() if m.isfile()]
    audit["cohorts"]["GSE211783"] = {"soft_samples": soft211, "tar_members": members211}

    # GSE205095 SOFT (check PB/Syn pairing)
    audit["cohorts"]["GSE205095"] = {"soft_samples": parse_soft_samples("GSE205095")}

    out = OUT_DIR / "bigram_cohort_audit.json"
    out.write_text(json.dumps(audit, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"  [AUDIT] Wrote {out.name}")
    return audit


def fetch_biostudies_and_scp():
    print("[3/3] Fetching BioStudies 4 cohorts (processed files only) + probing Broad SCP469...")
    accs = ["E-MTAB-10948", "E-MTAB-8207", "E-MTAB-11791", "E-MTAB-8322"]
    receipt = {"timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "biostudies": {}, "scp469": {}}

    download_jobs = []
    for acc in accs:
        info_url = "/".join(["https://www.ebi.ac.uk/biostudies/api/v1/studies", acc, "info"])
        rc_i, txt_i = curl_text(info_url, timeout=45)
        info = json.loads(txt_i) if rc_i == 0 and txt_i.strip().startswith("{") else {}
        ftp_link = info.get("ftpLink", "")
        files_url = "/".join(["https://www.ebi.ac.uk/biostudies/api/v1/studies", acc, "files?pageSize=200"])
        rc_f, txt_f = curl_text(files_url, timeout=45)
        fjson = json.loads(txt_f) if rc_f == 0 and txt_f.strip().startswith("{") else {}
        flist = fjson.get("data", []) if isinstance(fjson, dict) else []
        selected = []
        skipped_raw = 0
        for item in flist:
            rel = item.get("path") or item.get("name") or ""
            low = rel.lower()
            if low.endswith((".fastq.gz", ".fq.gz", ".bam", ".bai", ".cram", ".sra")):
                skipped_raw += 1
                continue
            # Keep processed matrices, sdrf, idf, h5, h5ad, rds, mtx, barcodes, features, tsv, csv, txt, tar, zip
            if ftp_link:
                https_base = ftp_link.replace("ftp://ftp.ebi.ac.uk/", "https://ftp.ebi.ac.uk/").rstrip("/")
                files_seg = "Files"
                rel_parts = [seg for seg in rel.split("/") if seg]
                url = "/".join([https_base, *rel_parts]) if files_seg in rel_parts else "/".join([https_base, files_seg, *rel_parts])
                # BioStudies API v1 ftpLink already points to study root; files live under Files/ unless sdrf/idf at root or Files/
                # Check standard BioStudies HTTPS path
                selected.append({"rel": rel, "size": item.get("size"), "url": "/".join(["https://www.ebi.ac.uk/biostudies/files", acc, *rel_parts])})
        receipt["biostudies"][acc] = {
            "ftpLink": ftp_link,
            "total_listed_files": len(flist),
            "skipped_raw_sequencing_files": skipped_raw,
            "selected_processed_count": len(selected),
            "selected_files": [x["rel"] for x in selected[:50]],
            "downloads": [],
        }
        for x in selected:
            dest = DATA_DIR / acc / Path(x["rel"]).name
            download_jobs.append((acc, x["url"], dest))

    print(f"  [BIOSTUDIES] Total processed/metadata files queued across 4 accessions: {len(download_jobs)}")
    with ThreadPoolExecutor(max_workers=4) as ex:
        futs = {ex.submit(curl_download, url, dest, 600): (acc, url, dest) for acc, url, dest in download_jobs}
        for fut in as_completed(futs):
            acc, url, dest = futs[fut]
            res = fut.result()
            receipt["biostudies"][acc]["downloads"].append(res)
            print(f"  [{acc}] {res['file']}: {res['status']} ({res.get('bytes', 0)})")

    # Probe Broad SCP469 (read-only API status check, no auth bypass)
    scp_probe = curl_http_status("https://singlecell.broadinstitute.org/single_cell/api/v1/studies/SCP469")
    scp_page = curl_http_status("https://singlecell.broadinstitute.org/single_cell/study/SCP469")
    rc_s, txt_s = curl_text("https://singlecell.broadinstitute.org/single_cell/api/v1/studies/SCP469", timeout=30)
    receipt["scp469"] = {
        "api_probe": scp_probe,
        "page_probe": scp_page,
        "api_snippet": txt_s[:400],
    }

    out = OUT_DIR / "bigram_biostudies_scp_receipt.json"
    out.write_text(json.dumps(receipt, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"  [BIOSTUDIES+SCP] Wrote {out.name} (SCP469 HTTP={scp_probe['http_code']})")
    return receipt


if __name__ == "__main__":
    run_dedup_gse216885()
    run_cohort_metadata_audit()
    fetch_biostudies_and_scp()
    print("[ALL_DONE] 01_audit_dedup_biostudies.py finished.")
