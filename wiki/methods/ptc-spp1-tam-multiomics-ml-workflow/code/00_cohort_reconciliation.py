#!/usr/bin/env python
# -*- coding: utf-8 -*-
## ============================================================================
## pmc13788201 · Step 00 — Bulk cohort reconciliation (BLOCKER 2 audit) and
## pre-ComBat clean matrix builder.
##
## npj Precis Oncol (2026) 10:452. This script is the sample-denominator
## auditor mandated by plan.md §1: it reconciles every candidate bulk sample
## across TCGA-THCA (UCSC Xena HiSeqV2), GTEx v8 Thyroid and the 5 Meta-PTC
## GPL570 GEO series against the paper's stated denominators and the
## READ-ONLY supplementary data (MOESM2 / MOESM3).
##
## MOESM2 / MOESM3 are used STRICTLY as read-only reference: they are parsed
## only to flag `in_moesm3_reference_only` and to audit denominators. They are
## NEVER used for feature selection, sample splitting, labelling or
## thresholding.
##
## Outputs:
##   data_small/cohort_reconciliation.tsv          one row per candidate sample
##   runs/step00_reconciliation_summary.json       denominator reconciliation
##   data_small/bulk_clean/tcga_expr_log2.tsv.gz   gene x TCGA samples (log2)
##   data_small/bulk_clean/gtex_thyroid_expr_log2.tsv.gz
##   data_small/bulk_clean/tcga_clinical_merged.tsv
##   data_small/bulk_clean/meta_ptc_per_gse_raw/<GSE>_expr_log2.tsv.gz
##   (per-GSE gene-level matrices BEFORE any cross-cohort normalization or
##    ComBat -> keeps Step 8 descriptive and Step 9 ML 100% isolated)
## ============================================================================

import gzip
import hashlib
import json
import os
import re
from collections import Counter, OrderedDict
from pathlib import Path

import numpy as np
import pandas as pd

T0 = pd.Timestamp.now()

PROJ = Path(os.environ.get("PAPER_ROOT") or Path(__file__).resolve().parents[1])
RAW_TG = PROJ / "data_raw" / "tcga_gtex"
RAW_META = PROJ / "data_raw" / "meta_ptc"
RAW_SUPP = PROJ / "intake" / "supp"
DS = PROJ / "data_small"
BULK = DS / "bulk_clean"
META_RAW = BULK / "meta_ptc_per_gse_raw"
RUNS = PROJ / "runs"
for d in (DS, BULK, META_RAW, RUNS):
    d.mkdir(parents=True, exist_ok=True)

GSES = ["GSE29265", "GSE60542", "GSE33630", "GSE6004", "GSE35570"]

## Paper-stated denominators (text + supplementary audit, plan.md §1)
PAPER = {
    "tcga_download": 515,
    "gtex_toil_download": 279,
    "bulk_download_total": 794,
    "tcga_pn_verified_methods": 450,        # 228 pN0 + 222 pN1
    "tcga_pn0_methods": 228,
    "tcga_pn1_methods": 222,
    "meta_descriptive": 191,                # 120 Normal + 21 pN0 + 50 pN1
    "meta_classification": 71,              # 21 pN0 + 50 pN1
    "moesm3_tcga_01": 500,
    "moesm3_gsm": 71,
    "moesm2_rows": 3630,
    "moesm2_features_text": 120,
    "moesm2_features_actual": 119,
    "moesm2_glmboost_rf_features": 16,
}

summary = OrderedDict()
summary["generated_at"] = str(T0)
summary["script"] = "src/00_cohort_reconciliation.py"
summary["leakage_policy"] = (
    "MOESM2/MOESM3 read-only reference; never used for feature selection, "
    "splitting, labelling or thresholding."
)


def sha256_lines(values):
    h = hashlib.sha256()
    for v in sorted(values):
        h.update(str(v).encode())
        h.update(b"\n")
    return h.hexdigest()


def log(msg):
    print(f"[step00] {msg}", flush=True)


## ============================================================================
## 1. TCGA-THCA expression sample IDs (HiSeqV2 header)
## ============================================================================
with gzip.open(RAW_TG / "THCA_HiSeqV2.gz", "rt") as f:
    expr_header = f.readline().rstrip("\n").split("\t")
EXPR_SAMPLES = expr_header[1:]
expr_set = set(EXPR_SAMPLES)

tcga_type_counter = Counter(s.split("-")[-1][:2] for s in EXPR_SAMPLES)
log(f"HiSeqV2 samples: {len(EXPR_SAMPLES)} types={dict(tcga_type_counter)}")

## ============================================================================
## 2. Clinical matrix, survival, cBioPortal
## ============================================================================
clin = pd.read_csv(RAW_TG / "THCA_clinicalMatrix.tsv", sep="\t", low_memory=False)
clin = clin.set_index("sampleID", drop=False)

surv = pd.read_csv(RAW_TG / "TCGA_survival_data.txt", sep="\t")
surv = surv[surv["sample"].isin(expr_set)].copy()
surv_idx = surv.set_index("sample")

with open(RAW_TG / "cbio_mutations.json") as f:
    muts = json.load(f)
mut_pat = {}
for r in muts:
    pid = r["patientId"]
    gene = (r.get("keyword") or "").split()[0] if r.get("keyword") else None
    rec = mut_pat.setdefault(pid, {"mutation_count": 0, "genes": set()})
    rec["mutation_count"] += 1
    if gene:
        rec["genes"].add(gene)
for pid, rec in mut_pat.items():
    for g in ("BRAF", "NRAS", "HRAS", "KRAS"):
        rec[f"{g}_mut"] = g in rec["genes"]
    rec["genes"] = sorted(rec["genes"])
log(f"cbio mutations: {len(muts)} records across {len(mut_pat)} patients")


def tcga_type_code(sample_id):
    return sample_id.split("-")[-1][:2]


def harmonize_pn(raw, tissue_type):
    if tissue_type in ("Normal_GTEx", "ANT_TCGA", "Normal_GEO"):
        return "Normal"
    if pd.isna(raw):
        return "pNX_or_NA"
    r = str(raw).strip().upper()
    if r in ("N0", "PN0"):
        return "pN0"
    if r.startswith("N1") or r.startswith("PN1"):
        return "pN1"
    if r == "N0A":  # safety
        return "pN0"
    return "pNX_or_NA"


## ============================================================================
## 3. Read-only MOESM2 / MOESM3 reference (AUDIT ONLY — never used downstream)
## ============================================================================
moesm2 = pd.read_excel(RAW_SUPP / "41698_2026_1774_MOESM2_ESM.xlsx")
moesm3 = pd.read_excel(RAW_SUPP / "41698_2026_1774_MOESM3_ESM.xlsx")
moesm3_ids = set(moesm3["Samples"].astype(str))
moesm3_tcga = sorted(s for s in moesm3_ids if s.startswith("TCGA"))
moesm3_gsm = sorted(s for s in moesm3_ids if s.startswith("GSM"))
moesm2_algos = moesm2["Algorithm"].value_counts().to_dict()
moesm2_gbrf = moesm2.loc[moesm2["Algorithm"] == "glmBoost+RF", "Features"].tolist()
summary["moesm_reference_audit"] = {
    "moesm3_n_rows": int(len(moesm3)),
    "moesm3_n_model_columns": int(moesm3.shape[1] - 1),
    "moesm3_tcga_01": len(moesm3_tcga),
    "moesm3_gsm": len(moesm3_gsm),
    "moesm3_tcga01_unique_patients": len({s[:12] for s in moesm3_tcga}),
    "moesm2_n_rows": int(len(moesm2)),
    "moesm2_n_unique_features": int(moesm2["Features"].nunique()),
    "moesm2_n_unique_algorithms": int(moesm2["Algorithm"].nunique()),
    "moesm2_glmboost_rf_n_features": len(moesm2_gbrf),
    "paper_text_feature_claim": PAPER["moesm2_features_text"],
    "audit_note": "read-only reference; never used for selection/split/threshold",
}

## ============================================================================
## 4. GTEx v8 thyroid GCT
## ============================================================================
with gzip.open(RAW_TG / "gtex_v8_thyroid_tpm.gct.gz", "rt") as f:
    _ver = f.readline()
    dims = f.readline().rstrip("\n").split("\t")
    gct_header = f.readline().rstrip("\n").split("\t")
gtex_samples = gct_header[3:]
log(f"GTEx v8 gct dims={dims} samples={len(gtex_samples)}")

## ============================================================================
## 5. Toil phenotype (reference audit of the 794-sample download claim)
## ============================================================================
toil_counts = Counter()
toil_samples = set()
with gzip.open(RAW_TG / "TcgaTargetGTEX_phenotype.txt.gz", "rt",
               errors="replace") as f:
    header = f.readline().rstrip("\n").split("\t")
    for line in f:
        p = line.rstrip("\n").split("\t")
        if len(p) >= 7 and "Thyroid" in p[3]:
            toil_counts[(p[6], p[4])] += 1
            toil_samples.add(p[0])
toil_tcga = sum(v for (st, _), v in toil_counts.items() if st == "TCGA")
toil_gtex = sum(v for (st, _), v in toil_counts.items() if st == "GTEX")
summary["bulk_download_reconciliation"] = {
    "paper_claim_tcga": PAPER["tcga_download"],
    "paper_claim_gtex_toil": PAPER["gtex_toil_download"],
    "paper_claim_total": PAPER["bulk_download_total"],
    "toil_phenotype_actual": {
        "tcga_total": int(toil_tcga),
        "gtex_thyroid": int(toil_gtex),
        "total": int(toil_tcga + toil_gtex),
        "by_group": {f"{k[0]}|{k[1]}": v for k, v in sorted(toil_counts.items())},
    },
    "local_files_actual": {
        "THCA_HiSeqV2_samples": len(EXPR_SAMPLES),
        "HiSeqV2_type_codes": {k: v for k, v in sorted(tcga_type_counter.items())},
        "gtex_v8_thyroid_samples": len(gtex_samples),
        "note": ("HiSeqV2 (Xena/GDC) and GTEx v8 release differ in release "
                 "scope from the Xena-Toil TARGET-GTEx joint set used by the "
                 "paper (515+279=794); exact overlap below."),
    },
    "id_overlap": {
        "hiseqv2_in_toil": int(len(expr_set & toil_samples)),
        "hiseqv2_not_in_toil": sorted(expr_set - toil_samples),
        "toil_thca_gtex_not_in_local": int(
            len(toil_samples - expr_set - set(gtex_samples))),
    },
}

## ============================================================================
## 6. Meta-PTC GEO series parsing (ALL !Sample_characteristics_ch1 lines)
## ============================================================================

def parse_series_matrix_header(path):
    """Parse a GEO series matrix header block: accession, title, ALL
    characteristics_ch1 lines (not just the first)."""
    accs = titles = None
    chars = []
    with gzip.open(path, "rt", errors="replace") as f:
        for line in f:
            if line.startswith("!series_matrix_table_begin"):
                break
            if line.startswith("!Sample_geo_accession"):
                accs = [t.strip().strip('"') for t in
                        line.rstrip("\n").split("\t")[1:]]
            elif line.startswith("!Sample_title"):
                titles = [t.strip().strip('"') for t in
                          line.rstrip("\n").split("\t")[1:]]
            elif line.startswith("!Sample_characteristics_ch1"):
                chars.append([t.strip().strip('"') for t in
                              line.rstrip("\n").split("\t")[1:]])
    return accs, titles, chars


def char_value(chars, i, key_regex):
    """Return the value part of a characteristics entry whose key matches."""
    for c in chars:
        kv = c[i] if i < len(c) else ""
        if ":" in kv:
            k, v = kv.split(":", 1)
            if re.search(key_regex, k.strip(), re.I):
                return v.strip()
    return ""


def classify_gse29265(title, chars, i):
    tissue_raw = char_value(chars, i, r"^tissue$").lower()
    if "anaplastic" in tissue_raw:
        return "ATC_GEO", ""
    if "nontumor" in tissue_raw or "non-tumor" in tissue_raw:
        return "Normal_GEO", ""
    if "papillary" in tissue_raw:
        return "PTC_GEO", ""
    return "Unknown_GEO", ""


def classify_gse60542(title, chars, i):
    tl = title.lower()
    if "papillary thyroid carcinoma" in tl:
        tt = "PTC_GEO"
    elif "lymph node metastasis" in tl:
        tt = "Metastatic"
    elif "pleural metastasis" in tl:
        tt = "Metastatic"
    elif "recurrence" in tl:
        tt = "Metastatic"
    elif "normal lymph node" in tl:
        tt = "Normal_GEO"   # flagged non-thyroid below
    elif "normal thyroid" in tl:
        tt = "Normal_GEO"
    else:
        tt = "Unknown_GEO"
    n_raw = char_value(chars, i, r"^n0$")
    if not n_raw:
        tnm = char_value(chars, i, r"^tnm$")
        m = re.search(r"N([0-4Xx])[ab]?", tnm)
        n_raw = f"N{m.group(1)}" if m else ""
    return tt, n_raw


def classify_gse33630(title, chars, i):
    diag = char_value(chars, i, r"pathological diagnostic").lower()
    if "anaplastic" in diag or "(atc)" in diag:
        return "ATC_GEO", ""
    if "papillary" in diag or "(ptc)" in diag:
        return "PTC_GEO", ""
    if "non-tumor" in diag or "nontumor" in diag or "non-tumour" in diag:
        return "Normal_GEO", ""
    return "Unknown_GEO", ""


def classify_gse6004(title, chars, i):
    tissue = char_value(chars, i, r"^tissue").lower()
    if "normal" in tissue:
        return "Normal_GEO", ""
    if "cancer" in tissue or "tumor" in tissue or "tumour" in tissue:
        return "PTC_GEO", ""
    tl = title.lower()
    if "normal" in tl:
        return "Normal_GEO", ""
    return "PTC_GEO", ""


def classify_gse35570(title, chars, i):
    tissue = char_value(chars, i, r"type of thyroid").lower()
    if "normal" in tissue:
        return "Normal_GEO", ""
    if "ptc" in tissue or "papillary" in tissue:
        return "PTC_GEO", ""
    return "Unknown_GEO", ""


def donor_gse29265(title):
    m = re.search(r"(?:NPTC|PTC|ATC)(\d+)$", title)
    if m:
        return f"PT{m.group(1)}" if "ATC" not in title else f"ATC{m.group(1)}"
    m = re.search(r"([SV]\d+)[NT]$", title)
    if m:
        return m.group(1)
    return title


def donor_gse60542(title):
    return title.split(",")[0].split("-")[0].strip()


def donor_gse33630(title):
    m = re.match(r"(\d+)[TN]$", title)
    return m.group(1) if m else title


def donor_gse6004(title):
    pcs = re.findall(r"PC(\d+)", title)
    return f"PC{min(int(x) for x in pcs)}" if pcs else title


def donor_gse35570(title):
    m = re.search(r"gr_(\w+)$", title)
    if m:
        return f"gr_{m.group(1)}"
    m = re.search(r"(\d+)[NT]$", title)
    return m.group(1) if m else title


GSE_RULES = {
    "GSE29265": (classify_gse29265, donor_gse29265),
    "GSE60542": (classify_gse60542, donor_gse60542),
    "GSE33630": (classify_gse33630, donor_gse33630),
    "GSE6004":  (classify_gse6004, donor_gse6004),
    "GSE35570": (classify_gse35570, donor_gse35570),
}

geo_meta = {}   # gse -> dict(accs, titles, chars)
for gse in GSES:
    accs, titles, chars = parse_series_matrix_header(
        RAW_META / f"{gse}_series_matrix.txt.gz")
    geo_meta[gse] = dict(accs=accs, titles=titles, chars=chars)
    log(f"{gse}: {len(accs)} samples, {len(chars)} characteristics lines")

## ============================================================================
## 7. Build cohort_reconciliation rows
## ============================================================================
rows = []

## ---- TCGA-THCA -------------------------------------------------------------
tcga_pat_types = {}
for s in EXPR_SAMPLES:
    tcga_pat_types.setdefault(s[:12], set()).add(tcga_type_code(s))
paired_ant_patients = {p for p, t in tcga_pat_types.items()
                       if "01" in t and "11" in t}
summary["tcga_paired_ant_patients_n"] = len(paired_ant_patients)

for s in EXPR_SAMPLES:
    code = tcga_type_code(s)
    patient = s[:12]
    tissue = {"01": "Primary_Tumor", "11": "ANT_TCGA",
              "06": "Metastatic"}.get(code, f"TCGA_code_{code}")
    raw_pn = clin.loc[s, "pathologic_N"] if s in clin.index else np.nan
    hpn = harmonize_pn(raw_pn, tissue)
    in08 = (tissue == "ANT_TCGA") or (tissue == "Primary_Tumor"
                                    and hpn in ("pN0", "pN1"))
    in09 = tissue == "Primary_Tumor" and hpn in ("pN0", "pN1")
    reason = ""
    if tissue == "Metastatic":
        reason = "metastatic_sample_excluded_descriptive_and_ml"
    elif tissue == "Primary_Tumor" and hpn == "pNX_or_NA":
        reason = "pNX_or_missing_pathologic_N_excluded_from_pn_analyses"
    rows.append(dict(
        sample_id=s, patient_id=patient,
        cohort_source="TCGA-THCA_Xena_HiSeqV2",
        platform="Illumina_HiSeq_RNAseqV2_log2_norm_count",
        tissue_type=tissue, raw_pN=("" if pd.isna(raw_pn) else str(raw_pn)),
        harmonized_pN=hpn, has_expression=True,
        in_step08_descriptive=in08,
        in_step09_ml_classification=in09,
        exclusion_reason=reason,
        in_moesm3_reference_only=s in moesm3_ids,
        tcga_paired_ant_patient=patient in paired_ant_patients,
    ))

## ---- GTEx v8 thyroid --------------------------------------------------------
for s in gtex_samples:
    donor = "-".join(s.split("-")[:2])
    rows.append(dict(
        sample_id=s, patient_id=donor,
        cohort_source="GTEx_v8_thyroid",
        platform="GTEx_v8_RNASeq_TPM_gct",
        tissue_type="Normal_GTEx", raw_pN="", harmonized_pN="Normal",
        has_expression=True,
        in_step08_descriptive=True,
        in_step09_ml_classification=False,
        exclusion_reason="normal_tissue_not_in_ml_classification",
        in_moesm3_reference_only=s in moesm3_ids,
        tcga_paired_ant_patient=False,
    ))

## ---- Meta-PTC GEO -----------------------------------------------------------
for gse in GSES:
    meta = geo_meta[gse]
    cls_fn, donor_fn = GSE_RULES[gse]
    for i, gsm in enumerate(meta["accs"]):
        title = meta["titles"][i] if meta["titles"] else ""
        tissue, raw_pn = cls_fn(title, meta["chars"], i)
        hpn = harmonize_pn(raw_pn, tissue)
        nonthyroid_normal = (gse == "GSE60542"
                             and "normal lymph node" in title.lower())
        in08 = tissue in ("Normal_GEO", "PTC_GEO") and not nonthyroid_normal
        in09 = tissue == "PTC_GEO" and hpn in ("pN0", "pN1")
        reason = ""
        if tissue == "ATC_GEO":
            reason = "atc_histology_excluded"
        elif tissue == "Metastatic":
            reason = "metastatic_tissue_not_primary_ptc"
        elif nonthyroid_normal:
            reason = "non_thyroid_normal_lymph_node"
        elif tissue == "Normal_GEO":
            reason = "normal_tissue_not_in_ml_classification"
        elif tissue == "PTC_GEO" and hpn == "pNX_or_NA":
            reason = "pNX_or_missing_lymph_node_status"
        rows.append(dict(
            sample_id=gsm, patient_id=f"{gse}:{donor_fn(title)}",
            cohort_source=gse,
            platform="GPL570_Affymetrix_HG-U133_Plus_2",
            tissue_type=tissue, raw_pN=raw_pn, harmonized_pN=hpn,
            has_expression=True,
            in_step08_descriptive=in08,
            in_step09_ml_classification=in09,
            exclusion_reason=reason,
            in_moesm3_reference_only=gsm in moesm3_ids,
            tcga_paired_ant_patient=False,
        ))

cohort = pd.DataFrame(rows)
cohort.to_csv(DS / "cohort_reconciliation.tsv", sep="\t", index=False)
log(f"cohort_reconciliation.tsv: {len(cohort)} candidate rows")

## ============================================================================
## 8. Denominator reconciliation into summary JSON
## ============================================================================
tcga_rows = cohort[cohort.cohort_source == "TCGA-THCA_Xena_HiSeqV2"]
tcga_01 = tcga_rows[tcga_rows.tissue_type == "Primary_Tumor"]
pn0_n = int((tcga_01.harmonized_pN == "pN0").sum())
pn1_n = int((tcga_01.harmonized_pN == "pN1").sum())
pnx_n = int((tcga_01.harmonized_pN == "pNX_or_NA").sum())
moesm3_01 = tcga_01[tcga_01.in_moesm3_reference_only]
summary["tcga_primary_tumor_reconciliation"] = {
    "hiseqv2_primary_tumor_01": int(len(tcga_01)),
    "unique_patients": int(tcga_01.patient_id.nunique()),
    "verified_pN0": pn0_n,
    "verified_pN1": pn1_n,
    "verified_pN0_pN1_total": pn0_n + pn1_n,
    "pNX_or_missing_pN": pnx_n,
    "paper_methods_pn_total_228_222": PAPER["tcga_pn_verified_methods"],
    "moesm3_01_samples": int(len(moesm3_01)),
    "moesm3_01_in_expression_matrix": int(moesm3_01.has_expression.sum()),
    "gap_500_vs_verified_pn_explained": {
        "moesm3_01_with_pNX_or_NA": int(
            (moesm3_01.harmonized_pN == "pNX_or_NA").sum()),
        "moesm3_01_with_verified_pN": int(
            moesm3_01.harmonized_pN.isin(["pN0", "pN1"]).sum()),
        "explanation": ("MOESM3 retains all 500 -01 samples incl. pNX/missing-N;"
                        " verified pN0+pN1 = the ~450 Methods denominator; the "
                        "pNX/missing-N remainder quantifies the 450-vs-500 gap"),
    },
    "hiseqv2_01_not_in_moesm3": sorted(
        set(tcga_01.sample_id) - set(moesm3_tcga)),
}

meta_rows = cohort[cohort.platform == "GPL570_Affymetrix_HG-U133_Plus_2"]
desc = meta_rows[meta_rows.in_step08_descriptive]
cls = meta_rows[meta_rows.in_step09_ml_classification]
summary["meta_ptc_reconciliation"] = {
    "per_gse_tissue_counts": {
        g: meta_rows[meta_rows.cohort_source == g].tissue_type
        .value_counts().to_dict() for g in GSES},
    "step08_descriptive_total": int(len(desc)),
    "step08_descriptive_by_tissue": desc.tissue_type.value_counts().to_dict(),
    "step08_descriptive_by_gse": desc.cohort_source.value_counts().to_dict(),
    "paper_descriptive_target_191_120N_21pN0_50pN1":
        PAPER["meta_descriptive"],
    "step09_ml_classification_total": int(len(cls)),
    "step09_ml_by_pN": cls.harmonized_pN.value_counts().to_dict(),
    "step09_ml_by_gse": cls.cohort_source.value_counts().to_dict(),
    "step09_ml_metastatic_tissue_verified_pN_excluded": int(
        ((meta_rows.tissue_type == "Metastatic")
         & meta_rows.harmonized_pN.isin(["pN0", "pN1"])).sum()),
    "paper_classification_target_71": PAPER["meta_classification"],
    "delta_explanation": (
        "MOESM3's 71 GSMs mix GSE60542 normal thyroids, normal lymph nodes, "
        "LNM and PT samples plus 10 unlabeled GSE29265 PTCs; our verified "
        "rule keeps only primary PTC with verified pN0/pN1 -> strictly "
        "smaller, label-clean denominator."),
}
## exact MOESM3 GSM -> GSE/tissue mapping
moesm3_gsm_map = {}
for gse in GSES:
    m = geo_meta[gse]
    cls_fn, _ = GSE_RULES[gse]
    for i, a in enumerate(m["accs"]):
        if a in moesm3_ids:
            tt, rpn = cls_fn(m["titles"][i], m["chars"], i)
            moesm3_gsm_map[a] = {"gse": gse, "tissue_type": tt,
                                 "raw_pN": rpn,
                                 "title": m["titles"][i]}
summary["meta_ptc_reconciliation"]["moesm3_gsm_composition_audit"] = {
    "n_gsm": len(moesm3_gsm),
    "by_gse": dict(Counter(v["gse"] for v in moesm3_gsm_map.values())),
    "by_tissue_type": dict(Counter(
        v["tissue_type"] for v in moesm3_gsm_map.values())),
    "note": "read-only audit; MOESM3 GSMs include non-tumor tissues",
}
summary["moesm2_feature_audit"] = {
    "rows": int(len(moesm2)),
    "unique_features": int(moesm2["Features"].nunique()),
    "paper_text_claim": PAPER["moesm2_features_text"],
    "delta_120_vs_119": PAPER["moesm2_features_text"]
                        - int(moesm2["Features"].nunique()),
    "glmboost_rf_features": moesm2_gbrf,
    "glmboost_rf_n": len(moesm2_gbrf),
    "paper_claim_glmboost_rf": PAPER["moesm2_glmboost_rf_features"],
}

## ============================================================================
## 9. Pre-ComBat clean matrices  ->  data_small/bulk_clean/
## ============================================================================

## ---- 9a. TCGA expression (already log2(norm_count+1)) ------------------------
log("building tcga_expr_log2.tsv.gz ...")
tcga_expr = pd.read_csv(RAW_TG / "THCA_HiSeqV2.gz", sep="\t")
tcga_expr = tcga_expr.rename(columns={tcga_expr.columns[0]: "gene"})
tcga_expr["gene"] = tcga_expr["gene"].astype(str).str.strip()
tcga_expr = tcga_expr[tcga_expr["gene"].notna() & (tcga_expr["gene"] != "")]
dup_n = int(tcga_expr["gene"].duplicated().sum())
if dup_n:
    ## deterministic collapse: keep row with highest IQR per symbol
    v = tcga_expr.drop(columns=["gene"]).values.astype(float)
    iqr = np.nanpercentile(v, 75, axis=1) - np.nanpercentile(v, 25, axis=1)
    tcga_expr["_iqr"] = iqr
    tcga_expr = (tcga_expr.sort_values("_iqr", ascending=False)
                 .drop_duplicates("gene").drop(columns=["_iqr"]))
tcga_expr.to_csv(BULK / "tcga_expr_log2.tsv.gz", sep="\t",
                 index=False, compression="gzip")
summary["bulk_clean"] = {
    "tcga_expr_log2": {
        "n_genes": int(tcga_expr.shape[0]),
        "n_samples": int(tcga_expr.shape[1] - 1),
        "duplicate_symbols_collapsed_by_maxIQR": dup_n,
        "scale": "log2(norm_count+1) as delivered by UCSC Xena HiSeqV2",
    }
}

## ---- 9b. GTEx v8 thyroid TPM -> log2(TPM+1), symbol collapse ----------------
log("building gtex_thyroid_expr_log2.tsv.gz ...")
gtex = pd.read_csv(RAW_TG / "gtex_v8_thyroid_tpm.gct.gz", sep="\t",
                   skiprows=2)
gtex = gtex.rename(columns={"id": "row_id", "Name": "ensembl",
                            "Description": "gene"})
gtex["gene"] = gtex["gene"].astype(str).str.strip()
gtex = gtex[gtex["gene"].notna() & (gtex["gene"] != "")]
sample_cols = [c for c in gtex.columns
               if c.startswith("GTEX")]
gtex_genes = gtex["gene"].values.copy()
mat = np.log2(gtex[sample_cols].values.astype(np.float32) + np.float32(1.0))
del gtex
import gc; gc.collect()
## deterministic collapse by max IQR
iqr = np.percentile(mat, 75, axis=1) - np.percentile(mat, 25, axis=1)
order_iqr = np.argsort(-iqr)
seen_g = set()
keep_idx = []
for idx_r in order_iqr:
    gname = gtex_genes[idx_r]
    if gname not in seen_g:
        seen_g.add(gname)
        keep_idx.append(idx_r)
n_dup_g = int(len(gtex_genes) - len(keep_idx))
keep_idx = np.array(keep_idx, dtype=np.int64)
gtex_out = pd.DataFrame(mat[keep_idx], columns=sample_cols)
gtex_out.insert(0, "gene", gtex_genes[keep_idx])
del mat; gc.collect()
gtex_out.to_csv(BULK / "gtex_thyroid_expr_log2.tsv.gz", sep="\t",
                index=False, compression="gzip", chunksize=2000, float_format="%.4f")
n_gtex_genes, n_gtex_samples = int(gtex_out.shape[0]), int(gtex_out.shape[1] - 1)
del gtex_out; gc.collect()
summary["bulk_clean"]["gtex_thyroid_expr_log2"] = {
    "n_genes": n_gtex_genes,
    "n_samples": n_gtex_samples,
    "duplicate_symbols_collapsed_by_maxIQR": n_dup_g,
    "scale": "log2(TPM+1) computed from GTEx v8 TPM gct",
}

## ---- 9c. TCGA clinical merged ------------------------------------------------
log("building tcga_clinical_merged.tsv ...")
keep_cols = {
    "sampleID": "sample_id",
    "_PATIENT": "patient_id",
    "pathologic_T": "pT",
    "pathologic_N": "pN",
    "pathologic_M": "pM",
    "pathologic_stage": "pStage",
    "age_at_initial_pathologic_diagnosis": "age",
    "gender": "sex",
    "histological_type": "histological_type",
    "sample_type": "sample_type",
}
cl = clin.loc[[s for s in EXPR_SAMPLES if s in clin.index],
              list(keep_cols)].rename(columns=keep_cols)
## harmonized_pN taken from the single source of truth (cohort table)
cl = cl.merge(cohort[["sample_id", "tissue_type", "harmonized_pN"]],
              on="sample_id", how="left")
sv_cols = ["OS", "OS.time", "DSS", "DSS.time", "DFI", "DFI.time",
           "PFI", "PFI.time"]
cl = cl.merge(surv_idx[sv_cols], left_on="sample_id",
              right_index=True, how="left")
cl["BRAF_mut"] = [mut_pat.get(p, {}).get("BRAF_mut", False)
                  for p in cl["patient_id"]]
cl["NRAS_mut"] = [mut_pat.get(p, {}).get("NRAS_mut", False)
                  for p in cl["patient_id"]]
cl["HRAS_mut"] = [mut_pat.get(p, {}).get("HRAS_mut", False)
                  for p in cl["patient_id"]]
cl["mutation_count"] = [mut_pat.get(p, {}).get("mutation_count", 0)
                        for p in cl["patient_id"]]
cl.to_csv(BULK / "tcga_clinical_merged.tsv", sep="\t", index=False)
summary["bulk_clean"]["tcga_clinical_merged"] = {
    "n_rows": int(len(cl)),
    "with_OS": int(cl["OS"].notna().sum()),
    "with_PFI": int(cl["PFI"].notna().sum()),
    "braf_mut_n": int(cl["BRAF_mut"].sum()),
}

## ---- 9d. Meta-PTC per-GSE probe->gene matrices (BEFORE any normalization) ----
log("building meta_ptc_per_gse_raw/ ...")
gpl = None
with gzip.open(RAW_META / "GPL570.annot.gz", "rt", errors="replace") as f:
    for line in f:
        if line.startswith("ID\t"):
            gpl_cols = line.rstrip("\n").split("\t")
            break
gpl_rows = []
with gzip.open(RAW_META / "GPL570.annot.gz", "rt", errors="replace") as f:
    in_tab = False
    for line in f:
        if line.startswith("ID\t"):
            in_tab = True
            continue
        if in_tab:
            if line.startswith("!platform_table_end"):
                break
            p = line.rstrip("\n").split("\t")
            gpl_rows.append((p[0], p[2] if len(p) > 2 else ""))
gpl_map = pd.DataFrame(gpl_rows, columns=["probe", "symbol"])
gpl_map["symbol"] = gpl_map["symbol"].astype(str).str.strip()
## drop multi-gene ('///') and empty-symbol probes (fixed deterministic rule)
gpl_map = gpl_map[(gpl_map["symbol"] != "")
                  & ~gpl_map["symbol"].str.contains("///")]
## one probe -> one symbol (first unique, deterministic)
gpl_map = gpl_map.drop_duplicates("probe")
probe2gene = dict(zip(gpl_map["probe"], gpl_map["symbol"]))
summary["bulk_clean"]["gpl570_probe_map"] = {
    "probes_with_single_symbol_kept": int(len(probe2gene)),
    "rule": ("GPL570.annot: keep rows with non-empty 'Gene symbol' lacking "
             "'///'; drop multi-gene and empty probes; multiple probes per "
             "gene collapsed by MEAN expression"),
}

meta_map_log = {}
for gse in GSES:
    expr_path = RAW_META / f"{gse}_series_matrix.txt.gz"
    with gzip.open(expr_path, "rt", errors="replace") as f:
        in_tab = False
        header = None
        data_rows = []
        for line in f:
            if line.startswith("!series_matrix_table_begin"):
                in_tab = True
                continue
            if line.startswith("!series_matrix_table_end"):
                break
            if in_tab:
                if header is None:
                    header = [t.strip().strip('"')
                              for t in line.rstrip("\n").split("\t")]
                else:
                    data_rows.append(
                        [t.strip().strip('"')
                         for t in line.rstrip("\n").split("\t")])
    gse_expr = pd.DataFrame(
        data_rows,
        columns=["probe"] + header[1:]).set_index("probe")
    gse_expr.index = gse_expr.index.str.strip().str.strip('"')
    gse_expr = gse_expr.apply(pd.to_numeric, errors="coerce")
    mapped = gse_expr.loc[gse_expr.index.isin(probe2gene)]
    mapped.index = [probe2gene[p] for p in mapped.index]
    gene_mat = mapped.groupby(level=0).mean()
    out_path = META_RAW / f"{gse}_expr_log2.tsv.gz"
    gene_mat.to_csv(out_path, sep="\t", index_label="gene",
                    compression="gzip")
    meta_map_log[gse] = {
        "probes_in_matrix": int(gse_expr.shape[0]),
        "probes_mapped_single_gene": int(mapped.shape[0]),
        "genes_resulting": int(gene_mat.shape[0]),
        "samples": int(gene_mat.shape[1]),
        "isolation": ("pre-ComBat, pre-cross-cohort normalization; Step 8 "
                      "descriptive and Step 9 ML consume these independently"),
    }
    log(f"{gse}: probes {gse_expr.shape[0]} -> genes {gene_mat.shape[0]}")
summary["bulk_clean"]["meta_ptc_per_gse_raw"] = meta_map_log

## ============================================================================
## 10. Final summary + write JSON
## ============================================================================
summary["cohort_reconciliation_counts"] = {
    "total_rows": int(len(cohort)),
    "by_cohort_source": cohort.cohort_source.value_counts().to_dict(),
    "by_tissue_type": cohort.tissue_type.value_counts().to_dict(),
    "in_step08_descriptive": int(cohort.in_step08_descriptive.sum()),
    "in_step09_ml_classification": int(
        cohort.in_step09_ml_classification.sum()),
    "in_moesm3_reference_only": int(cohort.in_moesm3_reference_only.sum()),
}
def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

summary["input_file_sha256"] = {
    name: sha256_file(RAW_TG / name)
    for name in ("THCA_HiSeqV2.gz", "THCA_clinicalMatrix.tsv",
                 "TCGA_survival_data.txt", "cbio_mutations.json")
}
with open(RUNS / "step00_reconciliation_summary.json", "w") as f:
    json.dump(summary, f, indent=2, default=str)
log("done -> runs/step00_reconciliation_summary.json")
