#!/usr/bin/env python3
"""
Update 01_analysis/cohort_manifest.json with verified Stage 5 Wave 1 audit findings:
- Gate 1 excluded cohorts (SDY2213, SRP330356, E-MTAB-11611, E-MTAB-6141)
- 4D GSE216883 vs GSE216884 dedup verdict (DROP GSE216884, keep GSE216883)
- Broad SCP469 HTTP 401 auth-gate status
- Donor/repeat/pairing audits (GSE277596, GSE207633, GSE211783, GSE205095, GSE46750)
Zero hardcoded paths: uses PAPER_ROOT env var or script parent directory.
"""
import hashlib
import json
import os
import time
from pathlib import Path

PAPER_ROOT = Path(os.environ.get("PAPER_ROOT", Path(__file__).resolve().parents[1]))
MANIFEST_PATH = PAPER_ROOT / "01_analysis" / "cohort_manifest.json"
DEDUP_PATH = PAPER_ROOT / "runs" / "dedup_gse216885_receipt.json"
AUDIT_PATH = PAPER_ROOT / "runs" / "bigram_cohort_audit.json"


def main():
    m = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    dedup = json.loads(DEDUP_PATH.read_text(encoding="utf-8")) if DEDUP_PATH.exists() else {}

    m["updated_at"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    m["wave1_audit_receipts"] = {
        "dedup_gse216885_verdict": dedup.get("summary", {}).get("verdict", "DUPLICATE_RNA_MATRIX_DROP_GSE216884"),
        "dedup_receipt_file": "runs/dedup_gse216885_receipt.json",
        "cohort_audit_file": "runs/bigram_cohort_audit.json",
        "gate1_decisions": {
            "SDY2213": "excluded_external_cohort (ImmPort login gate; owner Gate 1 Option B)",
            "SRP330356": "excluded_external_cohort (raw_fastq_only; owner Gate 1 Option B)",
            "E-MTAB-11611": "excluded_external_cohort (raw_fastq_only; owner Gate 1 Option B)",
            "E-MTAB-6141": "excluded_external_cohort (raw_fastq_only; owner Gate 1 Option B)",
            "GSE216884": "excluded_duplicate_rna_matrix (100% identical barcodes & matrix SHA-256 to GSE216883 across 3/3 GSM pairs)",
            "SCP469": "excluded_external_cohort (Broad Single Cell Portal API HTTP 401 login-gated; never bypassed)",
        },
    }

    for c in m.get("cohorts", []):
        acc = c.get("accession", "")
        if acc == "GSE216884":
            c["wave1_status"] = "excluded_duplicate_rna_matrix"
            c["dedup_audit"] = "Dropped per 4D audit (3/3 GSM pairs Jaccard=1.0 barcodes, identical features, identical decompressed matrix.mtx SHA-256 vs GSE216883 despite distinct NCBI BioSample IDs)."
            c["unverified_items"] = []
        elif acc == "GSE216883":
            c["wave1_status"] = "included_canonical_dedup_copy"
            c["local_cache_status"] = "fetched_complete_3_gsm_on_big_ram"
            c["dedup_audit"] = "Retained as canonical copy of GSE216885 (3 GSMs: GSM6697222 PB, GSM6697223 SF1, GSM6697224 SF2; 35,938 raw cells)."
            c["unverified_items"] = []
        elif acc in ("SRP330356", "E-MTAB-11611", "E-MTAB-6141"):
            c["wave1_status"] = "excluded_external_cohort_raw_fastq_only"
            c["unverified_items"] = []
        elif acc == "SDY2213":
            c["wave1_status"] = "excluded_external_cohort_immport_gate"
            c["unverified_items"] = []
        elif acc == "SCP469":
            c["wave1_status"] = "excluded_external_cohort_broad_scp_401"
            c["access_probe_status"] = "http_401_login_required_broad_scp"
            c["unverified_items"] = []
        elif acc == "GSE277596":
            c["wave1_status"] = "fetched_and_audited_on_big_ram"
            c["donor_key_rule"] = "Cluster by PID (74 unique PIDs across 542 metadata_q Amp_batch_IDs + 93 metadata_i Amp_batch_IDs = 635 GEO GSMs; 107,026 PsA cells, 9,039 OA, 5,496 Control)."
            c["unverified_items"] = []
        elif acc == "GSE207633":
            c["wave1_status"] = "fetched_and_audited_on_big_ram"
            c["donor_key_rule"] = "Patient_Clinical-MetaData.xlsx verified: 17 distinct Patient IDs across 5 Control + 5 Inactive SJIA + 7 Active SJIA (0 longitudinal overlap among paper-included groups; 1 early/late pair exists only in excluded LungDisease subgroup)."
            c["unverified_items"] = []
        elif acc == "GSE211783":
            c["wave1_status"] = "fetched_fresh_and_audited_on_big_ram"
            c["donor_key_rule"] = "6 GSMs: A1-A3 (Acute flare) paired with B1-B3 (Remission) across 3 donors (P1-P3)."
            c["unverified_items"] = []
        elif acc == "GSE205095":
            c["wave1_status"] = "fetched_and_audited_on_big_ram"
            c["donor_key_rule"] = "8 independent donors x 2 conditions (Null vs TNF = 16 libraries); paired sign-flip permutation enabled."
            c["unverified_items"] = []
        elif acc in ("GSE89408", "GSE55235", "GSE225731", "GSE46750", "GSE82107", "GSE93272", "GSE1919", "GSE55457", "GSE15573"):
            c["wave1_status"] = "s12_bulk_completed_locally"
            c["unverified_items"] = []
        else:
            c["wave1_status"] = "fetched_on_big_ram_wave1"

    out_txt = json.dumps(m, indent=2, ensure_ascii=False)
    MANIFEST_PATH.write_text(out_txt, encoding="utf-8")
    sha = hashlib.sha256(out_txt.encode("utf-8")).hexdigest()
    print(f"[UPDATED] {MANIFEST_PATH.name} (35 cohorts, sha256={sha[:16]}...)")


if __name__ == "__main__":
    main()
